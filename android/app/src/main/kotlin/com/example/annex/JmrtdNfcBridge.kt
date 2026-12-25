package com.example.annex

import android.app.Activity
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.nfc.NfcAdapter
import android.nfc.Tag
import android.nfc.TagLostException
import android.nfc.tech.IsoDep
import android.nfc.tech.NfcA
import android.nfc.tech.NfcB
import android.os.Handler
import android.os.Looper
import com.gemalto.jp2.JP2Decoder
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import net.sf.scuba.smartcards.APDUEvent
import net.sf.scuba.smartcards.APDUListener
import net.sf.scuba.smartcards.CardService
import net.sf.scuba.smartcards.CardServiceException
import org.bouncycastle.jce.provider.BouncyCastleProvider
import org.jmrtd.BACKey
import org.jmrtd.PACEException
import org.jmrtd.PACEKeySpec
import org.jmrtd.PassportService
import org.jmrtd.lds.CardAccessFile
import org.jmrtd.lds.PACEInfo
import org.jmrtd.lds.SODFile
import org.jmrtd.lds.SecurityInfo
import org.jmrtd.lds.icao.COMFile
import org.jmrtd.lds.icao.DG11File
import org.jmrtd.lds.icao.DG12File
import org.jmrtd.lds.icao.DG14File
import org.jmrtd.lds.icao.DG15File
import org.jmrtd.lds.icao.DG1File
import org.jmrtd.lds.icao.DG2File
import java.io.ByteArrayOutputStream
import java.io.IOException
import java.nio.ByteBuffer
import java.nio.charset.Charset
import java.nio.charset.CodingErrorAction
import java.security.GeneralSecurityException
import java.security.MessageDigest
import java.security.Security
import java.util.concurrent.Executors
import java.util.concurrent.atomic.AtomicBoolean
import java.util.concurrent.atomic.AtomicReference

/**
 * Native Android NFC + JMRTD 0.8.8 bridge supporting PACE Integrated Mapping (IM),
 * including `PACE-ECDH-IM-AES-CBC-CMAC-256` with `BrainpoolP256r1` and CAN auth.
 */
