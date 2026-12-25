import 'dart:typed_data';

import 'package:annex/models/card_technical_info.dart';
import 'package:annex/models/cnie_ocr_models.dart';
import 'package:annex/services/cnie_dg13_parser.dart';

/// Explicit real-time status & error taxonomy for CNIE NFC — CAN Authentication.
enum CnieCanAuthStatus {
  idle,
  nfcHardwareUnavailable,
  nfcDisabled,
  waitingForCard,
  cardNotDetected,
  invalidCan,
  invalidMrz,
  probingProtocol,
  unsupportedProtocol,
  authorizationRequired,
  authenticating,
  authenticationFailure,
  secureCommunicationEstablished,
  dataSuccessfullyRetrieved,
}

extension CnieCanAuthStatusInfo on CnieCanAuthStatus {
  String get label => switch (this) {
    CnieCanAuthStatus.idle => 'Ready',
    CnieCanAuthStatus.nfcHardwareUnavailable => 'NFC Hardware Unavailable',
    CnieCanAuthStatus.nfcDisabled => 'NFC Disabled',
    CnieCanAuthStatus.waitingForCard => 'Waiting for CNIE Card',
    CnieCanAuthStatus.cardNotDetected => 'Card Not Detected',
    CnieCanAuthStatus.invalidCan => 'Invalid CAN',
    CnieCanAuthStatus.invalidMrz => 'Invalid MRZ Fields',
    CnieCanAuthStatus.probingProtocol => 'Verifying Card Protocol',
    CnieCanAuthStatus.unsupportedProtocol => 'Unsupported Protocol',
    CnieCanAuthStatus.authorizationRequired => 'Authorization Required',
    CnieCanAuthStatus.authenticating => 'Authenticating (PACE)',
    CnieCanAuthStatus.authenticationFailure => 'Authentication Failed',
    CnieCanAuthStatus.secureCommunicationEstablished =>
      'Secure Communication Established',
    CnieCanAuthStatus.dataSuccessfullyRetrieved =>
      'Data Successfully Retrieved',
  };

  bool get isInProgress =>
      this == CnieCanAuthStatus.waitingForCard ||
      this == CnieCanAuthStatus.probingProtocol ||
      this == CnieCanAuthStatus.authenticating ||
      this == CnieCanAuthStatus.secureCommunicationEstablished;

  bool get isError =>
      this == CnieCanAuthStatus.nfcHardwareUnavailable ||
      this == CnieCanAuthStatus.cardNotDetected ||
      this == CnieCanAuthStatus.invalidCan ||
      this == CnieCanAuthStatus.invalidMrz ||
      this == CnieCanAuthStatus.unsupportedProtocol ||
      this == CnieCanAuthStatus.authenticationFailure;

  bool get isWarning =>
      this == CnieCanAuthStatus.nfcDisabled ||
      this == CnieCanAuthStatus.authorizationRequired;

  bool get isSuccess =>
      this == CnieCanAuthStatus.secureCommunicationEstablished ||
      this == CnieCanAuthStatus.dataSuccessfullyRetrieved;
}

/// Distinct data access state required to avoid fabricating or misrepresenting fields.
enum IdentityFieldStatus {
  /// Successfully read and decoded via authorized chip protocol.
  retrieved,

  /// Data is protected by card access control (PACE/BAC/EAC) and cannot be read yet.
  protected,

  /// Card protocol or data group is not supported or not present on this chip.
  unsupported,

  /// A communication, authentication, or decoding error occurred.
  error,
}

extension IdentityFieldStatusLabel on IdentityFieldStatus {
  String get label => switch (this) {
    IdentityFieldStatus.retrieved => 'Retrieved',
    IdentityFieldStatus.protected => 'Protected',
    IdentityFieldStatus.unsupported => 'Unsupported',
    IdentityFieldStatus.error => 'Error',
  };
}

/// A single identity attribute with explicit provenance and protection status.
final class IdentityField {
  const IdentityField({
    required this.label,
    required this.status,
    this.value,
    this.source,
    this.detail,
  });

  final String label;
  final IdentityFieldStatus status;
  final String? value;
  final String? source;
  final String? detail;
}

/// Strictly separated NFC authentication modes — no silent fallback between modes.
enum CnieAuthMethod {
  /// PACE using ONLY the 6-digit Card Access Number printed on CNIE v2 front.
  /// Never requires or validates MRZ fields.
  paceCan,

  /// PACE using the 3 MRZ fields (Document Number, Date of Birth, Expiration Date).
  /// Never silently falls back to BAC.
  paceMrz,

