import 'dart:typed_data';

import 'package:annex/models/apdu_models.dart';
import 'package:annex/models/card_technical_info.dart';
import 'package:annex/models/cnie_models.dart';
import 'package:annex/services/apdu_service.dart';
import 'package:annex/services/cnie_dg13_parser.dart';
import 'package:annex/services/cnie_parser_service.dart';
import 'package:eid_icao/eid_icao.dart';

/// Implements publicly documented ISO/IEC 7816-4 and ICAO Doc 9303 protocol
/// discovery and authorized reading for the Moroccan CNIE (CNIE v2).
///
/// Key protocol principles:
/// - Does NOT assume the card behaves identically to an e-passport (BAC-only).
/// - Starts with non-invasive discovery (`SELECT MF`, `EF.CardAccess` 011C,
///   `SELECT` ICAO LDS1 AID `A0000002471001`) to report actual chip capabilities.
/// - Never attempts to bypass authentication, PIN, PACE, BAC, or EAC controls.
/// - Performs authorized reads only with user-supplied CAN (PACE) or MRZ (PACE/BAC).
class CnieService {
  CnieService(this._apduService);

  /// Standard ICAO Doc 9303 LDS1 eMRTD Application Identifier.
  static const List<int> icaoEmrtdAid = [
    0xA0,
    0x00,
    0x00,
    0x02,
    0x47,
    0x10,
    0x01,
  ];

  static const String _paceOidPrefix = '0.4.0.127.0.7.2.2.4.';

  final ApduService _apduService;

  /// Performs a non-invasive read-only capability probe on the connected card.
  ///
  /// Does not require credentials and never guesses secrets or PINs.
  Future<CnieProtocolProbeResult> probeCardProtocols() async {
    if (!_apduService.isConnected) {
      throw const ApduCommunicationException(
        'No ISO-DEP smart card is currently connected.',
      );
    }

    String? mfSw;
    bool cardAccessFound = false;
    String? cardAccessSw;
    int? cardAccessRawLength;
    String? efDirSw;
    var efDirAids = const <String>[];
    var paceCapabilities = const <PaceCapabilityInfo>[];
    bool icaoSelected = false;
    String? icaoSw;
    String? dg1Sw;
    int? dg1PublicBytesLength;

    // 1. Select Master File (3F00). Some chips are already at MF and return 6A82/6A86;
    //    either outcome is valid and logged transparently.
    final mfResp = await _apduService.sendCommand(
      Iso7816Command(
        cla: 0x00,
        ins: 0xA4,
        p1: 0x00,
        p2: 0x0C,
        data: const [0x3F, 0x00],
        label: 'Probe: SELECT MF (3F00)',
      ),
    );
    mfSw = mfResp.statusWordHex;

    // 2. Select EF.CardAccess (011C) to check publicly advertised PACE capabilities.
    final selectCaResp = await _apduService.sendCommand(
      Iso7816Command(
        cla: 0x00,
        ins: 0xA4,
        p1: 0x02,
        p2: 0x0C,
        data: const [0x01, 0x1C],
        label: 'Probe: SELECT EF.CardAccess (011C)',
      ),
    );
    cardAccessSw = selectCaResp.statusWordHex;

    if (selectCaResp.isSuccess) {
      final cardAccessBytes = await _readTransparentTlvFile(
        labelPrefix: 'Probe: READ EF.CardAccess',
      );
      if (cardAccessBytes != null && cardAccessBytes.isNotEmpty) {
        cardAccessFound = true;
        cardAccessRawLength = cardAccessBytes.length;
        paceCapabilities = parseCardAccessPaceCapabilities(cardAccessBytes);
      }
    }

    // 2b. Check standard ISO 7816-4 EF.DIR (2F00) for publicly advertised AIDs.
    final selectDirResp = await _apduService.sendCommand(
      Iso7816Command(
        cla: 0x00,
        ins: 0xA4,
        p1: 0x02,
        p2: 0x0C,
        data: const [0x2F, 0x00],
        label: 'Probe: SELECT EF.DIR (2F00)',
      ),
    );
    efDirSw = selectDirResp.statusWordHex;
    if (selectDirResp.isSuccess) {
      final efDirBytes = await _readTransparentTlvFile(
        labelPrefix: 'Probe: READ EF.DIR',
      );
      if (efDirBytes != null && efDirBytes.isNotEmpty) {
        efDirAids = parseEfDirApplicationIds(efDirBytes);
      }
    }

    // 3. Attempt to select standard ICAO Doc 9303 eMRTD Applet (A0000002471001).
    final selectIcaoResp = await _apduService.sendCommand(
      Iso7816Command(
        cla: 0x00,
        ins: 0xA4,
        p1: 0x04,
        p2: 0x0C,
        data: icaoEmrtdAid,
        label: 'Probe: SELECT ICAO eMRTD Applet',
      ),
    );
    icaoSw = selectIcaoResp.statusWordHex;
    icaoSelected = selectIcaoResp.isSuccess;

    // 4. If ICAO applet selected, check whether EF.DG1 enforces access control (expected 6982).
    if (icaoSelected) {
      final selectDg1Resp = await _apduService.sendCommand(
        Iso7816Command(
          cla: 0x00,
          ins: 0xA4,
          p1: 0x02,
          p2: 0x0C,
          data: const [0x01, 0x01],
          label: 'Probe: Check EF.DG1 Access Control',
        ),
      );
      dg1Sw = selectDg1Resp.statusWordHex;
      if (selectDg1Resp.isSuccess) {
        final dg1Head = await _apduService.sendCommand(
          Iso7816Command(
            cla: 0x00,
            ins: 0xB0,
            p1: 0x00,
            p2: 0x00,
            le: 4,
            label: 'Probe: Check EF.DG1 Public Read',
          ),
        );
        if (dg1Head.isSuccess && dg1Head.data.isNotEmpty) {
          dg1PublicBytesLength = dg1Head.data.length;
        }
      }
    }

    final summary = _buildProbeSummary(
      cardAccessFound: cardAccessFound,
      paceCapabilities: paceCapabilities,
      icaoSelected: icaoSelected,
      icaoSw: icaoSw,
      dg1Sw: dg1Sw,
    );

    return CnieProtocolProbeResult(
      probedAt: DateTime.now(),
      masterFileStatusWord: mfSw,
      cardAccessFound: cardAccessFound,
      cardAccessStatusWord: cardAccessSw,
      cardAccessRawLength: cardAccessRawLength,
      efDirStatusWord: efDirSw,
      efDirApplicationIds: efDirAids,
      paceCapabilities: paceCapabilities,
      icaoAppletSelected: icaoSelected,
      icaoAppletStatusWord: icaoSw,
      dg1UnauthenticatedStatusWord: dg1Sw,
      dg1PublicBytesLength: dg1PublicBytesLength,
      summary: summary,
    );
  }

  /// Performs credential-free **Auto NFC / CNIE v1** inspection on the detected card
  /// without requiring CAN, MRZ, camera, or barcode input.
  Future<AutoNfcInspectionReport> inspectCardAuto(
    CardTechnicalInfo cardInfo,
  ) async {
    if (!cardInfo.isIsoDepSupported || !_apduService.isConnected) {
      return buildAutoInspectionReport(cardInfo: cardInfo, probe: null);
    }
    final probe = await probeCardProtocols();
    return buildAutoInspectionReport(cardInfo: cardInfo, probe: probe);
  }

