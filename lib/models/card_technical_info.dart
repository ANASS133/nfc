import 'dart:typed_data';

import 'package:annex/models/apdu_models.dart';

/// Technical metadata extracted directly from the Android NFC stack and ISO-DEP layer.
final class CardTechnicalInfo {
  const CardTechnicalInfo({
    required this.detectedAt,
    required this.technologies,
    required this.isIsoDepSupported,
    this.tagId,
    this.historicalBytes,
    this.hiLayerResponse,
    this.maxTransceiveLength,
    this.timeoutMs,
    this.isExtendedLengthApduSupported,
    this.atqa,
    this.sak,
    this.nfcBApplicationData,
    this.nfcBProtocolInfo,
  });

  /// Timestamp when the tag was detected.
  final DateTime detectedAt;

  /// Tag identifier (UID / PUPI), if exposed by the contactless interface.
  final Uint8List? tagId;

  /// Android NFC technology class names reported by `Tag.getTechList()`.
  final List<String> technologies;

  /// Whether `android.nfc.tech.IsoDep` (ISO/IEC 14443-4) is supported.
  final bool isIsoDepSupported;

  /// ISO 14443-4 Type A historical bytes (ATS), if exposed.
  final Uint8List? historicalBytes;

  /// ISO 14443-4 Type B higher-layer response bytes, if exposed.
  final Uint8List? hiLayerResponse;

  /// Maximum ISO-DEP transceive buffer length in bytes, if exposed.
  final int? maxTransceiveLength;

  /// Current ISO-DEP transceive timeout in milliseconds, if exposed.
  final int? timeoutMs;

  /// Whether extended-length APDUs are supported by the Android NFC controller.
  final bool? isExtendedLengthApduSupported;

  /// ISO 14443-3A ATQA bytes, if the card uses NFC-A.
  final Uint8List? atqa;

  /// ISO 14443-3A SAK byte, if the card uses NFC-A.
  final int? sak;

  /// ISO 14443-3B application data bytes, if the card uses NFC-B.
  final Uint8List? nfcBApplicationData;

  /// ISO 14443-3B protocol info bytes, if the card uses NFC-B.
  final Uint8List? nfcBProtocolInfo;

  String? get tagIdHex =>
      tagId == null || tagId!.isEmpty ? null : formatHex(tagId!);

  String? get historicalBytesHex =>
      historicalBytes == null || historicalBytes!.isEmpty
      ? null
      : formatHex(historicalBytes!);

  String? get hiLayerResponseHex =>
      hiLayerResponse == null || hiLayerResponse!.isEmpty
      ? null
      : formatHex(hiLayerResponse!);

  String? get atqaHex =>
      atqa == null || atqa!.isEmpty ? null : formatHex(atqa!);

  String? get sakHex => sak == null
      ? null
      : '0x${sak!.toRadixString(16).padLeft(2, '0').toUpperCase()}';

  String? get nfcBApplicationDataHex =>
      nfcBApplicationData == null || nfcBApplicationData!.isEmpty
      ? null
      : formatHex(nfcBApplicationData!);

  String? get nfcBProtocolInfoHex =>
      nfcBProtocolInfo == null || nfcBProtocolInfo!.isEmpty
      ? null
      : formatHex(nfcBProtocolInfo!);

  /// Human-readable short names for Android NFC technologies (e.g., `IsoDep`, `NfcA`).
  List<String> get shortTechnologies => technologies
      .map((tech) => tech.contains('.') ? tech.split('.').last : tech)
      .toList(growable: false);

  /// Identifies whether NFC-A or NFC-B RF modulation is reported.
  String get rfModulation {
    final shorts = shortTechnologies;
    if (shorts.contains('NfcA')) return 'ISO 14443-3A (NFC-A)';
    if (shorts.contains('NfcB')) return 'ISO 14443-3B (NFC-B)';
    if (isIsoDepSupported) return 'ISO 14443-4 (ISO-DEP)';
    return 'Unknown';
  }

  /// Exports a diagnostic summary with UID redacted for privacy.
  String toRedactedDiagnosticSummary() {
    final buffer = StringBuffer()
      ..writeln('--- Card Technical Info (Redacted) ---')
      ..writeln('Detected At: ${detectedAt.toUtc().toIso8601String()}')
      ..writeln(
        'Tag ID (UID): ${tagId == null || tagId!.isEmpty ? 'Not exposed' : '[REDACTED: ${tagId!.length} bytes]'}',
      )
      ..writeln('Technologies: ${shortTechnologies.join(', ')}')
      ..writeln('ISO-DEP Compatible: ${isIsoDepSupported ? 'Yes' : 'No'}')
      ..writeln('RF Modulation: $rfModulation')
      ..writeln('Historical Bytes: ${historicalBytesHex ?? 'Not available'}')
      ..writeln('Hi-Layer Response: ${hiLayerResponseHex ?? 'Not available'}')
      ..writeln(
        'Max Transceive Length: ${maxTransceiveLength != null ? '$maxTransceiveLength bytes' : 'Not available'}',
      )
      ..writeln(
        'Extended Length APDU: ${isExtendedLengthApduSupported == null ? 'Unknown' : (isExtendedLengthApduSupported! ? 'Supported' : 'Not supported')}',
      );
    return buffer.toString();
  }
}