  /// Legacy BAC using the 3 MRZ fields (Document Number, Date of Birth, Expiration Date).
  bacMrz,
}

/// User-supplied credentials for officially documented PACE/BAC authentication.
///
/// Kept strictly in volatile memory and never persisted or logged.
final class CnieCredentials {
  const CnieCredentials.can(this.can)
    : method = CnieAuthMethod.paceCan,
      mrzFullText = null,
      documentNumber = null,
      dateOfBirth = null,
      expirationDate = null;

  const CnieCredentials.mrzText(
    this.mrzFullText, {
    this.method = CnieAuthMethod.paceMrz,
  }) : can = null,
       documentNumber = null,
       dateOfBirth = null,
       expirationDate = null;

  const CnieCredentials.mrzFields({
    required String this.documentNumber,
    required DateTime this.dateOfBirth,
    required DateTime this.expirationDate,
    this.method = CnieAuthMethod.paceMrz,
  }) : can = null,
       mrzFullText = null;

  const CnieCredentials.paceMrzFields({
    required String this.documentNumber,
    required DateTime this.dateOfBirth,
    required DateTime this.expirationDate,
  }) : method = CnieAuthMethod.paceMrz,
       can = null,
       mrzFullText = null;

  const CnieCredentials.bacMrzFields({
    required String this.documentNumber,
    required DateTime this.dateOfBirth,
    required DateTime this.expirationDate,
  }) : method = CnieAuthMethod.bacMrz,
       can = null,
       mrzFullText = null;

  final CnieAuthMethod method;
  final String? can;
  final String? mrzFullText;
  final String? documentNumber;
  final DateTime? dateOfBirth;
  final DateTime? expirationDate;

  @override
  String toString() => 'CnieCredentials(${method.name}, [REDACTED])';
}

/// Read outcome for an individual ICAO Data Group (`DG1`..`DG15`, `COM`, `SOD`).
enum DataGroupStatus {
  read,
  protected,
  unavailable,
  decodingError,
  transportError,
}

/// Redacted TLV tag diagnostic metadata (never holds personal values).
final class TlvTagDiagnostic {
  const TlvTagDiagnostic({
    required this.tag,
    required this.length,
    required this.encoding,
    required this.hasArabicUnicode,
  });

  final String tag;
  final int length;
  final String encoding;
  final bool hasArabicUnicode;
}

/// Diagnostic read report for a single Data Group on the smart card.
final class DataGroupReadReport {
  const DataGroupReadReport({
    required this.dg,
    required this.status,
    this.advertisedInCom,
    this.readStatus,
    this.decodingStatus,
    this.statusWord,
    this.byteLength,
    this.detail,
    this.decodingException,
    this.tlvTags = const [],
  });

  final String dg;
  final DataGroupStatus status;
  final bool? advertisedInCom;
  final String? readStatus;
  final String? decodingStatus;
  final String? statusWord;
  final int? byteLength;
  final String? detail;
  final String? decodingException;
  final List<TlvTagDiagnostic> tlvTags;
}

/// Overall state of the cardholder authentication / identity read workflow.
enum CnieReadPhase {
  idle,
  probing,
  authenticating,
  readingDataGroups,
  completed,
  protected,
  unsupported,
  error,
}

/// Summary of one PACE variant advertised inside `EF.CardAccess`.
final class PaceCapabilityInfo {
  const PaceCapabilityInfo({
    required this.oid,
    required this.displayName,
    required this.version,
    required this.isSupportedByClient,
    this.parameterId,
  });

  final String oid;
  final String displayName;
  final int version;
  final int? parameterId;
  final bool isSupportedByClient;
}

/// Classification produced by credential-free Auto NFC / CNIE v1 inspection.
enum AutoNfcDiagnosis {
  notIsoDep,
  paceCanOrMrzRequired,
  bacMrzRequired,
  proprietaryCnieV1OrOther,
  publicDg1Readable,
}

/// Non-invasive protocol probe findings obtained without authentication credentials.
final class CnieProtocolProbeResult {
  const CnieProtocolProbeResult({
    required this.probedAt,
    required this.masterFileStatusWord,
    required this.cardAccessFound,
    required this.paceCapabilities,
    required this.icaoAppletSelected,
    required this.icaoAppletStatusWord,
    required this.summary,
    this.cardAccessStatusWord,
    this.cardAccessRawLength,
    this.efDirStatusWord,
    this.efDirApplicationIds = const [],
    this.dg1UnauthenticatedStatusWord,
    this.dg1PublicBytesLength,
  });