  /// Classifies card capabilities and determines whether a documented credential-free
  /// method exists or which credential / official SDK is required.
  static AutoNfcInspectionReport buildAutoInspectionReport({
    required CardTechnicalInfo cardInfo,
    CnieProtocolProbeResult? probe,
  }) {
    final now = probe?.probedAt ?? DateTime.now();
    if (!cardInfo.isIsoDepSupported || probe == null) {
      return AutoNfcInspectionReport(
        inspectedAt: now,
        cardInfo: cardInfo,
        probeResult: probe,
        diagnosis: AutoNfcDiagnosis.notIsoDep,
        supportsCredentialFreeAuth: false,
        supportsPaceCan: false,
        supportsPaceMrz: false,
        supportsBacMrz: false,
        requiredCredentialOrSdkEn: 'ISO-DEP (ISO 14443-4) smart card interface not detected on this tag. Ensure the card is a contactless CNIE/eID smart card.',
        requiredCredentialOrSdkFr: 'Interface carte à puce ISO-DEP (ISO 14443-4) non détectée. Vérifiez que la carte est bien une CNIE sans contact.',
        requiredCredentialOrSdkAr: 'واجهة البطاقة الذكية ISO-DEP (ISO 14443-4) غير متوفرة في هذه البطاقة.',
      );
    }

    if (probe.dg1PublicBytesLength != null && probe.dg1PublicBytesLength! > 0) {
      return AutoNfcInspectionReport(
        inspectedAt: now,
        cardInfo: cardInfo,
        probeResult: probe,
        diagnosis: AutoNfcDiagnosis.publicDg1Readable,
        supportsCredentialFreeAuth: true,
        supportsPaceCan: probe.supportsPace,
        supportsPaceMrz: probe.supportsPace,
        supportsBacMrz: probe.icaoAppletSelected,
        requiredCredentialOrSdkEn: 'EF.DG1 responded with SW 9000 without authentication (unprotected test profile).',
        requiredCredentialOrSdkFr: 'EF.DG1 a répondu SW 9000 sans authentification (profil de test non protégé).',
        requiredCredentialOrSdkAr: 'استجاب الملف EF.DG1 بالحالة 9000 بدون مصادقة (بطاقة اختبار غير محمية).',
      );
    }

    if (probe.cardAccessFound && probe.supportsPace) {
      return AutoNfcInspectionReport(
        inspectedAt: now,
        cardInfo: cardInfo,
        probeResult: probe,
        diagnosis: AutoNfcDiagnosis.paceCanOrMrzRequired,
        supportsCredentialFreeAuth: false,
        supportsPaceCan: true,
        supportsPaceMrz: true,
        supportsBacMrz: false,
        requiredCredentialOrSdkEn: 'EF.CardAccess advertises PACE (CNIE v2 / PACE eMRTD). Credential-free reading is blocked by chip access control; provide the 6-digit CAN (PACE-CAN) or MRZ (PACE-MRZ).',
        requiredCredentialOrSdkFr: 'EF.CardAccess annonce PACE (CNIE v2 / eMRTD). La lecture sans justificatif est bloquée : saisissez le CAN à 6 chiffres (PACE-CAN) ou la zone MRZ (PACE-MRZ).',
        requiredCredentialOrSdkAr: 'تعلن البطاقة عن بروتوكول PACE (الجيل الثاني). القراءة بدون رمز غير مسموحة؛ يلزم رمز CAN (6 أرقام) أو بيانات MRZ.',
      );
    }

    if (probe.icaoAppletSelected) {
      return AutoNfcInspectionReport(
        inspectedAt: now,
        cardInfo: cardInfo,
        probeResult: probe,
        diagnosis: AutoNfcDiagnosis.bacMrzRequired,
        supportsCredentialFreeAuth: false,
        supportsPaceCan: false,
        supportsPaceMrz: false,
        supportsBacMrz: true,
        requiredCredentialOrSdkEn:
            'ICAO eMRTD applet selected (9000) without EF.CardAccess/PACE (DG1 SW ${probe.dg1UnauthenticatedStatusWord ?? 'N/A'}). Requires MRZ (Document Number, Birth Date, Expiry Date) for BAC-MRZ, or official national SDK if non-MRZ.',
        requiredCredentialOrSdkFr:
            'Applet ICAO eMRTD sélectionné (9000) sans EF.CardAccess/PACE (DG1 SW ${probe.dg1UnauthenticatedStatusWord ?? 'N/A'}). Nécessite les 3 champs MRZ (BAC-MRZ) ou le SDK national officiel.',
        requiredCredentialOrSdkAr:
            'تم تحديد تطبيق ICAO eMRTD (9000) بدون EF.CardAccess/PACE (DG1: ${probe.dg1UnauthenticatedStatusWord ?? 'N/A'}). يلزم إدخال بيانات MRZ (BAC-MRZ) أو حزمة التطوير الرسمية للبطاقة.',
      );
    }

    return AutoNfcInspectionReport(
      inspectedAt: now,
      cardInfo: cardInfo,
      probeResult: probe,
      diagnosis: AutoNfcDiagnosis.proprietaryCnieV1OrOther,
      supportsCredentialFreeAuth: false,
      supportsPaceCan: false,
      supportsPaceMrz: false,
      supportsBacMrz: false,
      requiredCredentialOrSdkEn:
          'ISO-DEP responded, but EF.CardAccess (${probe.cardAccessStatusWord ?? 'N/A'}) and standard ICAO eMRTD applet (SW ${probe.icaoAppletStatusWord ?? 'N/A'}) are absent. Typical of CNIE v1 / proprietary eID applet: requires the official DGSN CNIE v1 technical specification or authorized SDK and cardholder credentials.',
      requiredCredentialOrSdkFr:
          'ISO-DEP actif, mais EF.CardAccess (${probe.cardAccessStatusWord ?? 'N/A'}) et l\'applet ICAO eMRTD (SW ${probe.icaoAppletStatusWord ?? 'N/A'}) sont absents. Profil typique CNIE v1 / applet propriétaire : nécessite la spécification officielle DGSN ou le SDK agréé.',
      requiredCredentialOrSdkAr:
          'اتصال ISO-DEP ناجح، لكن EF.CardAccess (${probe.cardAccessStatusWord ?? 'N/A'}) وتطبيق ICAO eMRTD (${probe.icaoAppletStatusWord ?? 'N/A'}) غير متوفرين. هذا يطابق بطاقة الجيل الأول (CNIE v1) أو تطبيقاً خاصاً يتطلب المواصفة أو الحزمة البرمجية الرسمية من المديرية العامة للأمن الوطني.',
    );
  }

  /// Extracts Application Identifiers (tag `4F`) from `EF.DIR` (`2F00`) templates (`61`).
  static List<String> parseEfDirApplicationIds(Uint8List bytes) {
    final aids = <String>[];
    var i = 0;
    while (i + 2 < bytes.length) {
      final tag = bytes[i];
      if (tag == 0x00 || tag == 0xFF) {
        i++;
        continue;
      }
      if (tag == 0x4F) {
        final len = bytes[i + 1];
        if (i + 2 + len <= bytes.length && len > 0) {
          final aidHex = formatHex(bytes.sublist(i + 2, i + 2 + len))
              .replaceAll(' ', '');
          if (!aids.contains(aidHex)) aids.add(aidHex);
          i += 2 + len;
          continue;
        }
      }
      i++;
    }
    return List.unmodifiable(aids);
  }

  /// Non-invasively inspects ONLY `EF.CardAccess` (`011C`) at MF without selecting
  /// the ICAO applet (`A0000002471001`) or `EF.DG1`.
  ///
  /// Keeping the card at MF is critical before running PACE with CAN, because many
  /// eID chips (including CNIE v2) reject re-selecting MF (`3F00`) once an application
  /// AID has been selected.
  Future<CnieProtocolProbeResult> probeCardAccessForPace() async {
    if (!_apduService.isConnected) {
      throw const ApduCommunicationException(
        'No ISO-DEP smart card is currently connected.',
      );
    }

    bool cardAccessFound = false;
    String? cardAccessSw;
    int? cardAccessRawLength;
    var paceCapabilities = const <PaceCapabilityInfo>[];

    // Read EF.CardAccess directly from MF (fresh card power-on is already at MF).
    final selectCaResp = await _apduService.sendCommand(
      Iso7816Command(
        cla: 0x00,
        ins: 0xA4,
        p1: 0x02,
        p2: 0x0C,
        data: const [0x01, 0x1C],
        label: 'PACE Check: SELECT EF.CardAccess (011C)',
      ),
    );
    cardAccessSw = selectCaResp.statusWordHex;

    if (selectCaResp.isSuccess) {
      final cardAccessBytes = await _readTransparentTlvFile(
        labelPrefix: 'PACE Check: READ EF.CardAccess',
      );
      if (cardAccessBytes != null && cardAccessBytes.isNotEmpty) {
        cardAccessFound = true;
        cardAccessRawLength = cardAccessBytes.length;
        paceCapabilities = parseCardAccessPaceCapabilities(cardAccessBytes);
      }
    }

    final hasClientPace = paceCapabilities.any((p) => p.isSupportedByClient);
    final summary = cardAccessFound && hasClientPace
        ? 'EF.CardAccess verified (${paceCapabilities.map((p) => p.displayName).join(', ')}). Proceeding to PACE CAN authentication.'
        : cardAccessFound && paceCapabilities.isNotEmpty
        ? 'EF.CardAccess found, but advertised PACE profile(s) (${paceCapabilities.map((p) => p.displayName).join(', ')}) are not supported by the current PACE client.'
        : 'EF.CardAccess (011C) returned SW $cardAccessSw at MF.';

    return CnieProtocolProbeResult(
      probedAt: DateTime.now(),
      masterFileStatusWord: 'MF (active)',
      cardAccessFound: cardAccessFound,
      cardAccessStatusWord: cardAccessSw,
      cardAccessRawLength: cardAccessRawLength,
      paceCapabilities: paceCapabilities,
      icaoAppletSelected: false,
      icaoAppletStatusWord: 'Deferred until PACE',
      summary: summary,
    );
  }