class JmrtdNfcBridge(
    private val activity: Activity,
    private val channel: MethodChannel,
) : MethodChannel.MethodCallHandler {

    companion object {
        const val CHANNEL_NAME = "com.example.annex/nfc_jmrtd"
        private const val DEFAULT_ISODEP_TIMEOUT_MS = 8000
    }

    private val nfcExecutor = Executors.newSingleThreadExecutor()
    private val mainHandler = Handler(Looper.getMainLooper())
    private val activeIsoDep = AtomicReference<IsoDep?>(null)
    private val readerModeRequested = AtomicBoolean(false)
    private val readerModeEnabled = AtomicBoolean(false)
    private val readInProgress = AtomicBoolean(false)

    private fun ensureBouncyCastle() {
        // Android ships a stripped-down "BC" provider lacking BrainpoolP256r1 & AES-CMAC-256.
        // Replace it once with full BouncyCastle so JMRTD PACE-IM + Brainpool curves succeed.
        if (Security.getProvider("BC") !is BouncyCastleProvider) {
            Security.removeProvider("BC")
            Security.insertProviderAt(BouncyCastleProvider(), 1)
        }
    }

    fun onHostResume() {
        if (readerModeRequested.get() && !readerModeEnabled.get()) {
            enableReaderModeInternal()
        }
    }

    fun onHostPause() {
        disableReaderModeInternal()
    }

    private fun enableReaderModeInternal(): Boolean {
        val adapter = NfcAdapter.getDefaultAdapter(activity) ?: return false
        if (!adapter.isEnabled) return false
        if (readerModeEnabled.get()) return true
        val flags = NfcAdapter.FLAG_READER_NFC_A or
            NfcAdapter.FLAG_READER_NFC_B or
            NfcAdapter.FLAG_READER_SKIP_NDEF_CHECK
        adapter.enableReaderMode(activity, { tag -> handleTagDiscovered(tag) }, flags, null)
        readerModeEnabled.set(true)
        return true
    }

    private fun disableReaderModeInternal() {
        if (!readerModeEnabled.getAndSet(false)) return
        runCatching {
            NfcAdapter.getDefaultAdapter(activity)?.disableReaderMode(activity)
        }
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "checkAvailability" -> {
                val adapter = NfcAdapter.getDefaultAdapter(activity)
                val status = when {
                    adapter == null -> "unsupported"
                    !adapter.isEnabled -> "disabled"
                    else -> "enabled"
                }
                result.success(status)
            }

            "startReaderMode" -> {
                val adapter = NfcAdapter.getDefaultAdapter(activity)
                if (adapter == null) {
                    result.error("NFC_UNSUPPORTED", "NFC hardware is not available.", null)
                    return
                }
                if (!adapter.isEnabled) {
                    result.error("NFC_DISABLED", "NFC is disabled in Android settings.", null)
                    return
                }
                try {
                    activeIsoDep.getAndSet(null)?.let { runCatching { it.close() } }
                    readerModeRequested.set(true)
                    enableReaderModeInternal()
                    result.success(true)
                } catch (e: Exception) {
                    readerModeRequested.set(false)
                    readerModeEnabled.set(false)
                    result.error("READER_MODE_ERROR", e.message ?: "Failed to enable NFC Reader Mode", null)
                }
            }

            "stopReaderMode" -> {
                readerModeRequested.set(false)
                disableReaderModeInternal()
                activeIsoDep.getAndSet(null)?.let { runCatching { it.close() } }
                result.success(true)
            }

            "transceive" -> {
                val command = call.argument<ByteArray>("command")
                if (command == null) {
                    result.error("INVALID_ARGS", "Missing APDU command bytes", null)
                    return
                }
                nfcExecutor.execute {
                    val isoDep = activeIsoDep.get()
                    if (isoDep == null) {
                        postError(result, "TAG_LOST", "No ISO-DEP card connected.")
                        return@execute
                    }
                    try {
                        if (!isoDep.isConnected) {
                            isoDep.connect()
                            isoDep.timeout = DEFAULT_ISODEP_TIMEOUT_MS
                        }
                        val response = isoDep.transceive(command)
                        mainHandler.post { result.success(response) }
                    } catch (e: TagLostException) {
                        activeIsoDep.set(null)
                        postError(
                            result,
                            "TAG_LOST",
                            "NFC connection lost. Keep the CNIE flat against the back of the device.",
                        )
                    } catch (e: IOException) {
                        val lost = !isoDep.isConnected ||
                            (e.message?.contains("Tag was lost", ignoreCase = true) == true) ||
                            (e.message?.contains("Transceive failed", ignoreCase = true) == true)
                        if (lost) activeIsoDep.set(null)
                        postError(
                            result,
                            if (lost) "TAG_LOST" else "TRANSCEIVE_ERROR",
                            e.message ?: "ISO-DEP transceive failed",
                        )
                    } catch (e: Exception) {
                        postError(result, "TRANSCEIVE_ERROR", e.message ?: "ISO-DEP error")
                    }
                }
            }

            "setTimeout" -> {
                val timeoutMs = call.argument<Int>("timeoutMs") ?: DEFAULT_ISODEP_TIMEOUT_MS
                val isoDep = activeIsoDep.get()
                if (isoDep != null) {
                    runCatching { isoDep.timeout = timeoutMs }
                }
                result.success(true)
            }

            "getTimeout" -> {
                val isoDep = activeIsoDep.get()
                result.success(isoDep?.timeout ?: DEFAULT_ISODEP_TIMEOUT_MS)
            }

            "getMaxTransceiveLength" -> {
                val isoDep = activeIsoDep.get()
                result.success(isoDep?.maxTransceiveLength ?: 261)
            }

            "readCnieWithJmrtd" -> {
                if (!readInProgress.compareAndSet(false, true)) {
                    result.error("BUSY", "An NFC read session is already in progress.", null)
                    return
                }
                val method = call.argument<String>("method") ?: "paceCan"
                val can = call.argument<String>("can")
                val docNumber = call.argument<String>("documentNumber")
                val birthDate = call.argument<String>("birthDate")
                val expiryDate = call.argument<String>("expiryDate")
                val enableVerboseLogs = call.argument<Boolean>("enableVerboseLogs") ?: false

                nfcExecutor.execute {
                    try {
                        readCnieWithJmrtdInternal(
                            method = method,
                            can = can,
                            docNumber = docNumber,
                            birthDate = birthDate,
                            expiryDate = expiryDate,
                            enableVerboseLogs = enableVerboseLogs,
                            result = result,
                        )
                    } finally {
                        readInProgress.set(false)
                    }
                }
            }

            else -> result.notImplemented()
        }
    }

    private fun handleTagDiscovered(tag: Tag) {
        if (readInProgress.get()) {
            // Ignore duplicate tag discovery events while an active JMRTD session is running.
            return
        }
        nfcExecutor.execute {
            val isoDep = IsoDep.get(tag)
            val nfcA = NfcA.get(tag)
            val nfcB = NfcB.get(tag)

            activeIsoDep.getAndSet(isoDep)?.let { prev ->
                if (prev !== isoDep) runCatching { prev.close() }
            }

            var maxTransceiveLength: Int? = null
            var timeoutMs: Int? = null
            var isExtendedLength: Boolean? = null

            if (isoDep != null) {
                try {
                    if (!isoDep.isConnected) {
                        isoDep.connect()
                    }
                    isoDep.timeout = DEFAULT_ISODEP_TIMEOUT_MS
                    maxTransceiveLength = isoDep.maxTransceiveLength
                    timeoutMs = isoDep.timeout
                    isExtendedLength = isoDep.isExtendedLengthApduSupported
                } catch (e: IOException) {
                    activeIsoDep.set(null)
                    mainHandler.post {
                        channel.invokeMethod(
                            "onTagError",
                            mapOf(
                                "code" to "TAG_LOST",
                                "message" to "Card moved before ISO-DEP connection stabilized: ${e.message}",
                            ),
                        )
                    }
                    return@execute
                }
            } else if (nfcA != null) {
                maxTransceiveLength = runCatching { nfcA.maxTransceiveLength }.getOrNull()
            } else if (nfcB != null) {
                maxTransceiveLength = runCatching { nfcB.maxTransceiveLength }.getOrNull()
            }

            val info = hashMapOf<String, Any?>(
                "tagId" to tag.id,
                "technologies" to tag.techList.toList(),
                "isIsoDepSupported" to (isoDep != null),
                "historicalBytes" to isoDep?.historicalBytes,
                "hiLayerResponse" to isoDep?.hiLayerResponse,
                "maxTransceiveLength" to maxTransceiveLength,
                "timeoutMs" to timeoutMs,
                "isExtendedLengthApduSupported" to isExtendedLength,
                "atqa" to nfcA?.atqa,
                "sak" to nfcA?.sak?.toInt(),
                "nfcBApplicationData" to nfcB?.applicationData,
                "nfcBProtocolInfo" to nfcB?.protocolInfo,
            )

            mainHandler.post {
                channel.invokeMethod("onTagDiscovered", info)
            }
        }
    }

    private fun readCnieWithJmrtdInternal(
        method: String,
        can: String?,
        docNumber: String?,
        birthDate: String?,
        expiryDate: String?,
        enableVerboseLogs: Boolean,
        result: MethodChannel.Result,
    ) {
        val isoDep = activeIsoDep.get()
        if (isoDep == null) {
            postError(result, "TAG_LOST", "No ISO-DEP card connected. Place the CNIE against the device.")
            return
        }

        ensureBouncyCastle()
        val totalStartMs = android.os.SystemClock.elapsedRealtime()
        val dataGroupReadMs = linkedMapOf<String, Long>()
        var paceAuthMs = 0L
        var dg2DecodeMs = 0L

        val apduBatch = mutableListOf<Map<String, Any?>>()
        var lastFlushMs = android.os.SystemClock.elapsedRealtime()
        fun flushApduBatch(force: Boolean) {
            if (!enableVerboseLogs) return
            val toSend: List<Map<String, Any?>>
            synchronized(apduBatch) {
                val now = android.os.SystemClock.elapsedRealtime()
                if (apduBatch.isEmpty() || (!force && apduBatch.size < 20 && (now - lastFlushMs) < 150L)) {
                    return
                }
                toSend = apduBatch.toList()
                apduBatch.clear()
                lastFlushMs = now
            }
            mainHandler.post {
                channel.invokeMethod("onApduLogBatch", toSend)
            }
        }

        var cardService: CardService? = null
        var passportService: PassportService? = null
        try {
            if (!isoDep.isConnected) {
                isoDep.connect()
            }
            isoDep.timeout = DEFAULT_ISODEP_TIMEOUT_MS

            cardService = CardService.getInstance(isoDep)
            if (enableVerboseLogs) {
                cardService.addAPDUListener(
                    object : APDUListener {
                        override fun exchangedAPDU(e: APDUEvent) {
                            val cmdBytes = e.commandAPDU.bytes
                            val rspBytes = e.responseAPDU.bytes
                            val ins = if (cmdBytes.size > 1) (cmdBytes[1].toInt() and 0xFF) else 0
                            val cla = if (cmdBytes.isNotEmpty()) (cmdBytes[0].toInt() and 0xFF) else 0
                            val isAuthHandshake = ins == 0x86 || ins == 0x82 || ins == 0x22
                            val isSensitiveDataRead = (cla and 0x0C) == 0x0C && ins == 0xB0
                            synchronized(apduBatch) {
                                apduBatch.add(
                                    mapOf(
                                        "commandBytes" to cmdBytes,
                                        "responseBytes" to rspBytes,
                                        "label" to "JMRTD (${method.uppercase()})",
                                        "redactCommandData" to isAuthHandshake,
                                        "redactResponseData" to isSensitiveDataRead,
                                        "secureMessagingWrapped" to ((cla and 0x0C) == 0x0C),
                                    ),
                                )
                            }
                            flushApduBatch(force = false)
                        }
                    },
                )
            }
            cardService.open()

            passportService = PassportService(
                cardService,
                PassportService.NORMAL_MAX_TRANCEIVE_LENGTH,
                PassportService.DEFAULT_MAX_BLOCKSIZE,
                false,
                false,
            )
            passportService.open()

            var paceOidUsed: String? = null
            var paceParamIdUsed: Int? = null
            var protocolUsed = method

            val authStartMs = android.os.SystemClock.elapsedRealtime()
            when (method) {
                "paceCan" -> {
                    val cleanedCan = can?.trim() ?: ""
                    if (!Regex("^\\d{6}$").matches(cleanedCan)) {
                        postError(result, "INVALID_CAN", "CAN must contain exactly 6 digits.")
                        return
                    }
                    emitStatus("authenticating", "Running JMRTD PACE-CAN (Integrated/Generic Mapping)...")
                    val paceInfo = selectPreferredPaceInfo(passportService)
                        ?: run {
                            postError(
                                result,
                                "UNSUPPORTED_PROTOCOL",
                                "EF.CardAccess does not advertise a supported PACE profile. Switch explicitly to BAC-MRZ if supported.",
                            )
                            return
                        }
                    paceOidUsed = paceInfo.objectIdentifier
                    paceParamIdUsed = paceInfo.parameterId?.toInt()
                    val paramSpec = PACEInfo.toParameterSpec(paceInfo.parameterId)
                    val canKey = PACEKeySpec.createCANKey(cleanedCan)
                    passportService.doPACE(
                        canKey,
                        paceInfo.objectIdentifier,
                        paramSpec,
                        paceInfo.parameterId,
                    )
                    passportService.sendSelectApplet(true)
                    protocolUsed = "PACE-CAN"
                }

                "paceMrz" -> {
                    if (docNumber.isNullOrBlank() || birthDate.isNullOrBlank() || expiryDate.isNullOrBlank()) {
                        postError(result, "INVALID_MRZ", "Document number, birth date, and expiry date are required for PACE-MRZ.")
                        return
                    }
                    emitStatus("authenticating", "Running JMRTD PACE-MRZ...")
                    val paceInfo = selectPreferredPaceInfo(passportService)
                        ?: run {
                            postError(
                                result,
                                "UNSUPPORTED_PROTOCOL",
                                "EF.CardAccess does not advertise a supported PACE profile. Switch explicitly to BAC-MRZ mode.",
                            )
                            return
                        }
                    paceOidUsed = paceInfo.objectIdentifier
                    paceParamIdUsed = paceInfo.parameterId?.toInt()
                    val paramSpec = PACEInfo.toParameterSpec(paceInfo.parameterId)
                    val mrzKey = PACEKeySpec.createMRZKey(BACKey(docNumber, birthDate, expiryDate))
                    passportService.doPACE(
                        mrzKey,
                        paceInfo.objectIdentifier,
                        paramSpec,
                        paceInfo.parameterId,
                    )
                    passportService.sendSelectApplet(true)
                    protocolUsed = "PACE-MRZ"
                }

                "bacMrz" -> {
                    if (docNumber.isNullOrBlank() || birthDate.isNullOrBlank() || expiryDate.isNullOrBlank()) {
                        postError(result, "INVALID_MRZ", "Document number, birth date, and expiry date are required for BAC-MRZ.")
                        return
                    }
                    emitStatus("authenticating", "Running JMRTD BAC-MRZ...")
                    passportService.sendSelectApplet(false)
                    passportService.doBAC(BACKey(docNumber, birthDate, expiryDate))
                    protocolUsed = "BAC-MRZ"
                }

                else -> {
                    postError(result, "UNSUPPORTED_PROTOCOL", "Unknown authentication mode: $method")
                    return
                }
            }
            paceAuthMs = android.os.SystemClock.elapsedRealtime() - authStartMs

            emitStatus(
                "secureCommunicationEstablished",
                "Secure messaging established ($protocolUsed). Reading authorized CNIE Data Groups...",
            )

            val dataGroupsRead = mutableListOf<String>()
            val dgReports = mutableListOf<Map<String, Any?>>()

            // 1. EF.COM: discover advertised Data Groups on the chip
            val comAdvertisedTags = mutableSetOf<Int>()
            val comAdvertisedNames = mutableListOf<String>()
            val comStartMs = android.os.SystemClock.elapsedRealtime()
            readAndDecodeDataGroup(
                name = "COM",
                fileId = PassportService.EF_COM,
                advertisedInCom = true,
                service = passportService,
                dgReports = dgReports,
            ) { bytes ->
                val com = COMFile(bytes.inputStream())
                dataGroupsRead.add("COM")
                for (tag in com.tagList) {
                    comAdvertisedTags.add(tag)
                    comAdvertisedNames.add(dgNameForComTag(tag))
                }
                DecodeOutcome(
                    decodingStatus = "decoded",
                    detail = "Advertised: ${comAdvertisedNames.joinToString(", ")}",
                )
            }
            dataGroupReadMs["COM"] = android.os.SystemClock.elapsedRealtime() - comStartMs

            fun isAdvertised(comTag: Int): Boolean? =
                if (comAdvertisedTags.isEmpty()) null else comAdvertisedTags.contains(comTag)

            // 2. DG1 (mandatory MRZ identity fields)
            val dg1StartMs = android.os.SystemClock.elapsedRealtime()
            val dg1Bytes = readStreamBytes(passportService.getInputStream(PassportService.EF_DG1))
            val dg1 = DG1File(dg1Bytes.inputStream())
            dataGroupReadMs["DG1"] = android.os.SystemClock.elapsedRealtime() - dg1StartMs
            dataGroupsRead.add("DG1")
            dgReports.add(
                mapOf(
                    "dg" to "DG1",
                    "advertisedInCom" to isAdvertised(0x61),
                    "status" to "read",
                    "readStatus" to "read",
                    "decodingStatus" to "decoded",
                    "statusWord" to "9000",
                    "byteLength" to dg1Bytes.size,
                    "detail" to "MRZ identity record decoded (${dg1Bytes.size} B)",
                ),
            )
            val mrzInfo = dg1.mrzInfo

            // 3. EF.SOD presence & Data Group hashes (for cryptographic DG13 integrity verification)
            var sodPresent = false
            var sodFile: SODFile? = null
            val sodStartMs = android.os.SystemClock.elapsedRealtime()
            readAndDecodeDataGroup(
                name = "SOD",
                fileId = PassportService.EF_SOD,
                advertisedInCom = null,
                service = passportService,
                dgReports = dgReports,
            ) { bytes ->
                sodPresent = bytes.isNotEmpty()
                if (sodPresent) {
                    dataGroupsRead.add("SOD")
                    sodFile = runCatching { SODFile(bytes.inputStream()) }.getOrNull()
                }
                DecodeOutcome(
                    decodingStatus = if (sodFile != null) "decoded" else "partial",
                    detail = "Security Object (${bytes.size} B${if (sodFile != null) ", digest=${sodFile?.digestAlgorithm}" else ""})",
                )
            }
            dataGroupReadMs["SOD"] = android.os.SystemClock.elapsedRealtime() - sodStartMs

            // 4. DG13 prioritized (13 Moroccan Arabic + French fields, verified against EF.SOD)
            var dg13HasArabic = false
            var dg13SodHashVerified: Boolean? = null
            var dg13TlvTags: List<Map<String, Any?>> = emptyList()
            var dg13Text: String? = null
            if (comAdvertisedTags.isEmpty() || comAdvertisedTags.contains(0x6D)) {
                val dg13StartMs = android.os.SystemClock.elapsedRealtime()
                readAndDecodeDataGroup(
                    name = "DG13",
                    fileId = PassportService.EF_DG13,
                    advertisedInCom = isAdvertised(0x6D),
                    service = passportService,
                    dgReports = dgReports,
                ) { bytes ->
                    dg13TlvTags = inspectBerTlvDiagnostics(bytes)
                    val dg13Map = decodeBerTlvLeafMap(bytes)
                    dg13Text = dg13Map["0C"] ?: dg13Map.values.firstOrNull { it.isNotBlank() }
                    dg13HasArabic = dg13TlvTags.any { it["hasArabicUnicode"] == true }
                    val expectedHash = sodFile?.dataGroupHashes?.get(13)
                    val digestAlg = sodFile?.digestAlgorithm
                    if (expectedHash != null && digestAlg != null) {
                        dg13SodHashVerified = runCatching {
                            val computed = MessageDigest.getInstance(digestAlg).digest(bytes)
                            MessageDigest.isEqual(computed, expectedHash)
                        }.getOrNull()
                    }
                    dataGroupsRead.add("DG13")
                    val sodLabel = when (dg13SodHashVerified) {
                        true -> "SOD=verified"
                        false -> "SOD=MISMATCH"
                        null -> "SOD=unavailable"
                    }
                    DecodeOutcome(
                        decodingStatus = if (dg13SodHashVerified == false) "failed" else "decoded",
                        decodingException = if (dg13SodHashVerified == false) {
                            "DG13 digest mismatch against EF.SOD ($digestAlg)"
                        } else {
                            null
                        },
                        tlvTags = dg13TlvTags,
                        detail = "DG13 (${bytes.size} B, ${dg13TlvTags.size} TLV tags, ArabicUnicode=$dg13HasArabic, $sodLabel)",
                    )
                }
                dataGroupReadMs["DG13"] = android.os.SystemClock.elapsedRealtime() - dg13StartMs
            }

            // 5. DG2 prioritized (face photo — detect JPEG / PNG / JP2 / J2K and transcode JPEG 2000)
            var faceBytes: ByteArray? = null
            var faceMimeType: String? = null
            val dg2StartMs = android.os.SystemClock.elapsedRealtime()
            readAndDecodeDataGroup(
                name = "DG2",
                fileId = PassportService.EF_DG2,
                advertisedInCom = isAdvertised(0x75),
                service = passportService,
                dgReports = dgReports,
            ) { bytes ->
                val dg2 = DG2File(bytes.inputStream())
                val firstFace = dg2.faceInfos.firstOrNull()?.faceImageInfos?.firstOrNull()
                    ?: return@readAndDecodeDataGroup DecodeOutcome(
                        decodingStatus = "failed",
                        decodingException = "No FaceImageInfo inside DG2File",
                        detail = "DG2 read (${bytes.size} B) but contained no FaceImageInfo",
                    )
                val rawFaceBytes = readStreamBytes(firstFace.imageInputStream)
                val detectedFormat = detectImageFormat(rawFaceBytes, firstFace.mimeType)
                dataGroupsRead.add("DG2")
                val decodeStartMs = android.os.SystemClock.elapsedRealtime()
                val transcoded = transcodePortraitIfNeeded(rawFaceBytes, detectedFormat)
                dg2DecodeMs = android.os.SystemClock.elapsedRealtime() - decodeStartMs
                faceBytes = transcoded.bytes
                faceMimeType = transcoded.displayMime
                DecodeOutcome(
                    decodingStatus = if (transcoded.bytes != null) "decoded" else "failed",
                    decodingException = transcoded.error,
                    detail = if (transcoded.bytes != null) {
                        "Decoded $detectedFormat -> ${transcoded.displayMime} (${transcoded.bytes.size} B in ${dg2DecodeMs} ms)"
                    } else {
                        "DG2 format $detectedFormat decode failed: ${transcoded.error}"
                    },
                )
            }
            dataGroupReadMs["DG2"] = android.os.SystemClock.elapsedRealtime() - dg2StartMs

            // 6. Skip redundant DG11/DG12 when DG13 already succeeded; read only as fallback
            var dg11NameOfHolder: String? = null
            var dg11OtherNames: List<String> = emptyList()
            var dg11PlaceOfBirth: List<String> = emptyList()
            var dg11Address: List<String> = emptyList()
            var dg11PersonalNumber: String? = null
            var dg11RawTags: Map<String, String> = emptyMap()
            var dg12IssuingAuthority: String? = null
            var dg12DateOfIssue: String? = null
            var dg12RawTags: Map<String, String> = emptyMap()

            if (dg13Text.isNullOrBlank()) {
                val dg11StartMs = android.os.SystemClock.elapsedRealtime()
                readAndDecodeDataGroup(
                    name = "DG11",
                    fileId = PassportService.EF_DG11,
                    advertisedInCom = isAdvertised(0x6B),
                    service = passportService,
                    dgReports = dgReports,
                ) { bytes ->
                    val tlvDiagnostics = inspectBerTlvDiagnostics(bytes)
                    dg11RawTags = decodeBerTlvLeafMap(bytes)
                    val dg11HasArabic = tlvDiagnostics.any { it["hasArabicUnicode"] == true }
                    var jmrtdError: String? = null
                    try {
                        val dg11 = DG11File(bytes.inputStream())
                        dg11NameOfHolder = dg11.nameOfHolder
                        dg11OtherNames = dg11.otherNames ?: emptyList()
                        dg11PlaceOfBirth = dg11.placeOfBirth ?: emptyList()
                        dg11Address = dg11.permanentAddress ?: emptyList()
                        dg11PersonalNumber = dg11.personalNumber
                    } catch (e: Throwable) {
                        jmrtdError = "${e.javaClass.simpleName}: ${e.message ?: "DG11File parse error"}"
                    }
                    dataGroupsRead.add("DG11")
                    DecodeOutcome(
                        decodingStatus = if (jmrtdError == null) "decoded" else "partial",
                        decodingException = jmrtdError,
                        tlvTags = tlvDiagnostics,
                        detail = "DG11 (${bytes.size} B, ${tlvDiagnostics.size} TLV tags, ArabicUnicode=$dg11HasArabic)",
                    )
                }
                dataGroupReadMs["DG11"] = android.os.SystemClock.elapsedRealtime() - dg11StartMs

                val dg12StartMs = android.os.SystemClock.elapsedRealtime()
                readAndDecodeDataGroup(
                    name = "DG12",
                    fileId = PassportService.EF_DG12,
                    advertisedInCom = isAdvertised(0x6C),
                    service = passportService,
                    dgReports = dgReports,
                ) { bytes ->
                    val tlvDiagnostics = inspectBerTlvDiagnostics(bytes)
                    dg12RawTags = decodeBerTlvLeafMap(bytes)
                    val dg12HasArabic = tlvDiagnostics.any { it["hasArabicUnicode"] == true }
                    var jmrtdError: String? = null
                    try {
                        val dg12 = DG12File(bytes.inputStream())
                        dg12IssuingAuthority = dg12.issuingAuthority
                        dg12DateOfIssue = dg12.dateOfIssue
                    } catch (e: Throwable) {
                        jmrtdError = "${e.javaClass.simpleName}: ${e.message ?: "DG12File parse error"}"
                    }
                    dataGroupsRead.add("DG12")
                    DecodeOutcome(
                        decodingStatus = if (jmrtdError == null) "decoded" else "partial",
                        decodingException = jmrtdError,
                        tlvTags = tlvDiagnostics,
                        detail = "DG12 (${bytes.size} B, ${tlvDiagnostics.size} TLV tags, ArabicUnicode=$dg12HasArabic)",
                    )
                }
                dataGroupReadMs["DG12"] = android.os.SystemClock.elapsedRealtime() - dg12StartMs
            }

            val totalNativeReadMs = android.os.SystemClock.elapsedRealtime() - totalStartMs
            val payload = hashMapOf<String, Any?>(
                "protocolUsed" to protocolUsed,
                "paceOid" to paceOidUsed,
                "paceParameterId" to paceParamIdUsed,
                "dataGroupsRead" to dataGroupsRead,
                "dataGroupReports" to dgReports,
                "comAdvertisedGroups" to comAdvertisedNames,
                "sodPresent" to sodPresent,
                "documentNumber" to mrzInfo.documentNumber,
                "optionalData1" to mrzInfo.optionalData1,
                "optionalData2" to mrzInfo.optionalData2,
                "primaryIdentifier" to mrzInfo.primaryIdentifier,
                "secondaryIdentifier" to mrzInfo.secondaryIdentifier,
                "dateOfBirth" to mrzInfo.dateOfBirth,
                "dateOfExpiry" to mrzInfo.dateOfExpiry,
                "gender" to mrzInfo.gender?.toString(),
                "nationality" to mrzInfo.nationality,
                "issuingState" to mrzInfo.issuingState,
                "mrzText" to mrzInfo.toString().trim(),
                "personalNumber" to (dg11PersonalNumber ?: mrzInfo.personalNumber),
                "dg11NameOfHolder" to dg11NameOfHolder,
                "dg11OtherNames" to dg11OtherNames,
                "dg11PlaceOfBirth" to dg11PlaceOfBirth,
                "dg11Address" to dg11Address,
                "dg11RawTags" to dg11RawTags,
                "dg12IssuingAuthority" to dg12IssuingAuthority,
                "dg12DateOfIssue" to dg12DateOfIssue,
                "dg12RawTags" to dg12RawTags,
                "dg13HasArabic" to dg13HasArabic,
                "dg13SodHashVerified" to dg13SodHashVerified,
                "dg13Text" to dg13Text,
                "faceImageBytes" to faceBytes,
                "faceMimeType" to faceMimeType,
                "timings" to mapOf(
                    "paceAuthMs" to paceAuthMs,
                    "dataGroupReadMs" to dataGroupReadMs,
                    "dg2DecodeMs" to dg2DecodeMs,
                    "totalNativeReadMs" to totalNativeReadMs,
                ),
            )

            flushApduBatch(force = true)
            mainHandler.post { result.success(payload) }
        } catch (e: Throwable) {
            flushApduBatch(force = true)
            val classified = classifyJmrtdError(e, isoDep, method)
            if (classified.first == "TAG_LOST") {
                activeIsoDep.set(null)
            }
            postError(result, classified.first, classified.second)
        } finally {
            flushApduBatch(force = true)
            runCatching { passportService?.close() }
            runCatching { cardService?.close() }
        }
    }

    private data class DecodeOutcome(
        val decodingStatus: String,
        val detail: String,
        val decodingException: String? = null,
        val tlvTags: List<Map<String, Any?>> = emptyList(),
    )

    private data class TranscodedPortrait(
        val bytes: ByteArray?,
        val displayMime: String,
        val error: String? = null,
    )

    private fun readAndDecodeDataGroup(
        name: String,
        fileId: Short,
        advertisedInCom: Boolean?,
        service: PassportService,
        dgReports: MutableList<Map<String, Any?>>,
        decoder: (ByteArray) -> DecodeOutcome,
    ) {
        var bytes: ByteArray? = null
        try {
            bytes = readStreamBytes(service.getInputStream(fileId))
            if (bytes.isEmpty()) {
                dgReports.add(
                    mapOf(
                        "dg" to name,
                        "advertisedInCom" to advertisedInCom,
                        "status" to "unavailable",
                        "readStatus" to "unavailable",
                        "decodingStatus" to "n/a",
                        "statusWord" to "9000",
                        "byteLength" to 0,
                        "detail" to "$name returned empty content.",
                    ),
                )
                return
            }
            val outcome = decoder(bytes)
            dgReports.add(
                mapOf(
                    "dg" to name,
                    "advertisedInCom" to advertisedInCom,
                    "status" to if (outcome.decodingStatus == "failed") "decodingError" else "read",
                    "readStatus" to "read",
                    "decodingStatus" to outcome.decodingStatus,
                    "decodingException" to outcome.decodingException,
                    "tlvTags" to outcome.tlvTags,
                    "statusWord" to "9000",
                    "byteLength" to bytes.size,
                    "detail" to outcome.detail,
                ),
            )
        } catch (e: CardServiceException) {
            val sw = e.sw
            val swHex = if (sw > 0) String.format("%04X", sw) else null
            val status = when (sw) {
                0x6982, 0x6983, 0x6985 -> "protected"
                0x6A82, 0x6A86, 0x6A88, 0x6D00 -> "unavailable"
                else -> if (bytes != null) "decodingError" else "unavailable"
            }
            val detail = when (status) {
                "protected" -> "$name is protected by chip access control (SW ${swHex ?: "6982"} — EAC/additional authorization required)."
                "unavailable" -> "$name is not present or not exposed on this chip (SW ${swHex ?: "6A82"})."
                else -> "$name error [SW ${swHex ?: "ERR"}]: ${e.message ?: e.javaClass.simpleName}"
            }
            dgReports.add(
                mapOf(
                    "dg" to name,
                    "advertisedInCom" to advertisedInCom,
                    "status" to status,
                    "readStatus" to if (bytes != null) "read" else status,
                    "decodingStatus" to if (bytes != null) "failed" else "n/a",
                    "decodingException" to "${e.javaClass.simpleName} [SW ${swHex ?: "ERR"}]",
                    "statusWord" to swHex,
                    "byteLength" to bytes?.size,
                    "detail" to detail,
                ),
            )
        } catch (e: Throwable) {
            val isTransport = e is TagLostException ||
                (e is IOException && bytes == null)
            dgReports.add(
                mapOf(
                    "dg" to name,
                    "advertisedInCom" to advertisedInCom,
                    "status" to if (isTransport) "transportError" else "decodingError",
                    "readStatus" to if (bytes != null) "read" else if (isTransport) "transportError" else "unavailable",
                    "decodingStatus" to if (bytes != null) "failed" else "n/a",
                    "decodingException" to "${e.javaClass.simpleName}: ${e.message ?: "failed"}",
                    "statusWord" to if (bytes != null) "9000" else null,
                    "byteLength" to bytes?.size,
                    "detail" to "${e.javaClass.simpleName}: ${e.message ?: "failed"}",
                ),
            )
        }
    }

    private fun detectImageFormat(bytes: ByteArray, hintMime: String?): String {
        if (bytes.size >= 8 &&
            bytes[0] == 0x00.toByte() && bytes[1] == 0x00.toByte() &&
            bytes[2] == 0x00.toByte() && bytes[3] == 0x0C.toByte() &&
            bytes[4] == 0x6A.toByte() && bytes[5] == 0x50.toByte()
        ) {
            return "image/jp2"
        }
        if (bytes.size >= 4 &&
            bytes[0] == 0xFF.toByte() && bytes[1] == 0x4F.toByte() &&
            bytes[2] == 0xFF.toByte() && bytes[3] == 0x51.toByte()
        ) {
            return "image/j2k"
        }
        if (bytes.size >= 3 &&
            bytes[0] == 0xFF.toByte() && bytes[1] == 0xD8.toByte() && bytes[2] == 0xFF.toByte()
        ) {
            return "image/jpeg"
        }
        if (bytes.size >= 4 &&
            bytes[0] == 0x89.toByte() && bytes[1] == 0x50.toByte() &&
            bytes[2] == 0x4E.toByte() && bytes[3] == 0x47.toByte()
        ) {
            return "image/png"
        }
        return hintMime ?: "application/octet-stream"
    }

    private fun transcodePortraitIfNeeded(
        rawBytes: ByteArray,
        detectedFormat: String,
    ): TranscodedPortrait {
        if (detectedFormat == "image/jpeg" || detectedFormat == "image/png") {
            return TranscodedPortrait(bytes = rawBytes, displayMime = detectedFormat)
        }
        if (detectedFormat == "image/jp2" || detectedFormat == "image/j2k") {
            return try {
                val bmp = JP2Decoder(rawBytes).decode()
                    ?: return TranscodedPortrait(
                        bytes = null,
                        displayMime = detectedFormat,
                        error = "JP2Decoder returned null bitmap",
                    )
                val out = ByteArrayOutputStream()
                bmp.compress(Bitmap.CompressFormat.JPEG, 92, out)
                bmp.recycle()
                TranscodedPortrait(
                    bytes = out.toByteArray(),
                    displayMime = "image/jpeg (decoded from $detectedFormat)",
                )
            } catch (e: Throwable) {
                TranscodedPortrait(
                    bytes = null,
                    displayMime = detectedFormat,
                    error = "${e.javaClass.simpleName}: ${e.message ?: "JP2 decode failed"}",
                )
            }
        }
        // Generic BitmapFactory fallback for any other Android-supported raster format
        return try {
            val bmp = BitmapFactory.decodeByteArray(rawBytes, 0, rawBytes.size)
                ?: return TranscodedPortrait(
                    bytes = null,
                    displayMime = detectedFormat,
                    error = "Unsupported portrait format ($detectedFormat)",
                )
            val out = ByteArrayOutputStream()
            bmp.compress(Bitmap.CompressFormat.JPEG, 92, out)
            bmp.recycle()
            TranscodedPortrait(
                bytes = out.toByteArray(),
                displayMime = "image/jpeg (from $detectedFormat)",
            )
        } catch (e: Throwable) {
            TranscodedPortrait(
                bytes = null,
                displayMime = detectedFormat,
                error = "${e.javaClass.simpleName}: ${e.message ?: "decode failed"}",
            )
        }
    }

    /**
     * Inspects BER-TLV leaf tags in DG11/DG12 for redacted diagnostics:
     * reports tag hex, byte length, detected encoding, and Arabic Unicode presence
     * WITHOUT logging any personal values.
     */
    private fun inspectBerTlvDiagnostics(bytes: ByteArray): List<Map<String, Any?>> {
        val out = mutableListOf<Map<String, Any?>>()
        collectBerTlvDiagnostics(bytes, 0, bytes.size, out)
        return out
    }

    private fun collectBerTlvDiagnostics(
        bytes: ByteArray,
        start: Int,
        end: Int,
        out: MutableList<Map<String, Any?>>,
    ) {
        var i = start
        while (i < end) {
            val first = bytes[i].toInt() and 0xFF
            if (first == 0x00 || first == 0xFF) {
                i++
                continue
            }
            val isConstructed = (first and 0x20) != 0
            val tagStart = i
            i++
            if ((first and 0x1F) == 0x1F) {
                while (i < end && (bytes[i].toInt() and 0x80) != 0) i++
                if (i >= end) break
                i++
            }
            val tagHex = bytes.sliceArray(tagStart until i)
                .joinToString("") { "%02X".format(it) }
            if (i >= end) break
            val lenByte = bytes[i++].toInt() and 0xFF
            val len = if ((lenByte and 0x80) == 0) {
                lenByte
            } else {
                val count = lenByte and 0x7F
                if (count == 0 || count > 3 || i + count > end) break
                var acc = 0
                repeat(count) { acc = (acc shl 8) or (bytes[i++].toInt() and 0xFF) }
                acc
            }
            if (len < 0 || i + len > end) break
            val valEnd = i + len
            if (isConstructed) {
                collectBerTlvDiagnostics(bytes, i, valEnd, out)
            } else if (tagHex != "5C") {
                val raw = bytes.sliceArray(i until valEnd)
                val (encoding, text) = detectEncodingAndText(raw)
                val hasArabic = text?.any { ch ->
                    val code = ch.code
                    code in 0x0600..0x06FF ||
                        code in 0x0750..0x077F ||
                        code in 0xFB50..0xFDFF ||
                        code in 0xFE70..0xFEFF
                } ?: false
                out.add(
                    mapOf(
                        "tag" to tagHex,
                        "length" to raw.size,
                        "encoding" to encoding,
                        "hasArabicUnicode" to hasArabic,
                    ),
                )
            }
            i = valEnd
        }
    }

    private fun detectEncodingAndText(raw: ByteArray): Pair<String, String?> {
        if (raw.isEmpty()) return "Empty" to null
        val isPureAscii = raw.all { (it.toInt() and 0x80) == 0 }
        if (isPureAscii) {
            return "ASCII/UTF-8" to String(raw, Charsets.US_ASCII).trim()
        }
        val candidates = listOf(
            "UTF-8" to Charsets.UTF_8,
            "UTF-16BE" to Charsets.UTF_16BE,
            "UTF-16LE" to Charsets.UTF_16LE,
            "Windows-1256" to runCatching { Charset.forName("windows-1256") }.getOrNull(),
            "ISO-8859-6" to runCatching { Charset.forName("ISO-8859-6") }.getOrNull(),
        )
        for ((name, cs) in candidates) {
            if (cs == null) continue
            try {
                val decoder = cs.newDecoder()
                    .onMalformedInput(CodingErrorAction.REPORT)
                    .onUnmappableCharacter(CodingErrorAction.REPORT)
                val text = decoder.decode(ByteBuffer.wrap(raw)).toString().trim()
                if (text.isNotEmpty()) return name to text
            } catch (_: Exception) {
                // Try next charset
            }
        }
        return "Binary/Unknown" to null
    }

    /**
     * Safely parses BER-TLV leaf tags in DG11/DG12 using strict UTF-8 decoding
     * (falling back to ISO-8859-6 / Windows-1256 for legacy Arabic encodings)
     * so national/custom tags are never silently dropped.
     */
    private fun decodeBerTlvLeafMap(bytes: ByteArray): Map<String, String> {
        val out = linkedMapOf<String, String>()
        parseBerTlvRange(bytes, 0, bytes.size, out)
        return out
    }

    private fun parseBerTlvRange(
        bytes: ByteArray,
        start: Int,
        end: Int,
        out: MutableMap<String, String>,
    ) {
        var i = start
        while (i < end) {
            val first = bytes[i].toInt() and 0xFF
            if (first == 0x00 || first == 0xFF) {
                i++
                continue
            }
            val isConstructed = (first and 0x20) != 0
            val tagStart = i
            i++
            if ((first and 0x1F) == 0x1F) {
                while (i < end && (bytes[i].toInt() and 0x80) != 0) i++
                if (i >= end) break
                i++
            }
            val tagHex = bytes.sliceArray(tagStart until i)
                .joinToString("") { "%02X".format(it) }
            if (i >= end) break
            val lenByte = bytes[i++].toInt() and 0xFF
            val len = if ((lenByte and 0x80) == 0) {
                lenByte
            } else {
                val count = lenByte and 0x7F
                if (count == 0 || count > 3 || i + count > end) break
                var acc = 0
                repeat(count) { acc = (acc shl 8) or (bytes[i++].toInt() and 0xFF) }
                acc
            }
            if (len < 0 || i + len > end) break
            val valEnd = i + len
            if (isConstructed) {
                parseBerTlvRange(bytes, i, valEnd, out)
            } else if (tagHex != "5C") {
                val raw = bytes.sliceArray(i until valEnd)
                val decoded = decodeTextWithArabicSupport(raw)
                if (decoded != null) {
                    out[tagHex] = decoded
                }
            }
            i = valEnd
        }
    }

    private fun decodeTextWithArabicSupport(raw: ByteArray): String? {
        return detectEncodingAndText(raw).second
    }

    private fun dgNameForComTag(tag: Int): String = when (tag) {
        0x61 -> "DG1"
        0x75 -> "DG2"
        0x63 -> "DG3"
        0x76 -> "DG4"
        0x65 -> "DG5"
        0x66 -> "DG6"
        0x67 -> "DG7"
        0x68 -> "DG8"
        0x69 -> "DG9"
        0x6A -> "DG10"
        0x6B -> "DG11"
        0x6C -> "DG12"
        0x6D -> "DG13"
        0x6E -> "DG14"
        0x6F -> "DG15"
        0x70 -> "DG16"
        else -> "TAG_${String.format("%02X", tag)}"
    }

    private fun selectPreferredPaceInfo(service: PassportService): PACEInfo? {
        val stream = service.getInputStream(PassportService.EF_CARD_ACCESS)
        val cardAccess = CardAccessFile(stream)
        val infos = cardAccess.securityInfos.filterIsInstance<PACEInfo>()
        if (infos.isEmpty()) return null
        // Prefer ECDH-IM-AES-CBC-CMAC-256 / AES-256 / ECDH profiles when multiple are listed.
        return infos.maxByOrNull { info ->
            var score = 0
            val oid = info.objectIdentifier
            if (oid == SecurityInfo.ID_PACE_ECDH_IM_AES_CBC_CMAC_256) score += 100
            if (oid.contains(".4.")) score += 20 // IM or CAM
            if (oid.endsWith(".4")) score += 10 // AES-256
            if (oid.endsWith(".2")) score += 5  // AES-128
            score
        }
    }

    private fun readStreamBytes(input: java.io.InputStream): ByteArray {
        val buffer = ByteArrayOutputStream()
        val chunk = ByteArray(4096)
        while (true) {
            val count = input.read(chunk)
            if (count <= 0) break
            buffer.write(chunk, 0, count)
        }
        return buffer.toByteArray()
    }

    private fun classifyJmrtdError(
        error: Throwable,
        isoDep: IsoDep,
        method: String,
    ): Pair<String, String> {
        // Walk cause chain to distinguish transport loss from cryptographic/SW failures.
        var cur: Throwable? = error
        while (cur != null) {
            if (cur is TagLostException) {
                return "TAG_LOST" to
                    "NFC connection lost during $method. Hold the CNIE flat and steady against the antenna and retry."
            }
            if (cur is IOException && cur !is CardServiceException) {
                val msg = cur.message ?: ""
                if (!isoDep.isConnected ||
                    msg.contains("Tag was lost", ignoreCase = true) ||
                    msg.contains("Transceive failed", ignoreCase = true) ||
                    msg.contains("Connection", ignoreCase = true)
                ) {
                    return "TAG_LOST" to
                        "NFC transport disconnected ($msg). Keep the card steady on the antenna and retry."
                }
            }
            if (cur is GeneralSecurityException) {
                return "UNSUPPORTED_PROTOCOL" to
                    "Cryptographic provider error for $method: ${cur.message ?: cur.javaClass.simpleName}"
            }
            cur = cur.cause
        }

        val sw = (error as? CardServiceException)?.sw ?: -1
        val swHex = if (sw > 0) String.format("%04X", sw) else null
        val detail = error.message ?: error.javaClass.simpleName

        if (error is PACEException) {
            if (sw == 0x6300 || sw == 0x6985 ||
                detail.contains("authentication token", ignoreCase = true) ||
                detail.contains("wrong", ignoreCase = true)
            ) {
                return "WRONG_KEY" to
                    "Card rejected the provided ${if (method == "paceCan") "6-digit CAN" else "MRZ"} (${swHex ?: "PACE auth failed"})."
            }
            if (sw == 0x6A82 || sw == 0x6A88 || sw == 0x6D00 || sw == 0x6A81 ||
                detail.contains("not supported", ignoreCase = true) ||
                detail.contains("parameter", ignoreCase = true)
            ) {
                return "UNSUPPORTED_PROTOCOL" to
                    "PACE profile unsupported or refused by card (${swHex ?: detail})."
            }
        }

        if (error is CardServiceException) {
            if (sw == 0x6300) {
                return "WRONG_KEY" to "Authentication failed [SW 6300]: verify the entered credential."
            }
            if (sw == 0x6982 || sw == 0x6A82 || sw == 0x6D00 || sw == 0x6A81 || sw == 0x6A88) {
                return "UNSUPPORTED_PROTOCOL" to
                    "Protocol or file unsupported by card [SW ${swHex ?: "ERR"}]: $detail"
            }
        }

        if (!isoDep.isConnected) {
            return "TAG_LOST" to
                "NFC link dropped during $method ($detail). Hold the card steady and retry."
        }

        return "AUTH_FAILURE" to "Authentication failed during $method${if (swHex != null) " [SW $swHex]" else ""}: $detail"
    }

    private fun emitStatus(status: String, message: String) {
        mainHandler.post {
            channel.invokeMethod(
                "onReadStatus",
                mapOf("status" to status, "message" to message),
            )
        }
    }

    private fun postError(result: MethodChannel.Result, code: String, message: String) {
        mainHandler.post {
            result.error(code, message, null)
        }
    }

    fun dispose() {
        runCatching {
            NfcAdapter.getDefaultAdapter(activity)?.disableReaderMode(activity)
        }
        activeIsoDep.getAndSet(null)?.let { runCatching { it.close() } }
        nfcExecutor.shutdown()
    }
}