  final DateTime probedAt;
  final String? masterFileStatusWord;
  final bool cardAccessFound;
  final String? cardAccessStatusWord;
  final int? cardAccessRawLength;
  final String? efDirStatusWord;
  final List<String> efDirApplicationIds;
  final List<PaceCapabilityInfo> paceCapabilities;
  final bool icaoAppletSelected;
  final String? icaoAppletStatusWord;
  final String? dg1UnauthenticatedStatusWord;
  final int? dg1PublicBytesLength;
  final String summary;

  bool get supportsPace => paceCapabilities.isNotEmpty;

  bool get supportsClientPace =>
      paceCapabilities.any((cap) => cap.isSupportedByClient);

  bool get supportsCanAccess => supportsClientPace;

  String toRedactedDiagnosticSummary() {
    final buffer = StringBuffer()
      ..writeln('--- CNIE Protocol Discovery (Non-Invasive) ---')
      ..writeln('Probed At: ${probedAt.toUtc().toIso8601String()}')
      ..writeln('SELECT MF (3F00): ${masterFileStatusWord ?? 'N/A'}')
      ..writeln(
        'EF.CardAccess (011C): ${cardAccessFound ? 'Found ($cardAccessRawLength bytes)' : 'Not found / ${cardAccessStatusWord ?? 'N/A'}'}',
      )
      ..writeln(
        'EF.DIR (2F00): ${efDirStatusWord ?? 'Not probed'}${efDirApplicationIds.isEmpty ? '' : ' (AIDs: ${efDirApplicationIds.join(', ')})'}',
      )
      ..writeln(
        'PACE Algorithms Advertised: ${paceCapabilities.isEmpty ? 'None detected' : paceCapabilities.map((e) => '${e.displayName} (v${e.version}, param=${e.parameterId ?? 'proprietary'})').join('; ')}',
      )
      ..writeln(
        'ICAO eMRTD Applet (A0000002471001): ${icaoAppletSelected ? 'Selected ($icaoAppletStatusWord)' : 'Not selected ($icaoAppletStatusWord)'}',
      )
      ..writeln(
        'Unauthenticated DG1 Check: ${dg1UnauthenticatedStatusWord ?? 'Not probed'}',
      )
      ..writeln('Summary: $summary');
    return buffer.toString();
  }
}

/// Complete redacted diagnostic report for Auto NFC / CNIE v1 inspection.
final class AutoNfcInspectionReport {
  const AutoNfcInspectionReport({
    required this.inspectedAt,
    required this.cardInfo,
    required this.diagnosis,
    required this.supportsCredentialFreeAuth,
    required this.supportsPaceCan,
    required this.supportsPaceMrz,
    required this.supportsBacMrz,
    required this.requiredCredentialOrSdkEn,
    required this.requiredCredentialOrSdkFr,
    required this.requiredCredentialOrSdkAr,
    this.probeResult,
  });

  final DateTime inspectedAt;
  final CardTechnicalInfo cardInfo;
  final CnieProtocolProbeResult? probeResult;
  final AutoNfcDiagnosis diagnosis;
  final bool supportsCredentialFreeAuth;
  final bool supportsPaceCan;
  final bool supportsPaceMrz;
  final bool supportsBacMrz;
  final String requiredCredentialOrSdkEn;
  final String requiredCredentialOrSdkFr;
  final String requiredCredentialOrSdkAr;

  String toRedactedDiagnosticReport() {
    final buffer = StringBuffer()
      ..writeln('=== Auto NFC / CNIE v1 Diagnostic Report ===')
      ..writeln('Inspected At: ${inspectedAt.toUtc().toIso8601String()}')
      ..writeln('Diagnosis: ${diagnosis.name}')
      ..writeln(
        'Credential-Free Auth Supported: ${supportsCredentialFreeAuth ? 'YES' : 'NO'}',
      )
      ..writeln('Required Credential / SDK: $requiredCredentialOrSdkEn')
      ..writeln(
        'NFC Technologies: ${cardInfo.technologies.isEmpty ? 'None' : cardInfo.technologies.join(', ')}',
      )
      ..writeln(
        'ISO-DEP Supported: ${cardInfo.isIsoDepSupported ? 'YES' : 'NO'}',
      );
    if (cardInfo.tagIdHex != null) {
      buffer.writeln('Tag ID: ${cardInfo.tagIdHex}');
    }
    if (cardInfo.historicalBytesHex != null) {
      buffer.writeln('Historical Bytes: ${cardInfo.historicalBytesHex}');
    }
    if (cardInfo.hiLayerResponseHex != null) {
      buffer.writeln('Hi-Layer Response: ${cardInfo.hiLayerResponseHex}');
    }
    if (cardInfo.atqaHex != null || cardInfo.sakHex != null) {
      buffer.writeln(
        'ATQA / SAK: ${cardInfo.atqaHex ?? 'N/A'} / ${cardInfo.sakHex ?? 'N/A'}',
      );
    }
    if (cardInfo.maxTransceiveLength != null) {
      buffer.writeln(
        'Max Transceive Length: ${cardInfo.maxTransceiveLength} bytes',
      );
    }
    if (probeResult != null) {
      buffer.writeln();
      buffer.write(probeResult!.toRedactedDiagnosticSummary());
    }
    return buffer.toString();
  }
}