  /// Performs an officially documented PACE-CAN, PACE-MRZ, or BAC-MRZ read
  /// of authorized identity data (DG1, DG2, DG11, DG12) via `IcaoReader`.
  ///
  /// Strictly honors the requested [CnieAuthMethod] with zero silent fallback:
  /// - `paceCan`: uses `IcaoAccessKey.can` only; requires zero MRZ parameters.
  /// - `paceMrz`: uses `IcaoAccessKey.mrz` over PACE only; refuses silent BAC fallback.
  /// - `bacMrz`: uses `IcaoAccessKey.mrz` over BAC only.
  Future<CnieIdentityResult> readAuthorizedIdentity({
    required CnieCredentials credentials,
    void Function(double progress)? onProgress,
    void Function(CnieCanAuthStatus status, String message)? onStatusChange,
  }) async {
    if (!_apduService.isConnected) {
      const msg =
          'No ISO-DEP card connected. Place the Moroccan CNIE against the device and try again.';
      onStatusChange?.call(CnieCanAuthStatus.cardNotDetected, msg);
      return CnieIdentityResult.error(
        message: msg,
        canAuthStatus: CnieCanAuthStatus.cardNotDetected,
      );
    }

    final invalidStatus = credentials.method == CnieAuthMethod.paceCan
        ? CnieCanAuthStatus.invalidCan
        : CnieCanAuthStatus.invalidMrz;

    final IcaoAccessKey accessKey;
    try {
      accessKey = buildAccessKey(credentials);
    } on FormatException catch (error) {
      onStatusChange?.call(invalidStatus, error.message);
      return CnieIdentityResult.error(
        message: 'Invalid credential format: ${error.message}',
        canAuthStatus: invalidStatus,
      );
    } on ArgumentError catch (error) {
      final msg = 'Invalid credential input: ${error.message ?? error}';
      onStatusChange?.call(invalidStatus, msg);
      return CnieIdentityResult.error(
        message: msg,
        canAuthStatus: invalidStatus,
      );
    }

    final baseTransport = _apduService.createEidTransport();
    final transport = credentials.method == CnieAuthMethod.bacMrz
        ? _BacOnlyTransport(baseTransport)
        : baseTransport;
    final reader = IcaoReader(transport);

    final authStartMsg = switch (credentials.method) {
      CnieAuthMethod.paceCan => 'Initializing PACE-CAN authentication using the 6-digit CAN (no MRZ required)...',
      CnieAuthMethod.paceMrz =>
        'Initializing PACE-MRZ authentication using the 3 MRZ fields...',
      CnieAuthMethod.bacMrz =>
        'Initializing BAC-MRZ authentication using the 3 MRZ fields...',
    };
    onStatusChange?.call(CnieCanAuthStatus.authenticating, authStartMsg);

    var secureReported = false;
    try {
      final document = await reader.read(
        access: accessKey,
        parts: const {
          IcaoPart.face,
          IcaoPart.personalDetails,
          IcaoPart.documentDetails,
        },
        acceptExpired: true,
        verifySignatures: false,
        verifyCard: false,
        showPrivateData: true,
        onProgress: (fraction) {
          if (!secureReported && fraction >= 0.11) {
            secureReported = true;
            onStatusChange?.call(
              CnieCanAuthStatus.secureCommunicationEstablished,
              'Secure messaging established — reading authorized identity Data Groups (DG1, DG2, DG11, DG12)...',
            );
          }
          onProgress?.call(fraction);
        },
      );

      // Enforce strict mode isolation: never accept silent BAC fallback in PACE-MRZ mode.
      if (credentials.method == CnieAuthMethod.paceMrz &&
          document.accessProtocol != IcaoAccessProtocol.pace) {
        const msg =
            'PACE-MRZ is not supported by this card (only BAC responded). '
            'Switch explicitly to BAC-MRZ mode to read this card.';
        onStatusChange?.call(CnieCanAuthStatus.unsupportedProtocol, msg);
        return CnieIdentityResult.unsupported(
          message: msg,
          canAuthStatus: CnieCanAuthStatus.unsupportedProtocol,
        );
      }

      IcaoPassiveAuthentication? localPassive;
      try {
        if (document.sod.isNotEmpty) {
          localPassive = IcaoPassiveAuthenticator().verify(
            sod: document.sod,
            dataGroups: document.dataGroups,
          );
        }
      } catch (_) {
        localPassive = null;
      }

      final result = mapDocumentToResult(
        document,
        passiveAuthOverride: localPassive,
      );
      onStatusChange?.call(
        CnieCanAuthStatus.dataSuccessfullyRetrieved,
        result.statusMessage,
      );
      return result;
    } on IcaoAccessException catch (error) {
      final swInfo = error.statusWord != null
          ? ' [SW ${error.statusWord!.toRadixString(16).padLeft(4, '0').toUpperCase()}]'
          : '';
      return switch (error.reason) {
        IcaoAccessFailure.wrongKey => () {
          final modeLabel = switch (credentials.method) {
            CnieAuthMethod.paceCan => '6-digit CAN (PACE-CAN)',
            CnieAuthMethod.paceMrz => 'MRZ fields (PACE-MRZ)',
            CnieAuthMethod.bacMrz => 'MRZ fields (BAC-MRZ)',
          };
          final msg =
              'Authentication failed$swInfo: the card rejected the provided $modeLabel '
              '(${error.message}). Verify the printed characters and hold the card steady.';
          onStatusChange?.call(CnieCanAuthStatus.authenticationFailure, msg);
          return CnieIdentityResult.error(
            message: msg,
            fieldStatus: IdentityFieldStatus.protected,
            canAuthStatus: CnieCanAuthStatus.authenticationFailure,
          );
        }(),
        IcaoAccessFailure.unsupported => () {
          final msg = switch (credentials.method) {
            CnieAuthMethod.paceCan =>
              'PACE-CAN is unsupported by this card$swInfo (${error.message}). '
                  'You can switch explicitly to PACE-MRZ or BAC-MRZ mode.',
            CnieAuthMethod.paceMrz =>
              'PACE-MRZ is unsupported by this card$swInfo (${error.message}). '
                  'You can switch explicitly to BAC-MRZ mode.',
            CnieAuthMethod.bacMrz =>
              'BAC-MRZ is unsupported by this card$swInfo (${error.message}). '
                  'PACE-only cards require PACE-CAN or PACE-MRZ mode.',
          };
          onStatusChange?.call(CnieCanAuthStatus.unsupportedProtocol, msg);
          return CnieIdentityResult.unsupported(
            message: msg,
            canAuthStatus: CnieCanAuthStatus.unsupportedProtocol,
          );
        }(),
        IcaoAccessFailure.protocolError => () {
          final isBacRejected =
              credentials.method == CnieAuthMethod.bacMrz &&
              (error.statusWord == 0x6982 ||
                  error.statusWord == 0x6D00 ||
                  error.statusWord == 0x6A81);
          if (isBacRejected) {
            final msg =
                'BAC-MRZ is disabled on this PACE-only card$swInfo (${error.message}). '
                'Switch explicitly to PACE-CAN or PACE-MRZ mode.';
            onStatusChange?.call(CnieCanAuthStatus.unsupportedProtocol, msg);
            return CnieIdentityResult.unsupported(
              message: msg,
              canAuthStatus: CnieCanAuthStatus.unsupportedProtocol,
            );
          }
          final msg =
              'Authentication protocol error$swInfo during ${credentials.method.name} handshake: ${error.message}';
          onStatusChange?.call(CnieCanAuthStatus.authenticationFailure, msg);
          return CnieIdentityResult.error(
            message: msg,
            canAuthStatus: CnieCanAuthStatus.authenticationFailure,
          );
        }(),
      };
    } on IcaoDocumentRejectedException catch (error) {
      final msg =
          'Security verification rejected the chip response (${error.reason.name}): '
          '${error.cause ?? error.toString()}';
      onStatusChange?.call(CnieCanAuthStatus.authenticationFailure, msg);
      return CnieIdentityResult.error(
        message: msg,
        canAuthStatus: CnieCanAuthStatus.authenticationFailure,
      );
    } on IcaoSecureMessagingException catch (error) {
      final msg =
          'Secure messaging integrity error: ${error.message}. Keep the card still and retry.';
      onStatusChange?.call(CnieCanAuthStatus.authenticationFailure, msg);
      return CnieIdentityResult.error(
        message: msg,
        canAuthStatus: CnieCanAuthStatus.authenticationFailure,
      );
    } on CardTransportException catch (error) {
      onStatusChange?.call(CnieCanAuthStatus.cardNotDetected, error.message);
      return CnieIdentityResult.error(
        message: error.message,
        canAuthStatus: CnieCanAuthStatus.cardNotDetected,
      );
    } on CardException catch (error) {
      final swHex = error.statusWord
          .toRadixString(16)
          .padLeft(4, '0')
          .toUpperCase();
      final isProtected =
          error.statusWord == 0x6982 ||
          error.statusWord == 0x6985 ||
          error.statusWord == 0x6983;
      if (isProtected) {
        final msg =
            'Authorization required (SW $swHex during ${error.command}). '
            'The chip enforces additional access control (such as EAC Terminal Authentication '
            'or official DGSN authorization certificates).';
        onStatusChange?.call(CnieCanAuthStatus.authorizationRequired, msg);
        return CnieIdentityResult.protected(
          message: msg,
          canAuthStatus: CnieCanAuthStatus.authorizationRequired,
        );
      }
      final isUnsupported =
          error.statusWord == 0x6A82 ||
          error.statusWord == 0x6A81 ||
          error.statusWord == 0x6D00;
      if (isUnsupported) {
        final msg =
            'Unsupported card applet or file (SW $swHex — '
            '${describeStatusWord(error.statusWord >> 8, error.statusWord & 0xFF)}) '
            'during ${error.command}.';
        onStatusChange?.call(CnieCanAuthStatus.unsupportedProtocol, msg);
        return CnieIdentityResult.unsupported(
          message: msg,
          canAuthStatus: CnieCanAuthStatus.unsupportedProtocol,
        );
      }
      final msg =
          'Smart card returned SW $swHex (${describeStatusWord(error.statusWord >> 8, error.statusWord & 0xFF)}) '
          'during ${error.command}.';
      onStatusChange?.call(CnieCanAuthStatus.authenticationFailure, msg);
      return CnieIdentityResult.error(
        message: msg,
        canAuthStatus: CnieCanAuthStatus.authenticationFailure,
      );
    } catch (error) {
      final msg = 'Unexpected error while reading CNIE: $error';
      onStatusChange?.call(CnieCanAuthStatus.authenticationFailure, msg);
      return CnieIdentityResult.error(
        message: msg,
        canAuthStatus: CnieCanAuthStatus.authenticationFailure,
      );
    }
  }