/// Non-PII runtime performance timings for startup, NFC detection, PACE auth, and DG reads.
final class NfcPerformanceMetrics {
  const NfcPerformanceMetrics({
    this.appStartupMs,
    this.nfcDetectionMs,
    this.paceAuthMs,
    this.dataGroupReadMs = const {},
    this.dg2DecodeMs,
    this.totalScanMs,
  });

  final int? appStartupMs;
  final int? nfcDetectionMs;
  final int? paceAuthMs;
  final Map<String, int> dataGroupReadMs;
  final int? dg2DecodeMs;
  final int? totalScanMs;

  NfcPerformanceMetrics copyWith({
    int? appStartupMs,
    int? nfcDetectionMs,
    int? paceAuthMs,
    Map<String, int>? dataGroupReadMs,
    int? dg2DecodeMs,
    int? totalScanMs,
  }) => NfcPerformanceMetrics(
    appStartupMs: appStartupMs ?? this.appStartupMs,
    nfcDetectionMs: nfcDetectionMs ?? this.nfcDetectionMs,
    paceAuthMs: paceAuthMs ?? this.paceAuthMs,
    dataGroupReadMs: dataGroupReadMs ?? this.dataGroupReadMs,
    dg2DecodeMs: dg2DecodeMs ?? this.dg2DecodeMs,
    totalScanMs: totalScanMs ?? this.totalScanMs,
  );

  String toRedactedSummary() {
    final buf = StringBuffer()..writeln('--- Performance Metrics (ms) ---');
    if (appStartupMs != null) buf.writeln('App Startup: ${appStartupMs}ms');
    if (nfcDetectionMs != null) {
      buf.writeln('NFC Detection: ${nfcDetectionMs}ms');
    }
    if (paceAuthMs != null) buf.writeln('PACE Auth: ${paceAuthMs}ms');
    if (dataGroupReadMs.isNotEmpty) {
      final dgs = dataGroupReadMs.entries
          .map((e) => '${e.key}=${e.value}ms')
          .join(', ');
      buf.writeln('Data Groups: $dgs');
    }
    if (dg2DecodeMs != null) buf.writeln('DG2 Photo Decode: ${dg2DecodeMs}ms');
    if (totalScanMs != null) buf.writeln('Total Scan: ${totalScanMs}ms');
    return buf.toString();
  }
}

/// Complete identity read result, kept strictly in memory.
final class CnieIdentityResult {
  const CnieIdentityResult({
    required this.phase,
    required this.statusMessage,
    required this.firstName,
    required this.lastName,
    required this.dateOfBirth,
    required this.identityCardNumber,
    this.documentNumber = const IdentityField(
      label: 'Document Number (MRZ)',
      status: IdentityFieldStatus.unsupported,
      source: 'EF.DG1 (MRZ)',
    ),
    required this.expirationDate,
    required this.photoStatus,
    this.firstNameAr = const IdentityField(
      label: 'First Name (AR)',
      status: IdentityFieldStatus.unsupported,
      source: 'EF.DG11',
      detail: 'Not exposed by chip',
    ),
    this.lastNameAr = const IdentityField(
      label: 'Last Name (AR)',
      status: IdentityFieldStatus.unsupported,
      source: 'EF.DG11',
      detail: 'Not exposed by chip',
    ),
    this.birthPlace = const IdentityField(
      label: 'Birth Place (FR)',
      status: IdentityFieldStatus.unsupported,
      source: 'EF.DG11',
      detail: 'Not exposed by chip',
    ),
    this.birthPlaceAr = const IdentityField(
      label: 'Birth Place (AR)',
      status: IdentityFieldStatus.unsupported,
      source: 'EF.DG11',
      detail: 'Not exposed by chip',
    ),
    this.address = const IdentityField(
      label: 'Address',
      status: IdentityFieldStatus.unsupported,
      source: 'EF.DG11',
      detail: 'Not exposed by chip',
    ),
    this.addressFr = const IdentityField(
      label: 'Address (FR)',
      status: IdentityFieldStatus.unsupported,
      source: 'EF.DG13',
    ),
    this.addressAr = const IdentityField(
      label: 'Address (AR)',
      status: IdentityFieldStatus.unsupported,
      source: 'EF.DG13',
    ),
    this.genderField = const IdentityField(
      label: 'Gender',
      status: IdentityFieldStatus.unsupported,
      source: 'EF.DG1',
    ),
    this.fatherName = const IdentityField(
      label: 'Father Name',
      status: IdentityFieldStatus.unsupported,
      source: 'EF.DG13',
    ),
    this.fatherNameFr = const IdentityField(
      label: 'Father Name (FR)',
      status: IdentityFieldStatus.unsupported,
      source: 'EF.DG13',
    ),
    this.fatherNameAr = const IdentityField(
      label: 'Father Name (AR)',
      status: IdentityFieldStatus.unsupported,
      source: 'EF.DG13',
    ),
    this.motherName = const IdentityField(
      label: 'Mother Name',
      status: IdentityFieldStatus.unsupported,
      source: 'EF.DG13',
    ),
    this.motherNameFr = const IdentityField(
      label: 'Mother Name (FR)',
      status: IdentityFieldStatus.unsupported,
      source: 'EF.DG13',
    ),
    this.motherNameAr = const IdentityField(
      label: 'Mother Name (AR)',
      status: IdentityFieldStatus.unsupported,
      source: 'EF.DG13',
    ),
    this.civilRegistrationNumber = const IdentityField(
      label: 'Civil Registration No.',
      status: IdentityFieldStatus.unsupported,
      source: 'EF.DG13',
    ),
    this.mrzText,
    this.canAuthStatus = CnieCanAuthStatus.idle,
    this.secureMessagingEstablished = false,
    this.dataGroupsRead = const [],
    this.dataGroupReports = const [],
    this.comAdvertisedGroups = const [],
    this.dg13SodHashVerified,
    this.dg13RawText,
    this.dg13Parsed,
    this.photoDetail,
    this.photoBytes,
    this.photoFormat,
    this.nationality,
    this.issuingState,
    this.sex,
    this.documentCode,
    this.isDocumentExpired,
    this.accessProtocolUsed,
    this.passiveAuthSummary,
    this.chipAuthSummary,
    this.performanceMetrics,
    this.readAt,
  });

  /// Default state when a card is detected but no authorized authentication has been performed.
  factory CnieIdentityResult.protected({
    String message =
        'Identity data on the Moroccan CNIE is protected by chip access control (PACE / BAC). '
        'Enter the cardholder\'s 6-digit CAN or MRZ to perform an authorized read.',
    CnieCanAuthStatus canAuthStatus = CnieCanAuthStatus.authorizationRequired,
  }) {
    const protectedDetail = 'Requires authorized PACE (CAN/MRZ) or BAC session';
    return CnieIdentityResult(
      phase: CnieReadPhase.protected,
      statusMessage: message,
      canAuthStatus: canAuthStatus,
      firstName: const IdentityField(
        label: 'First Name (FR)',
        status: IdentityFieldStatus.protected,
        source: 'EF.DG1 / EF.DG11',
        detail: protectedDetail,
      ),
      lastName: const IdentityField(
        label: 'Last Name (FR)',
        status: IdentityFieldStatus.protected,
        source: 'EF.DG1',
        detail: protectedDetail,
      ),
      firstNameAr: const IdentityField(
        label: 'First Name (AR)',
        status: IdentityFieldStatus.protected,
        source: 'EF.DG11',
        detail: protectedDetail,
      ),
      lastNameAr: const IdentityField(
        label: 'Last Name (AR)',
        status: IdentityFieldStatus.protected,
        source: 'EF.DG11',
        detail: protectedDetail,
      ),
      dateOfBirth: const IdentityField(
        label: 'Date of Birth',
        status: IdentityFieldStatus.protected,
        source: 'EF.DG1',
        detail: protectedDetail,
      ),
      birthPlace: const IdentityField(
        label: 'Birth Place (FR)',
        status: IdentityFieldStatus.protected,
        source: 'EF.DG11',
        detail: protectedDetail,
      ),
      birthPlaceAr: const IdentityField(
        label: 'Birth Place (AR)',
        status: IdentityFieldStatus.protected,
        source: 'EF.DG11',
        detail: protectedDetail,
      ),
      identityCardNumber: const IdentityField(
        label: 'Identity Card Number',
        status: IdentityFieldStatus.protected,
        source: 'EF.DG1',
        detail: protectedDetail,
      ),
      expirationDate: const IdentityField(
        label: 'Expiration Date',
        status: IdentityFieldStatus.protected,
        source: 'EF.DG1',
        detail: protectedDetail,
      ),
      address: const IdentityField(
        label: 'Address',
        status: IdentityFieldStatus.protected,
        source: 'EF.DG11',
        detail: protectedDetail,
      ),
      genderField: const IdentityField(
        label: 'Gender',
        status: IdentityFieldStatus.protected,
        source: 'EF.DG1',
        detail: protectedDetail,
      ),
      photoStatus: IdentityFieldStatus.protected,
      photoDetail: 'Biometric portrait (EF.DG2) requires authorized session',
    );
  }