  /// Strict validation for the Moroccan CNIE 6-digit Card Access Number (CAN).
  /// Returns `null` when valid, or an error message without ever echoing the CAN.
  static String? validateSixDigitCan(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) {
      return 'Enter the 6-digit Card Access Number (CAN) printed on the CNIE.';
    }
    if (!RegExp(r'^\d+$').hasMatch(trimmed)) {
      return 'CAN must contain numeric digits (0–9) only.';
    }
    if (trimmed.length != 6) {
      return 'CAN must be exactly 6 digits (entered ${trimmed.length}/6).';
    }
    return null;
  }

  /// Validates the 3 MRZ fields exclusively for `PACE-MRZ` and `BAC-MRZ` modes.
  /// Never called during `PACE-CAN`.
  static ({
    String? error,
    String? documentNumber,
    DateTime? birthDate,
    DateTime? expiryDate,
  })
  validateMrzFields({
    required String documentNumber,
    required String birthDateIso,
    required String expiryDateIso,
  }) {
    final doc = documentNumber.trim().toUpperCase().replaceAll(
      RegExp(r'\s+'),
      '',
    );
    if (doc.isEmpty || !RegExp(r'^[A-Z0-9<]{4,14}$').hasMatch(doc)) {
      return (
        error: 'Enter a valid Document / CIN Number (letters & digits only).',
        documentNumber: null,
        birthDate: null,
        expiryDate: null,
      );
    }
    final dob = _parseStrictIsoDate(birthDateIso);
    if (dob == null) {
      return (
        error: 'Enter a valid Date of Birth in YYYY-MM-DD format.',
        documentNumber: null,
        birthDate: null,
        expiryDate: null,
      );
    }
    final exp = _parseStrictIsoDate(expiryDateIso);
    if (exp == null) {
      return (
        error: 'Enter a valid Expiration Date in YYYY-MM-DD format.',
        documentNumber: null,
        birthDate: null,
        expiryDate: null,
      );
    }
    if (!exp.isAfter(dob)) {
      return (
        error: 'Expiration Date must be after Date of Birth.',
        documentNumber: null,
        birthDate: null,
        expiryDate: null,
      );
    }
    return (error: null, documentNumber: doc, birthDate: dob, expiryDate: exp);
  }

  static DateTime? _parseStrictIsoDate(String raw) {
    final m = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$').firstMatch(raw.trim());
    if (m == null) return null;
    final y = int.parse(m.group(1)!);
    final mo = int.parse(m.group(2)!);
    final d = int.parse(m.group(3)!);
    if (y < 1900 || y > 2150 || mo < 1 || mo > 12 || d < 1 || d > 31) {
      return null;
    }
    final dt = DateTime.utc(y, mo, d);
    return (dt.year == y && dt.month == mo && dt.day == d) ? dt : null;
  }

  /// Validates and builds an `IcaoAccessKey` from user-supplied CAN or MRZ input.
  ///
  /// - `paceCan`: validates ONLY the 6-digit CAN and builds `IcaoAccessKey.can`.
  /// - `paceMrz` / `bacMrz`: validates ONLY the MRZ input and builds `IcaoAccessKey.mrz`.
  static IcaoAccessKey buildAccessKey(CnieCredentials credentials) {
    switch (credentials.method) {
      case CnieAuthMethod.paceCan:
        final cleanedCan = (credentials.can ?? '').replaceAll(
          RegExp(r'\s+'),
          '',
        );
        final error = validateSixDigitCan(cleanedCan);
        if (error != null) {
          throw FormatException(error);
        }
        return IcaoAccessKey.can(cleanedCan);
      case CnieAuthMethod.paceMrz:
      case CnieAuthMethod.bacMrz:
        final fullMrz = credentials.mrzFullText?.trim();
        if (fullMrz != null && fullMrz.isNotEmpty) {
          return IcaoAccessKey.fromMrz(fullMrz);
        }
        final docNum = (credentials.documentNumber ?? '')
            .trim()
            .toUpperCase()
            .replaceAll(RegExp(r'\s+'), '');
        final dob = credentials.dateOfBirth;
        final exp = credentials.expirationDate;
        if (docNum.isEmpty || dob == null || exp == null) {
          throw const FormatException(
            'Provide Document Number, Date of Birth (YYYY-MM-DD), and Expiration Date (YYYY-MM-DD).',
          );
        }
        return IcaoAccessKey.mrz(
          documentNumber: docNum,
          birthDate: PartialDate(dob.year, dob.month, dob.day),
          expiryDate: exp,
        );
    }
  }

  /// Parses DER-encoded `EF.CardAccess` (`SET OF SecurityInfo`) to list PACE OIDs.
  static List<PaceCapabilityInfo> parseCardAccessPaceCapabilities(
    Uint8List bytes,
  ) {
    final results = <PaceCapabilityInfo>[];
    final root = _DerNode.tryParse(bytes);
    if (root == null || root.tag != 0x31) return results;

    for (final seq in root.children) {
      if (seq.tag != 0x30 || seq.children.isEmpty) continue;
      final oidNode = seq.children[0];
      if (oidNode.tag != 0x06) continue;
      final oid = _decodeOid(oidNode.value);
      if (oid == null || !oid.startsWith(_paceOidPrefix)) continue;

      // PACEInfo has 11 OID arcs: 0.4.0.127.0.7.2.2.4.<mapping>.<cipher>
      final arcs = oid.split('.');
      if (arcs.length != 11) continue;

      final version = seq.children.length > 1 && seq.children[1].tag == 0x02
          ? _decodeSmallInt(seq.children[1].value) ?? 0
          : 0;
      final paramId = seq.children.length > 2 && seq.children[2].tag == 0x02
          ? _decodeSmallInt(seq.children[2].value)
          : null;

      final kind = int.tryParse(arcs[9]);
      final cipher = int.tryParse(arcs[10]);
      // JMRTD 0.8.8 (Android) supports GM (1,2), IM (3,4), and CAM (6) with AES/3DES.
      final isSupported =
          version == 2 &&
          (kind == 1 || kind == 2 || kind == 3 || kind == 4 || kind == 6) &&
          cipher != null &&
          cipher >= 1 &&
          cipher <= 4 &&
          !(kind == 6 && cipher == 1);

      results.add(
        PaceCapabilityInfo(
          oid: oid,
          displayName: describePaceOid(oid, parameterId: paramId),
          version: version,
          parameterId: paramId,
          isSupportedByClient: isSupported,
        ),
      );
    }

    return List.unmodifiable(results);
  }

  /// Human-readable description of a BSI TR-03110 / ICAO 9303 PACE OID.
  static String describePaceOid(String oid, {int? parameterId}) {
    final arcs = oid.split('.');
    if (!oid.startsWith(_paceOidPrefix) || arcs.length != 11) {
      return 'OID $oid';
    }
    final kindLabel = switch (arcs[9]) {
      '1' => 'PACE-DH-GM',
      '2' => 'PACE-ECDH-GM',
      '3' => 'PACE-DH-IM',
      '4' => 'PACE-ECDH-IM',
      '6' => 'PACE-ECDH-CAM',
      _ => 'PACE-Kind(${arcs[9]})',
    };
    final cipherLabel = switch (arcs[10]) {
      '1' => '3DES-CBC-CBC',
      '2' => 'AES-CBC-CMAC-128',
      '3' => 'AES-CBC-CMAC-192',
      '4' => 'AES-CBC-CMAC-256',
      _ => 'Cipher(${arcs[10]})',
    };
    final curveLabel = switch (parameterId) {
      0 => '1024-bit MODP (160)',
      1 => '2048-bit MODP (224)',
      2 => '2048-bit MODP (256)',
      8 => 'NIST P-192',
      9 => 'Brainpool P192r1',
      10 => 'NIST P-224',
      11 => 'Brainpool P224r1',
      12 => 'NIST P-256',
      13 => 'Brainpool P256r1',
      14 => 'Brainpool P320r1',
      15 => 'NIST P-384',
      16 => 'Brainpool P384r1',
      17 => 'Brainpool P512r1',
      18 => 'NIST P-521',
      _ => parameterId == null ? null : 'Param $parameterId',
    };
    return curveLabel == null
        ? '$kindLabel-$cipherLabel'
        : '$kindLabel-$cipherLabel ($curveLabel)';
  }

  /// Computes total DER TLV encoded length from the leading bytes of a file.
  static int? computeDerTotalLength(Uint8List head) {
    if (head.length < 2) return null;
    var index = 0;
    // Tag
    final firstTag = head[index++];
    if ((firstTag & 0x1F) == 0x1F) {
      while (index < head.length && (head[index] & 0x80) != 0) {
        index++;
      }
      index++;
    }
    if (index >= head.length) return null;
    final lenByte = head[index++];
    if (lenByte < 0x80) {
      return index + lenByte;
    }
    final numLenBytes = lenByte & 0x7F;
    if (numLenBytes == 0 ||
        numLenBytes > 3 ||
        index + numLenBytes > head.length) {
      return null;
    }
    var length = 0;
    for (var i = 0; i < numLenBytes; i++) {
      length = (length << 8) | head[index++];
    }
    return index + length;
  }

  Future<Uint8List?> _readTransparentTlvFile({
    required String labelPrefix,
  }) async {
    final headResp = await _apduService.sendCommand(
      Iso7816Command(
        cla: 0x00,
        ins: 0xB0,
        p1: 0x00,
        p2: 0x00,
        le: 8,
        label: '$labelPrefix (header)',
      ),
    );
    if (!headResp.isSuccess && headResp.statusWord != 0x6282) {
      return null;
    }
    final head = headResp.data;
    final totalSize = computeDerTotalLength(head);
    if (totalSize == null || totalSize <= 0 || totalSize > 16384) {
      return head;
    }
    if (totalSize <= head.length) {
      return Uint8List.fromList(head.sublist(0, totalSize));
    }

    final builder = BytesBuilder(copy: false)..add(head);
    while (builder.length < totalSize) {
      final offset = builder.length;
      final remaining = totalSize - offset;
      final chunkLen = remaining > 0xDF ? 0xDF : remaining;
      final chunkResp = await _apduService.sendCommand(
        Iso7816Command(
          cla: 0x00,
          ins: 0xB0,
          p1: (offset >> 8) & 0x7F,
          p2: offset & 0xFF,
          le: chunkLen,
          label: '$labelPrefix (@$offset, $chunkLen B)',
        ),
      );
      if (!chunkResp.isSuccess && chunkResp.statusWord != 0x6282) {
        break;
      }
      if (chunkResp.data.isEmpty) break;
      builder.add(chunkResp.data);
    }
    return builder.takeBytes();
  }

  static String _buildProbeSummary({
    required bool cardAccessFound,
    required List<PaceCapabilityInfo> paceCapabilities,
    required bool icaoSelected,
    required String? icaoSw,
    required String? dg1Sw,
  }) {
    final hasPace = paceCapabilities.isNotEmpty;
    if (cardAccessFound && hasPace && icaoSelected) {
      final dg1Note = dg1Sw == '6982'
          ? ' Access control is active (unauthenticated EF.DG1 returned 6982).'
          : '';
      return 'Card exposes EF.CardAccess with ${paceCapabilities.length} PACE profile(s) '
          'and the ICAO Doc 9303 eMRTD applet (A0000002471001). '
          'Authorized reading is supported via CAN (PACE) or MRZ.$dg1Note';
    }
    if (icaoSelected && !hasPace) {
      return 'ICAO Doc 9303 eMRTD applet selected (9000), but no PACE profile was found in EF.CardAccess. '
          'MRZ-based BAC authentication may be required.';
    }
    if (cardAccessFound && hasPace && !icaoSelected) {
      return 'EF.CardAccess advertises PACE, but standard ICAO eMRTD applet (A0000002471001) '
          'returned SW ${icaoSw ?? 'ERR'}. This card may require a proprietary national eID AID.';
    }
    return 'ISO-DEP communication succeeded, but neither public EF.CardAccess nor the standard '
        'ICAO eMRTD applet (A0000002471001, SW ${icaoSw ?? 'ERR'}) was detected. '
        'This card uses a different or proprietary smart card application.';
  }

  static final RegExp _arabicScriptRegex = RegExp(
    r'[\u0600-\u06FF\u0750-\u077F\uFB50-\uFDFF\uFE70-\uFEFF]',
  );

  /// Maps a verified `IcaoDocument` (DG1, DG2, DG11, DG12) into a structured
  /// `CnieIdentityResult`, transparently distinguishing retrieved vs unsupported fields.
  static CnieIdentityResult mapDocumentToResult(
    IcaoDocument document, {
    IcaoPassiveAuthentication? passiveAuthOverride,
  }) {
    final mrz = document.mrz;
    final dg11 = document.personalDetails;

    final firstNameVal = mrz.firstNames.trim();
    final lastNameVal = mrz.lastName.trim();
    final birthVal = mrz.birthDate?.toString();
    final expiryVal = mrz.expiryDate == null
        ? null
        : _formatDate(mrz.expiryDate!);

    // On TD1 identity cards (including Moroccan CNIE v2), MRZ Line 1 positions 6..14
    // hold the document/card serial number, while the Moroccan CIN (e.g. AB123456)
    // is stored in MRZ optional data / DG11 personal number (when exposed).
    final primaryDocNum = mrz.documentNumber.trim();
    final optionalNum = mrz.optionalData.trim();
    final optionalNum2 = mrz.optionalData2.trim();
    final dg11PersonalNum = dg11?.personalNumber?.trim();
    final moroccanCin = CnieParserService.extractMoroccanCinFromMrz(
      optionalData1: optionalNum,
      optionalData2: optionalNum2,
      personalNumber: dg11PersonalNum,
      rawMrzText: mrz.text.trim().isEmpty ? null : mrz.text.trim(),
    );

    // Inspect EF.DG11 for Arabic names (e.g., Tag 5F0F otherNames or Arabic 5F0E),
    // birthplace (Tag 5F11), and permanent address (Tag 5F42).
    String? arabicFirstVal;
    String? arabicLastVal;
    final dg11FirstName = dg11?.firstNames?.trim();
    final dg11LastName = dg11?.lastName?.trim();
    if (dg11FirstName != null && _arabicScriptRegex.hasMatch(dg11FirstName)) {
      arabicFirstVal = dg11FirstName;
    }
    if (dg11LastName != null && _arabicScriptRegex.hasMatch(dg11LastName)) {
      arabicLastVal = dg11LastName;
    }
    if (arabicFirstVal == null && arabicLastVal == null && dg11 != null) {
      for (final other in dg11.otherNames) {
        final cleaned = other.trim();
        if (!_arabicScriptRegex.hasMatch(cleaned)) continue;
        final parts = cleaned
            .split(RegExp(r'\s+'))
            .where((p) => p.isNotEmpty)
            .toList();
        if (parts.length >= 2) {
          arabicFirstVal = parts.first;
          arabicLastVal = parts.sublist(1).join(' ');
        } else if (parts.length == 1) {
          arabicLastVal = parts.first;
        }
        break;
      }
    }

    String? birthPlaceFrVal;
    String? birthPlaceArVal;
    final rawBirthPlaceParts = dg11?.birthPlace
        ?.map((p) => p.trim())
        .where((p) => p.isNotEmpty)
        .toList();
    if (rawBirthPlaceParts != null && rawBirthPlaceParts.isNotEmpty) {
      final arParts = rawBirthPlaceParts
          .where(_arabicScriptRegex.hasMatch)
          .toList();
      final frParts = rawBirthPlaceParts
          .where((p) => !_arabicScriptRegex.hasMatch(p))
          .toList();
      if (frParts.isNotEmpty) birthPlaceFrVal = frParts.join(', ');
      if (arParts.isNotEmpty) birthPlaceArVal = arParts.join('، ');
    }

    final rawAddressParts = dg11?.address
        ?.map((p) => p.trim())
        .where((p) => p.isNotEmpty)
        .toList();
    final addressVal = (rawAddressParts != null && rawAddressParts.isNotEmpty)
        ? rawAddressParts.join(', ')
        : null;

    final genderCode = switch (mrz.sex) {
      Sex.male => 'M',
      Sex.female => 'F',
      Sex.unspecified => null,
    };
    final sexDisplay = switch (mrz.sex) {
      Sex.male => 'Male (M)',
      Sex.female => 'Female (F)',
      Sex.unspecified => 'Unspecified',
    };

    final photoBytes = document.photo;
    final rawFace = document.face;
    final IdentityFieldStatus photoStatus;
    final String? photoDetail;
    String? photoFormat;

    if (photoBytes != null && photoBytes.isNotEmpty) {
      photoStatus = IdentityFieldStatus.retrieved;
      photoFormat = rawFace?.format.name.toUpperCase() ?? 'IMAGE';
      photoDetail =
          'Decoded from EF.DG2 ($photoFormat, ${(photoBytes.length / 1024).toStringAsFixed(1)} KB)';
    } else if (document.decodingFailures.containsKey(IcaoDataGroup.dg2)) {
      photoStatus = IdentityFieldStatus.error;
      photoDetail =
          'EF.DG2 decoding failed: ${document.decodingFailures[IcaoDataGroup.dg2]}';
    } else {
      photoStatus = IdentityFieldStatus.unsupported;
      photoDetail = 'No facial image (EF.DG2) returned by the chip.';
    }

    final protocolName = switch (document.accessProtocol) {
      IcaoAccessProtocol.pace => 'PACE (Secure Messaging)',
      IcaoAccessProtocol.bac => 'BAC (Secure Messaging)',
      null => 'Unknown',
    };

    final passive = passiveAuthOverride ?? document.passiveAuthentication;
    final passiveSummary = passive == null
        ? 'Not run'
        : passive.isValid
        ? 'Valid (${passive.verifiedGroups.length} DGs hashed; CSCA chain ${passive.chain.name})'
        : 'Failed (${passive.failure ?? 'signature mismatch'})';

    final chipAuthSummary = switch (document.authenticity) {
      IcaoChipAuthenticity.chipAuthenticationMapping => 'Verified via PACE-CAM',
      IcaoChipAuthenticity.chipAuthentication =>
        'Verified via Chip Authentication',
      IcaoChipAuthenticity.activeAuthentication =>
        'Verified via Active Authentication',
      IcaoChipAuthenticity.notSupported => 'Not advertised by chip',
      null => 'Not evaluated',
    };

    final dgsRead =
        document.dataGroups.keys
            .map((dg) => 'EF.DG${dg.number}')
            .toList(growable: false)
          ..sort();

    const dg11UnavailableDetail =
        'Not exposed in ICAO EF.DG11 on this chip (may require EAC or official DGSN SDK).';

    return CnieIdentityResult(
      phase: CnieReadPhase.completed,
      canAuthStatus: CnieCanAuthStatus.dataSuccessfullyRetrieved,
      secureMessagingEstablished: true,
      dataGroupsRead: List.unmodifiable(dgsRead),
      statusMessage:
          'Authorized read completed via $protocolName. Data is held only in volatile memory.',
      firstName: IdentityField(
        label: 'First Name (FR)',
        status: firstNameVal.isNotEmpty
            ? IdentityFieldStatus.retrieved
            : IdentityFieldStatus.unsupported,
        value: firstNameVal.isNotEmpty ? firstNameVal : null,
        source: 'EF.DG1 (MRZ)',
        detail:
            dg11FirstName != null &&
                dg11FirstName.isNotEmpty &&
                !_arabicScriptRegex.hasMatch(dg11FirstName) &&
                dg11FirstName != firstNameVal
            ? 'DG11 Full Given Names: $dg11FirstName'
            : null,
      ),
      lastName: IdentityField(
        label: 'Last Name (FR)',
        status: lastNameVal.isNotEmpty
            ? IdentityFieldStatus.retrieved
            : IdentityFieldStatus.unsupported,
        value: lastNameVal.isNotEmpty ? lastNameVal : null,
        source: 'EF.DG1 (MRZ)',
        detail:
            dg11LastName != null &&
                dg11LastName.isNotEmpty &&
                !_arabicScriptRegex.hasMatch(dg11LastName) &&
                dg11LastName != lastNameVal
            ? 'DG11 Full Surname: $dg11LastName'
            : null,
      ),
      firstNameAr: IdentityField(
        label: 'First Name (AR)',
        status: arabicFirstVal != null
            ? IdentityFieldStatus.retrieved
            : IdentityFieldStatus.unsupported,
        value: arabicFirstVal,
        source: 'EF.DG11',
        detail: arabicFirstVal == null ? dg11UnavailableDetail : null,
      ),
      lastNameAr: IdentityField(
        label: 'Last Name (AR)',
        status: arabicLastVal != null
            ? IdentityFieldStatus.retrieved
            : IdentityFieldStatus.unsupported,
        value: arabicLastVal,
        source: 'EF.DG11',
        detail: arabicLastVal == null ? dg11UnavailableDetail : null,
      ),
      dateOfBirth: IdentityField(
        label: 'Date of Birth',
        status: birthVal != null
            ? IdentityFieldStatus.retrieved
            : IdentityFieldStatus.unsupported,
        value: birthVal,
        source: 'EF.DG1 (MRZ)',
      ),
      birthPlace: IdentityField(
        label: 'Birth Place (FR)',
        status: birthPlaceFrVal != null
            ? IdentityFieldStatus.retrieved
            : IdentityFieldStatus.unsupported,
        value: birthPlaceFrVal,
        source: 'EF.DG11',
        detail: birthPlaceFrVal == null ? dg11UnavailableDetail : null,
      ),
      birthPlaceAr: IdentityField(
        label: 'Birth Place (AR)',
        status: birthPlaceArVal != null
            ? IdentityFieldStatus.retrieved
            : IdentityFieldStatus.unsupported,
        value: birthPlaceArVal,
        source: 'EF.DG11',
        detail: birthPlaceArVal == null ? dg11UnavailableDetail : null,
      ),
      identityCardNumber: IdentityField(
        label: 'CIN Number',
        status: moroccanCin != null
            ? IdentityFieldStatus.retrieved
            : IdentityFieldStatus.unsupported,
        value: moroccanCin,
        source: dg11PersonalNum == moroccanCin && moroccanCin != null
            ? 'EF.DG11'
            : 'EF.DG1 (MRZ Optional)',
        detail: moroccanCin == null
            ? 'Moroccan CIN not present in DG1 optional data / DG11; cross-check with Camera OCR.'
            : null,
      ),
      documentNumber: IdentityField(
        label: 'Document Number (MRZ)',
        status: primaryDocNum.isNotEmpty
            ? IdentityFieldStatus.retrieved
            : IdentityFieldStatus.unsupported,
        value: primaryDocNum.isNotEmpty ? primaryDocNum : null,
        source: 'EF.DG1 (MRZ)',
      ),
      expirationDate: IdentityField(
        label: 'Expiration Date',
        status: expiryVal != null
            ? IdentityFieldStatus.retrieved
            : IdentityFieldStatus.unsupported,
        value: expiryVal,
        source: 'EF.DG1 (MRZ)',
        detail: mrz.isExpiredOn() ? 'Document is expired' : 'Valid date',
      ),
      address: IdentityField(
        label: 'Address',
        status: addressVal != null
            ? IdentityFieldStatus.retrieved
            : IdentityFieldStatus.unsupported,
        value: addressVal,
        source: 'EF.DG11',
        detail: addressVal == null ? dg11UnavailableDetail : null,
      ),
      genderField: IdentityField(
        label: 'Gender',
        status: genderCode != null
            ? IdentityFieldStatus.retrieved
            : IdentityFieldStatus.unsupported,
        value: genderCode,
        source: 'EF.DG1 (MRZ)',
        detail: sexDisplay,
      ),
      mrzText: mrz.text.trim().isEmpty ? null : mrz.text.trim(),
      photoStatus: photoStatus,
      photoDetail: photoDetail,
      photoBytes: photoBytes,
      photoFormat: photoFormat,
      nationality: mrz.nationality.isEmpty ? null : mrz.nationality,
      issuingState: mrz.issuingState.isEmpty ? null : mrz.issuingState,
      sex: sexDisplay,
      documentCode: mrz.documentCode.isEmpty ? null : mrz.documentCode,
      isDocumentExpired: mrz.isExpiredOn(),
      accessProtocolUsed: protocolName,
      passiveAuthSummary: passiveSummary,
      chipAuthSummary: chipAuthSummary,
      readAt: DateTime.now(),
    );
  }

  static String _formatDate(DateTime date) {
    final y = date.year.toString().padLeft(4, '0');
    final m = date.month.toString().padLeft(2, '0');
    final d = date.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }
}