  /// State when the detected card does not expose a documented ICAO/PACE protocol.
  factory CnieIdentityResult.unsupported({
    required String message,
    CnieCanAuthStatus canAuthStatus = CnieCanAuthStatus.unsupportedProtocol,
  }) {
    return CnieIdentityResult(
      phase: CnieReadPhase.unsupported,
      statusMessage: message,
      canAuthStatus: canAuthStatus,
      firstName: IdentityField(
        label: 'First Name (FR)',
        status: IdentityFieldStatus.unsupported,
        detail: message,
      ),
      lastName: IdentityField(
        label: 'Last Name (FR)',
        status: IdentityFieldStatus.unsupported,
        detail: message,
      ),
      firstNameAr: IdentityField(
        label: 'First Name (AR)',
        status: IdentityFieldStatus.unsupported,
        detail: message,
      ),
      lastNameAr: IdentityField(
        label: 'Last Name (AR)',
        status: IdentityFieldStatus.unsupported,
        detail: message,
      ),
      dateOfBirth: IdentityField(
        label: 'Date of Birth',
        status: IdentityFieldStatus.unsupported,
        detail: message,
      ),
      birthPlace: IdentityField(
        label: 'Birth Place (FR)',
        status: IdentityFieldStatus.unsupported,
        detail: message,
      ),
      birthPlaceAr: IdentityField(
        label: 'Birth Place (AR)',
        status: IdentityFieldStatus.unsupported,
        detail: message,
      ),
      identityCardNumber: IdentityField(
        label: 'Identity Card Number',
        status: IdentityFieldStatus.unsupported,
        detail: message,
      ),
      expirationDate: IdentityField(
        label: 'Expiration Date',
        status: IdentityFieldStatus.unsupported,
        detail: message,
      ),
      address: IdentityField(
        label: 'Address',
        status: IdentityFieldStatus.unsupported,
        detail: message,
      ),
      genderField: IdentityField(
        label: 'Gender',
        status: IdentityFieldStatus.unsupported,
        detail: message,
      ),
      photoStatus: IdentityFieldStatus.unsupported,
      photoDetail: message,
    );
  }

  /// State when authentication or reading fails with an explicit error.
  factory CnieIdentityResult.error({
    required String message,
    IdentityFieldStatus fieldStatus = IdentityFieldStatus.error,
    CnieCanAuthStatus canAuthStatus = CnieCanAuthStatus.authenticationFailure,
  }) {
    return CnieIdentityResult(
      phase: CnieReadPhase.error,
      statusMessage: message,
      canAuthStatus: canAuthStatus,
      firstName: IdentityField(
        label: 'First Name (FR)',
        status: fieldStatus,
        detail: message,
      ),
      lastName: IdentityField(
        label: 'Last Name (FR)',
        status: fieldStatus,
        detail: message,
      ),
      firstNameAr: IdentityField(
        label: 'First Name (AR)',
        status: fieldStatus,
        detail: message,
      ),
      lastNameAr: IdentityField(
        label: 'Last Name (AR)',
        status: fieldStatus,
        detail: message,
      ),
      dateOfBirth: IdentityField(
        label: 'Date of Birth',
        status: fieldStatus,
        detail: message,
      ),
      birthPlace: IdentityField(
        label: 'Birth Place (FR)',
        status: fieldStatus,
        detail: message,
      ),
      birthPlaceAr: IdentityField(
        label: 'Birth Place (AR)',
        status: fieldStatus,
        detail: message,
      ),
      identityCardNumber: IdentityField(
        label: 'CIN Number',
        status: fieldStatus,
        detail: message,
      ),
      documentNumber: IdentityField(
        label: 'Document Number (MRZ)',
        status: fieldStatus,
        detail: message,
      ),
      expirationDate: IdentityField(
        label: 'Expiration Date',
        status: fieldStatus,
        detail: message,
      ),
      address: IdentityField(
        label: 'Address',
        status: fieldStatus,
        detail: message,
      ),
      genderField: IdentityField(
        label: 'Gender',
        status: fieldStatus,
        detail: message,
      ),
      photoStatus: fieldStatus,
      photoDetail: message,
    );
  }