/// Minimal DER/ASN.1 parser used exclusively for non-invasive `EF.CardAccess` inspection.
final class _DerNode {
  const _DerNode({
    required this.tag,
    required this.value,
    required this.children,
  });

  final int tag;
  final Uint8List value;
  final List<_DerNode> children;

  static _DerNode? tryParse(Uint8List bytes) {
    try {
      final parsed = _parseAt(bytes, 0);
      return parsed?.$1;
    } catch (_) {
      return null;
    }
  }

  static (_DerNode, int)? _parseAt(Uint8List bytes, int start) {
    if (start >= bytes.length) return null;
    var index = start;
    final firstTag = bytes[index++];
    var tag = firstTag;
    final isConstructed = (firstTag & 0x20) != 0;
    if ((firstTag & 0x1F) == 0x1F) {
      tag = firstTag;
      while (index < bytes.length) {
        final next = bytes[index++];
        tag = (tag << 8) | next;
        if ((next & 0x80) == 0) break;
      }
    }
    if (index >= bytes.length) return null;
    final lenByte = bytes[index++];
    int length;
    if (lenByte < 0x80) {
      length = lenByte;
    } else {
      final count = lenByte & 0x7F;
      if (count == 0 || count > 3 || index + count > bytes.length) return null;
      length = 0;
      for (var i = 0; i < count; i++) {
        length = (length << 8) | bytes[index++];
      }
    }
    if (index + length > bytes.length) return null;
    final value = Uint8List.sublistView(bytes, index, index + length);
    final children = <_DerNode>[];
    if (isConstructed) {
      var childOffset = 0;
      while (childOffset < value.length) {
        final child = _parseAt(value, childOffset);
        if (child == null) break;
        children.add(child.$1);
        childOffset = child.$2;
      }
    }
    return (
      _DerNode(tag: tag, value: value, children: children),
      index + length,
    );
  }
}

extension CnieJmrtdBridgeSupport on CnieService {
  /// Distinguishes NFC transport / connection-loss failures (`TAG_LOST`) from
  /// cryptographic incompatibility (`UNSUPPORTED_PROTOCOL`) and rejected credentials (`WRONG_KEY`).
  static ({CnieCanAuthStatus status, String message, bool isConnectionLoss})
  classifyNativeNfcError({
    required String code,
    required String message,
    required CnieAuthMethod method,
  }) {
    switch (code) {
      case 'TAG_LOST':
        return (
          status: CnieCanAuthStatus.cardNotDetected,
          message: message.isNotEmpty
              ? message
              : 'NFC connection lost during ${method.name}. Hold the CNIE flat against the antenna and retry.',
          isConnectionLoss: true,
        );
      case 'INVALID_CAN':
        return (
          status: CnieCanAuthStatus.invalidCan,
          message: message,
          isConnectionLoss: false,
        );
      case 'INVALID_MRZ':
        return (
          status: CnieCanAuthStatus.invalidMrz,
          message: message,
          isConnectionLoss: false,
        );
      case 'WRONG_KEY':
        return (
          status: CnieCanAuthStatus.authenticationFailure,
          message: message,
          isConnectionLoss: false,
        );
      case 'UNSUPPORTED_PROTOCOL':
        return (
          status: CnieCanAuthStatus.unsupportedProtocol,
          message: message,
          isConnectionLoss: false,
        );
      default:
        return (
          status: CnieCanAuthStatus.authenticationFailure,
          message: message,
          isConnectionLoss: false,
        );
    }
  }