  final CnieReadPhase phase;
  final String statusMessage;
  final CnieCanAuthStatus canAuthStatus;
  final bool secureMessagingEstablished;
  final List<String> dataGroupsRead;
  final List<DataGroupReadReport> dataGroupReports;
  final List<String> comAdvertisedGroups;
  final bool? dg13SodHashVerified;

  /// Volatile RAM-only UTF-8 payload from `EF.DG13` tag `0C` for local cardholder inspection.
  final String? dg13RawText;
  final CnieDg13ParseResult? dg13Parsed;

  final IdentityField firstName;
  final IdentityField lastName;
  final IdentityField firstNameAr;
  final IdentityField lastNameAr;
  final IdentityField dateOfBirth;
  final IdentityField birthPlace;
  final IdentityField birthPlaceAr;
  final IdentityField identityCardNumber;
  final IdentityField documentNumber;
  final IdentityField expirationDate;
  final IdentityField address;
  final IdentityField addressFr;
  final IdentityField addressAr;
  final IdentityField genderField;
  final IdentityField fatherName;
  final IdentityField fatherNameFr;
  final IdentityField fatherNameAr;
  final IdentityField motherName;
  final IdentityField motherNameFr;
  final IdentityField motherNameAr;
  final IdentityField civilRegistrationNumber;
  final String? mrzText;

  final IdentityFieldStatus photoStatus;
  final String? photoDetail;
  final Uint8List? photoBytes;
  final String? photoFormat;

  final String? nationality;
  final String? issuingState;
  final String? sex;
  final String? documentCode;
  final bool? isDocumentExpired;
  final String? accessProtocolUsed;
  final String? passiveAuthSummary;
  final String? chipAuthSummary;
  final NfcPerformanceMetrics? performanceMetrics;
  final DateTime? readAt;

  CnieIdentityResult copyWithPerformanceMetrics(
    NfcPerformanceMetrics metrics,
  ) => CnieIdentityResult(
    phase: phase,
    statusMessage: statusMessage,
    firstName: firstName,
    lastName: lastName,
    dateOfBirth: dateOfBirth,
    identityCardNumber: identityCardNumber,
    documentNumber: documentNumber,
    expirationDate: expirationDate,
    photoStatus: photoStatus,
    firstNameAr: firstNameAr,
    lastNameAr: lastNameAr,
    birthPlace: birthPlace,
    birthPlaceAr: birthPlaceAr,
    address: address,
    addressFr: addressFr,
    addressAr: addressAr,
    genderField: genderField,
    fatherName: fatherName,
    fatherNameFr: fatherNameFr,
    fatherNameAr: fatherNameAr,
    motherName: motherName,
    motherNameFr: motherNameFr,
    motherNameAr: motherNameAr,
    civilRegistrationNumber: civilRegistrationNumber,
    mrzText: mrzText,
    canAuthStatus: canAuthStatus,
    secureMessagingEstablished: secureMessagingEstablished,
    dataGroupsRead: dataGroupsRead,
    dataGroupReports: dataGroupReports,
    comAdvertisedGroups: comAdvertisedGroups,
    dg13SodHashVerified: dg13SodHashVerified,
    dg13RawText: dg13RawText,
    dg13Parsed: dg13Parsed,
    photoDetail: photoDetail,
    photoBytes: photoBytes,
    photoFormat: photoFormat,
    nationality: nationality,
    issuingState: issuingState,
    sex: sex,
    documentCode: documentCode,
    isDocumentExpired: isDocumentExpired,
    accessProtocolUsed: accessProtocolUsed,
    passiveAuthSummary: passiveAuthSummary,
    chipAuthSummary: chipAuthSummary,
    performanceMetrics: metrics,
    readAt: readAt,
  );

  List<IdentityField> get allFields => [
    identityCardNumber,
    documentNumber,
    firstName,
    lastName,
    firstNameAr,
    lastNameAr,
    dateOfBirth,
    birthPlace,
    birthPlaceAr,
    expirationDate,
    genderField,
    address,
    addressFr,
    addressAr,
    fatherNameFr,
    fatherNameAr,
    motherNameFr,
    motherNameAr,
    civilRegistrationNumber,
  ];