  /// Maps a verified native JMRTD 0.8.8 payload (from `JmrtdNfcBridge`) into
  /// the application's standard [CnieIdentityResult] model.
  static CnieIdentityResult mapJmrtdPayloadToResult(
    Map<String, dynamic> payload,
  ) {
    final protocolUsed = payload['protocolUsed']?.toString() ?? 'PACE-CAN';
    final paceOid = payload['paceOid']?.toString();
    final paceParamId = payload['paceParameterId'];
    final dgsRead = (payload['dataGroupsRead'] as List<Object?>? ?? const [])
        .map((e) => e.toString().startsWith('EF.') ? e.toString() : 'EF.$e')
        .toList(growable: false);

    final docNumber = _cleanMrzStr(payload['documentNumber']?.toString());
    final optionalData1 = payload['optionalData1']?.toString();
    final optionalData2 = payload['optionalData2']?.toString();
    final personalNumber = payload['personalNumber']?.toString();
    final lastName = _cleanMrzStr(payload['primaryIdentifier']?.toString());
    final firstName = _cleanMrzStr(payload['secondaryIdentifier']?.toString());
    final dobIso = _formatYyMmDdToIso(
      payload['dateOfBirth']?.toString(),
      isExpiry: false,
    );
    final expIso = _formatYyMmDdToIso(
      payload['dateOfExpiry']?.toString(),
      isExpiry: true,
    );
    final nationality = _cleanMrzStr(payload['nationality']?.toString());
    final issuingState = _cleanMrzStr(payload['issuingState']?.toString());
    final genderRaw = _cleanMrzStr(payload['gender']?.toString());
    final genderDisplay = switch (genderRaw.toUpperCase()) {
      'MALE' || 'M' => 'Male (M)',
      'FEMALE' || 'F' => 'Female (F)',
      _ => genderRaw.isEmpty ? 'Unspecified' : genderRaw,
    };
    final mrzText = payload['mrzText']?.toString().trim();

    final moroccanCin = CnieParserService.extractMoroccanCinFromMrz(
      optionalData1: optionalData1,
      optionalData2: optionalData2,
      personalNumber: personalNumber,
      rawMrzText: mrzText,
    );

    final comAdvertised =
        (payload['comAdvertisedGroups'] as List<Object?>? ?? const [])
            .map((e) => e.toString())
            .toList(growable: false);

    final dgReports =
        (payload['dataGroupReports'] as List<Object?>? ?? const [])
            .whereType<Map<Object?, Object?>>()
            .map((m) {
              final statusStr = m['status']?.toString() ?? 'unavailable';
              final status = switch (statusStr) {
                'read' => DataGroupStatus.read,
                'protected' => DataGroupStatus.protected,
                'decodingError' => DataGroupStatus.decodingError,
                'transportError' => DataGroupStatus.transportError,
                _ => DataGroupStatus.unavailable,
              };
              return DataGroupReadReport(
                dg: m['dg']?.toString() ?? 'UNKNOWN',
                status: status,
                advertisedInCom: m['advertisedInCom'] as bool?,
                readStatus: m['readStatus']?.toString(),
                decodingStatus: m['decodingStatus']?.toString(),
                statusWord: m['statusWord']?.toString(),
                byteLength: m['byteLength'] as int?,
                detail: m['detail']?.toString(),
                decodingException: m['decodingException']?.toString(),
                tlvTags: List.unmodifiable(
                  (m['tlvTags'] as List<Object?>? ?? const [])
                      .whereType<Map<Object?, Object?>>()
                      .map(
                        (t) => TlvTagDiagnostic(
                          tag: t['tag']?.toString() ?? '',
                          length: (t['length'] as int?) ?? 0,
                          encoding: t['encoding']?.toString() ?? 'Unknown',
                          hasArabicUnicode: t['hasArabicUnicode'] == true,
                        ),
                      ),
                ),
              );
            })
            .toList(growable: false);

    DataGroupReadReport? reportFor(String dg) {
      for (final r in dgReports) {
        if (r.dg == dg) return r;
      }
      return null;
    }

    IdentityFieldStatus missingStatusForDg(String dg) {
      final r = reportFor(dg);
      if (r == null) return IdentityFieldStatus.unsupported;
      return switch (r.status) {
        DataGroupStatus.protected => IdentityFieldStatus.protected,
        DataGroupStatus.decodingError ||
        DataGroupStatus.transportError => IdentityFieldStatus.error,
        DataGroupStatus.unavailable ||
        DataGroupStatus.read => IdentityFieldStatus.unsupported,
      };
    }

    String missingDetailForDg(String dg, String fallback) {
      final r = reportFor(dg);
      if (r?.detail != null && r!.detail!.isNotEmpty) return r.detail!;
      return fallback;
    }

    final dg11NameOfHolder = payload['dg11NameOfHolder']?.toString().trim();
    final dg11RawTags =
        (payload['dg11RawTags'] as Map<Object?, Object?>? ?? const {}).map(
          (k, v) => MapEntry(k.toString().toUpperCase(), v.toString().trim()),
        );
    final dg11OtherNames =
        (payload['dg11OtherNames'] as List<Object?>? ?? const [])
            .map((e) => e.toString().trim())
            .where((s) => s.isNotEmpty)
            .toList(growable: false);
    final dg11Places =
        (payload['dg11PlaceOfBirth'] as List<Object?>? ?? const [])
            .map((e) => e.toString().trim())
            .where((s) => s.isNotEmpty)
            .toList(growable: false);
    final dg11Addresses = (payload['dg11Address'] as List<Object?>? ?? const [])
        .map((e) => e.toString().trim())
        .where((s) => s.isNotEmpty)
        .toList(growable: false);

    // Search all authorized DG11 name sources (5F0F otherNames, 5F0E nameOfHolder,
    // and raw UTF-8/Arabic TLV tags) — never transliterating French names into Arabic.
    final arabicNameCandidates = <String>[
      ...dg11OtherNames,
      if (dg11NameOfHolder != null && dg11NameOfHolder.isNotEmpty)
        dg11NameOfHolder,
      if (dg11RawTags['5F0F'] != null) dg11RawTags['5F0F']!,
      if (dg11RawTags['5F0E'] != null) dg11RawTags['5F0E']!,
    ];
    final arabicNameCandidate = arabicNameCandidates.firstWhere(
      (s) => CnieService._arabicScriptRegex.hasMatch(s),
      orElse: () => '',
    );
    String? arabicFirst;
    String? arabicLast;
    if (arabicNameCandidate.isNotEmpty) {
      if (arabicNameCandidate.contains('<<')) {
        // ICAO MRZ-style "LAST<<FIRST"
        final mrzParts = arabicNameCandidate
            .split('<<')
            .map((p) => p.replaceAll('<', ' ').trim())
            .where((p) => p.isNotEmpty)
            .toList();
        if (mrzParts.length >= 2) {
          arabicLast = mrzParts[0];
          arabicFirst = mrzParts.sublist(1).join(' ');
        } else if (mrzParts.length == 1) {
          arabicFirst = mrzParts.first;
        }
      } else {
        final parts = arabicNameCandidate
            .replaceAll('<', ' ')
            .trim()
            .split(RegExp(r'\s+'))
            .where((p) => p.isNotEmpty)
            .toList();
        if (parts.length == 1) {
          arabicFirst = parts.first;
        } else if (parts.length >= 2) {
          arabicFirst = parts.first;
          arabicLast = parts.sublist(1).join(' ');
        }
      }
    }

    String? birthPlaceFr;
    String? birthPlaceAr;
    final allPlaces = <String>[
      ...dg11Places,
      if (dg11RawTags['5F11'] != null) dg11RawTags['5F11']!,
    ];
    for (final p in allPlaces) {
      final clean = p.replaceAll('<', ' ').trim();
      if (clean.isEmpty) continue;
      if (CnieService._arabicScriptRegex.hasMatch(clean)) {
        birthPlaceAr ??= clean;
      } else {
        birthPlaceFr ??= clean;
      }
    }

    final rawAddrList = dg11Addresses.isNotEmpty
        ? dg11Addresses
        : (dg11RawTags['5F42'] != null
              ? [dg11RawTags['5F42']!]
              : const <String>[]);
    final addressVal = rawAddrList.isEmpty
        ? null
        : rawAddrList.map((a) => a.replaceAll('<', ', ').trim()).join(', ');
    final dg12RawTags =
        (payload['dg12RawTags'] as Map<Object?, Object?>? ?? const {}).map(
          (k, v) => MapEntry(k.toString().toUpperCase(), v.toString().trim()),
        );
    final issuingAuthority = _cleanMrzStr(
      payload['dg12IssuingAuthority']?.toString() ?? dg12RawTags['5F19'],
    );
    final dg11DobIso = _formatFullYyyyMmDdToIso(dg11RawTags['5F2B']);
    final effectiveDobIso = dg11DobIso ?? dobIso;

    // Parse EF.DG13 (tag 0C UTF-8) non-speculatively — preserving exact Arabic spelling.
    final dg13RawText = payload['dg13Text']?.toString();
    final dg13Parsed = dg13RawText != null && dg13RawText.trim().isNotEmpty
        ? CnieDg13Parser.parse(dg13RawText)
        : null;
    final dg13SodVerified = payload['dg13SodHashVerified'] as bool?;

    final effectiveCin = moroccanCin ?? dg13Parsed?.cinNumber;
    final effectiveCinSource = moroccanCin != null
        ? (personalNumber != null &&
                  personalNumber.toUpperCase().contains(moroccanCin)
              ? 'EF.DG11 / MRZ Optional'
              : 'EF.DG1 (MRZ Optional)')
        : (dg13Parsed?.cinNumber != null
              ? 'EF.DG13'
              : 'EF.DG1 (Optional) / EF.DG11');

    final effectiveFirstFr = firstName.isNotEmpty
        ? firstName
        : (dg13Parsed?.firstNameFr ?? '');
    final effectiveLastFr = lastName.isNotEmpty
        ? lastName
        : (dg13Parsed?.lastNameFr ?? '');
    final effectiveFirstAr = arabicFirst ?? dg13Parsed?.firstNameAr;
    final effectiveLastAr = arabicLast ?? dg13Parsed?.lastNameAr;
    final effectiveBirthPlaceFr = birthPlaceFr ?? dg13Parsed?.birthPlaceFr;
    final effectiveBirthPlaceAr = birthPlaceAr ?? dg13Parsed?.birthPlaceAr;
    final effectiveAddress = addressVal ?? dg13Parsed?.address;
    final effectiveAddressFr = dg13Parsed?.addressFr;
    final effectiveAddressAr = dg13Parsed?.addressAr;
    final effectiveFather = dg13Parsed?.fatherName;
    final effectiveFatherFr = dg13Parsed?.fatherNameFr;
    final effectiveFatherAr = dg13Parsed?.fatherNameAr;
    final effectiveMother = dg13Parsed?.motherName;
    final effectiveMotherFr = dg13Parsed?.motherNameFr;
    final effectiveMotherAr = dg13Parsed?.motherNameAr;
    final effectiveCivilReg = dg13Parsed?.civilRegistrationNumber;

    String sourceFor(String? dg11Val, String? dg13Val, String dg11Src) =>
        dg11Val != null ? dg11Src : (dg13Val != null ? 'EF.DG13' : dg11Src);

    final faceBytesRaw = payload['faceImageBytes'];
    final faceBytes = faceBytesRaw is Uint8List
        ? faceBytesRaw
        : (faceBytesRaw is List<int> ? Uint8List.fromList(faceBytesRaw) : null);
    final faceMime = payload['faceMimeType']?.toString();

    final IdentityFieldStatus photoStatus;
    final String? photoDetail;
    if (faceBytes != null && faceBytes.isNotEmpty) {
      photoStatus = IdentityFieldStatus.retrieved;
      photoDetail =
          'Decoded from EF.DG2 (${faceMime ?? 'image'}, ${(faceBytes.length / 1024).toStringAsFixed(1)} KB)';
    } else {
      photoStatus = missingStatusForDg('DG2');
      photoDetail = missingDetailForDg(
        'DG2',
        'No facial image (EF.DG2) returned by the chip.',
      );
    }

    final paceProfileLabel = paceOid == null
        ? protocolUsed
        : '$protocolUsed ($paceOid${paceParamId != null ? ', param=$paceParamId' : ''})';

    final dg11MissingStatus = missingStatusForDg('DG11');
    final dg11MissingDetail = missingDetailForDg(
      'DG11',
      'Not exposed in ICAO EF.DG11 on this chip (may require EAC or official DGSN SDK).',
    );
    final dg12MissingDetail = reportFor('DG12')?.detail;

    final rawTimings = payload['timings'];
    NfcPerformanceMetrics? perfMetrics;
    if (rawTimings is Map) {
      final rawDgMap = rawTimings['dataGroupReadMs'];
      final dgReadMs = <String, int>{};
      if (rawDgMap is Map) {
        for (final entry in rawDgMap.entries) {
          final v = entry.value;
          if (v is int) dgReadMs[entry.key.toString()] = v;
        }
      }
      perfMetrics = NfcPerformanceMetrics(
        paceAuthMs: rawTimings['paceAuthMs'] as int?,
        dataGroupReadMs: Map.unmodifiable(dgReadMs),
        dg2DecodeMs: rawTimings['dg2DecodeMs'] as int?,
        totalScanMs: rawTimings['totalNativeReadMs'] as int?,
      );
    }

    return CnieIdentityResult(
      phase: CnieReadPhase.completed,
      canAuthStatus: CnieCanAuthStatus.dataSuccessfullyRetrieved,
      secureMessagingEstablished: true,
      dataGroupsRead: List.unmodifiable(dgsRead),
      dataGroupReports: List.unmodifiable(dgReports),
      comAdvertisedGroups: List.unmodifiable(comAdvertised),
      dg13SodHashVerified: dg13SodVerified,
      dg13RawText: dg13RawText,
      dg13Parsed: dg13Parsed,
      statusMessage:
          'Authorized read completed via JMRTD $paceProfileLabel. Data is held only in volatile memory.',
      firstName: IdentityField(
        label: 'First Name (FR)',
        status: effectiveFirstFr.isNotEmpty
            ? IdentityFieldStatus.retrieved
            : IdentityFieldStatus.unsupported,
        value: effectiveFirstFr.isNotEmpty ? effectiveFirstFr : null,
        source: firstName.isNotEmpty ? 'EF.DG1 (MRZ)' : 'EF.DG13',
      ),
      lastName: IdentityField(
        label: 'Last Name (FR)',
        status: effectiveLastFr.isNotEmpty
            ? IdentityFieldStatus.retrieved
            : IdentityFieldStatus.unsupported,
        value: effectiveLastFr.isNotEmpty ? effectiveLastFr : null,
        source: lastName.isNotEmpty ? 'EF.DG1 (MRZ)' : 'EF.DG13',
      ),
      firstNameAr: IdentityField(
        label: 'First Name (AR)',
        status: effectiveFirstAr != null
            ? IdentityFieldStatus.retrieved
            : dg11MissingStatus,
        value: effectiveFirstAr,
        source: sourceFor(arabicFirst, dg13Parsed?.firstNameAr, 'EF.DG11'),
        detail: effectiveFirstAr == null ? dg11MissingDetail : null,
      ),
      lastNameAr: IdentityField(
        label: 'Last Name (AR)',
        status: effectiveLastAr != null
            ? IdentityFieldStatus.retrieved
            : dg11MissingStatus,
        value: effectiveLastAr,
        source: sourceFor(arabicLast, dg13Parsed?.lastNameAr, 'EF.DG11'),
        detail: effectiveLastAr == null ? dg11MissingDetail : null,
      ),
      dateOfBirth: IdentityField(
        label: 'Date of Birth',
        status: effectiveDobIso != null
            ? IdentityFieldStatus.retrieved
            : IdentityFieldStatus.unsupported,
        value: effectiveDobIso,
        source: dg11DobIso != null ? 'EF.DG11 (5F2B)' : 'EF.DG1 (MRZ)',
      ),
      birthPlace: IdentityField(
        label: 'Place of Birth (FR)',
        status: effectiveBirthPlaceFr != null
            ? IdentityFieldStatus.retrieved
            : dg11MissingStatus,
        value: effectiveBirthPlaceFr,
        source: sourceFor(birthPlaceFr, dg13Parsed?.birthPlaceFr, 'EF.DG11'),
        detail: effectiveBirthPlaceFr == null ? dg11MissingDetail : null,
      ),
      birthPlaceAr: IdentityField(
        label: 'Place of Birth (AR)',
        status: effectiveBirthPlaceAr != null
            ? IdentityFieldStatus.retrieved
            : dg11MissingStatus,
        value: effectiveBirthPlaceAr,
        source: sourceFor(birthPlaceAr, dg13Parsed?.birthPlaceAr, 'EF.DG11'),
        detail: effectiveBirthPlaceAr == null ? dg11MissingDetail : null,
      ),
      identityCardNumber: IdentityField(
        label: 'CIN Number',
        status: effectiveCin != null
            ? IdentityFieldStatus.retrieved
            : IdentityFieldStatus.unsupported,
        value: effectiveCin,
        source: effectiveCinSource,
        detail: effectiveCin == null
            ? 'Moroccan CIN not present in DG1 optional data / DG11 / DG13; cross-check with Camera OCR.'
            : null,
      ),
      documentNumber: IdentityField(
        label: 'Document Number (MRZ)',
        status: docNumber.isNotEmpty
            ? IdentityFieldStatus.retrieved
            : IdentityFieldStatus.unsupported,
        value: docNumber.isNotEmpty ? docNumber : null,
        source: 'EF.DG1 (MRZ)',
      ),
      expirationDate: IdentityField(
        label: 'Expiration Date',
        status: expIso != null
            ? IdentityFieldStatus.retrieved
            : IdentityFieldStatus.unsupported,
        value: expIso,
        source: 'EF.DG1 (MRZ)',
      ),
      address: IdentityField(
        label: 'Address',
        status: effectiveAddress != null
            ? IdentityFieldStatus.retrieved
            : dg11MissingStatus,
        value: effectiveAddress,
        source: sourceFor(addressVal, dg13Parsed?.address, 'EF.DG11'),
        detail: effectiveAddress == null ? dg11MissingDetail : null,
      ),
      addressFr: IdentityField(
        label: 'Address (FR)',
        status: effectiveAddressFr != null
            ? IdentityFieldStatus.retrieved
            : missingStatusForDg('DG13'),
        value: effectiveAddressFr,
        source: 'EF.DG13',
      ),
      addressAr: IdentityField(
        label: 'Address (AR)',
        status: effectiveAddressAr != null
            ? IdentityFieldStatus.retrieved
            : missingStatusForDg('DG13'),
        value: effectiveAddressAr,
        source: 'EF.DG13',
      ),
      fatherName: IdentityField(
        label: 'Father Name',
        status: effectiveFather != null
            ? IdentityFieldStatus.retrieved
            : missingStatusForDg('DG13'),
        value: effectiveFather,
        source: 'EF.DG13',
      ),
      fatherNameFr: IdentityField(
        label: 'Father Name (FR)',
        status: effectiveFatherFr != null
            ? IdentityFieldStatus.retrieved
            : missingStatusForDg('DG13'),
        value: effectiveFatherFr,
        source: 'EF.DG13',
      ),
      fatherNameAr: IdentityField(
        label: 'Father Name (AR)',
        status: effectiveFatherAr != null
            ? IdentityFieldStatus.retrieved
            : missingStatusForDg('DG13'),
        value: effectiveFatherAr,
        source: 'EF.DG13',
      ),
      motherName: IdentityField(
        label: 'Mother Name',
        status: effectiveMother != null
            ? IdentityFieldStatus.retrieved
            : missingStatusForDg('DG13'),
        value: effectiveMother,
        source: 'EF.DG13',
      ),
      motherNameFr: IdentityField(
        label: 'Mother Name (FR)',
        status: effectiveMotherFr != null
            ? IdentityFieldStatus.retrieved
            : missingStatusForDg('DG13'),
        value: effectiveMotherFr,
        source: 'EF.DG13',
      ),
      motherNameAr: IdentityField(
        label: 'Mother Name (AR)',
        status: effectiveMotherAr != null
            ? IdentityFieldStatus.retrieved
            : missingStatusForDg('DG13'),
        value: effectiveMotherAr,
        source: 'EF.DG13',
      ),
      civilRegistrationNumber: IdentityField(
        label: 'Civil Registration No.',
        status: effectiveCivilReg != null
            ? IdentityFieldStatus.retrieved
            : missingStatusForDg('DG13'),
        value: effectiveCivilReg,
        source: 'EF.DG13',
      ),
      genderField: IdentityField(
        label: 'Gender',
        status: genderRaw.isNotEmpty
            ? IdentityFieldStatus.retrieved
            : IdentityFieldStatus.unsupported,
        value: genderRaw.isNotEmpty ? genderDisplay : null,
        source: 'EF.DG1 (MRZ)',
      ),
      nationality: nationality.isNotEmpty ? nationality : null,
      issuingState: issuingAuthority.isNotEmpty
          ? issuingAuthority
          : (issuingState.isNotEmpty ? issuingState : null),
      sex: genderRaw.isNotEmpty ? genderDisplay : null,
      accessProtocolUsed: paceProfileLabel,
      performanceMetrics: perfMetrics,
      readAt: DateTime.now(),
      photoStatus: photoStatus,
      photoBytes: faceBytes,
      photoFormat: faceMime?.toUpperCase(),
      photoDetail: photoDetail,
      mrzText: mrzText?.isNotEmpty == true ? mrzText : null,
      passiveAuthSummary: payload['sodPresent'] == true
          ? 'EF.SOD present on chip (signature chain unverified offline)'
          : (reportFor('SOD')?.detail ?? 'Not evaluated'),
      chipAuthSummary: dg12MissingDetail != null && issuingAuthority.isEmpty
          ? '$paceProfileLabel • DG12: $dg12MissingDetail'
          : paceProfileLabel,
    );
  }

  static String _cleanMrzStr(String? raw) =>
      (raw ?? '').replaceAll('<', ' ').replaceAll(RegExp(r'\s+'), ' ').trim();

  static String? _formatYyMmDdToIso(String? raw, {required bool isExpiry}) {
    final clean = (raw ?? '').trim();
    if (!RegExp(r'^\d{6}$').hasMatch(clean)) {
      if (RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(clean)) return clean;
      return null;
    }
    final yy = int.parse(clean.substring(0, 2));
    final mm = clean.substring(2, 4);
    final dd = clean.substring(4, 6);
    final year = isExpiry
        ? 2000 + yy
        : (yy <= (DateTime.now().year % 100) + 1 ? 2000 + yy : 1900 + yy);
    return '$year-$mm-$dd';
  }

  static String? _formatFullYyyyMmDdToIso(String? raw) {
    final clean = (raw ?? '').trim();
    if (!RegExp(r'^\d{8}$').hasMatch(clean)) return null;
    return '${clean.substring(0, 4)}-${clean.substring(4, 6)}-${clean.substring(6, 8)}';
  }
}

String? _decodeOid(Uint8List bytes) {
  if (bytes.isEmpty) return null;
  final arcs = <int>[bytes[0] ~/ 40, bytes[0] % 40];
  var value = 0;
  for (var i = 1; i < bytes.length; i++) {
    final b = bytes[i];
    value = (value << 7) | (b & 0x7F);
    if ((b & 0x80) == 0) {
      arcs.add(value);
      value = 0;
    }
  }
  return arcs.join('.');
}

int? _decodeSmallInt(Uint8List bytes) {
  if (bytes.isEmpty || bytes.length > 4) return null;
  var result = 0;
  for (final b in bytes) {
    result = (result << 8) | b;
  }
  return result;
}

/// Transport wrapper used exclusively when the user explicitly selects `BAC-MRZ`.
///
/// Causes `IcaoReader` to skip `EF.CardAccess` (PACE) negotiation and execute
/// standard ICAO BAC (`SELECT A0000002471001` -> `GET CHALLENGE` -> `EXTERNAL AUTHENTICATE`)
/// directly against the real smart card without ever fabricating card responses.
final class _BacOnlyTransport implements SharedCardTransport {
  _BacOnlyTransport(this._inner);

  final SharedCardTransport _inner;

  @override
  Future<T> exclusive<T>(Future<T> Function() action) =>
      _inner.exclusive(action);

  @override
  Future<Uint8List> transmit(Uint8List command) async {
    // Intercept only unauthenticated SELECT EF.CardAccess (00 A4 02 0C 02 01 1C)
    // so IcaoReader does not attempt PACE when strict BAC-MRZ mode was requested.
    if (command.length == 7 &&
        command[0] == 0x00 &&
        command[1] == 0xA4 &&
        command[2] == 0x02 &&
        command[3] == 0x0C &&
        command[4] == 0x02 &&
        command[5] == 0x01 &&
        command[6] == 0x1C) {
      return Uint8List.fromList(const [0x6A, 0x82]);
    }
    return _inner.transmit(command);
  }
}