  /// Converts successfully retrieved NFC chip fields into the standardized
  /// 19-field application JSON schema with `"source": "NFC"`.
  /// Never fabricates missing fields — unsupported/absent fields remain `null`.
  CnieDocumentRecord toStandardNfcRecord() {
    String? genderCode;
    final rawGender = (genderField.value ?? sex)?.toUpperCase();
    if (rawGender != null) {
      if (rawGender == 'M' ||
          rawGender.startsWith('MALE') ||
          rawGender.contains('(M)')) {
        genderCode = 'M';
      } else if (rawGender == 'F' ||
          rawGender.startsWith('FEMALE') ||
          rawGender.contains('(F)')) {
        genderCode = 'F';
      }
    }

    return CnieDocumentRecord(
      documentType: 'CNIE',
      country: issuingState ?? 'MAR',
      cinNumber: identityCardNumber.value,
      documentNumber: documentNumber.value,
      firstNameFr: firstName.value,
      lastNameFr: lastName.value,
      firstNameAr: firstNameAr.value,
      lastNameAr: lastNameAr.value,
      birthDate: dateOfBirth.value,
      birthPlaceFr: birthPlace.value,
      birthPlaceAr: birthPlaceAr.value,
      expiryDate: expirationDate.value,
      nationality: nationality,
      gender: genderCode,
      address: address.value,
      addressFr: addressFr.value,
      addressAr: addressAr.value,
      fatherName: fatherName.value,
      fatherNameFr: fatherNameFr.value,
      fatherNameAr: fatherNameAr.value,
      motherName: motherName.value,
      motherNameFr: motherNameFr.value,
      motherNameAr: motherNameAr.value,
      civilRegistrationNumber: civilRegistrationNumber.value,
      mrz: mrzText,
      source: 'NFC',
      scannedAt: (readAt ?? DateTime.now()).toUtc().toIso8601String(),
    );
  }

  /// Redacted diagnostic summary of EF.COM, Data Group read/decode statuses,
  /// TLV tag metadata (tags, lengths, encodings, Arabic Unicode presence),
  /// DG2 portrait decode status, and decoding exceptions — zero personal data.
  String toRedactedDiagnosticSummary() {
    final buf = StringBuffer()
      ..writeln('--- CNIE Data Group & Decoding Diagnostics (Redacted) ---')
      ..writeln(
        'Phase: ${phase.name} • Protocol: ${accessProtocolUsed ?? 'N/A'}',
      )
      ..writeln(
        'EF.COM Advertised DGs: ${comAdvertisedGroups.isEmpty ? 'Not read / empty' : comAdvertisedGroups.join(', ')}',
      )
      ..writeln(
        'Data Groups Read: ${dataGroupsRead.isEmpty ? 'None' : dataGroupsRead.join(', ')}',
      )
      ..writeln(
        'DG2 Portrait Status: ${photoStatus.name} (${photoDetail ?? 'N/A'})',
      );
    if (dg13SodHashVerified != null) {
      buf.writeln(
        'DG13 EF.SOD Integrity: ${dg13SodHashVerified! ? 'VERIFIED (hash matches EF.SOD)' : 'MISMATCH'}',
      );
    }
    if (dg13Parsed != null) {
      buf.write(dg13Parsed!.toRedactedStructureReport());
    }
    if (performanceMetrics != null) {
      buf.write(performanceMetrics!.toRedactedSummary());
    }

    for (final r in dataGroupReports) {
      final adv = r.advertisedInCom == null
          ? 'unknown'
          : (r.advertisedInCom! ? 'yes' : 'no');
      buf.writeln(
        '  • ${r.dg}: advertisedInCom=$adv, bytes=${r.byteLength ?? 'N/A'}, '
        'readStatus=${r.readStatus ?? r.status.name}, '
        'decodingStatus=${r.decodingStatus ?? 'N/A'}, '
        'SW=${r.statusWord ?? 'N/A'}',
      );
      if (r.decodingException != null && r.decodingException!.isNotEmpty) {
        buf.writeln('    decodingException: ${r.decodingException}');
      }
      if (r.tlvTags.isNotEmpty) {
        final hasAr = r.tlvTags.any((t) => t.hasArabicUnicode);
        buf.writeln(
          '    tlvTags (${r.tlvTags.length}, hasArabicUnicode=$hasAr):',
        );
        for (final t in r.tlvTags) {
          buf.writeln(
            '      - Tag ${t.tag}: length=${t.length}B, encoding=${t.encoding}, arabicUnicode=${t.hasArabicUnicode}',
          );
        }
      }
    }
    return buf.toString();
  }
}
