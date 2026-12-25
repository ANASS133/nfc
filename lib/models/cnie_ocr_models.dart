import 'dart:convert';

/// Side of the physical Moroccan CNIE card.
enum CardSide { front, back }

/// Detected generation of the Moroccan CNIE card layout.
enum CnieCardGeneration {
  /// First-generation CNIE (2008–2020): barcode, printed filiation & address.
  v1,

  /// Second-generation biometric CNIE (2020+): NFC chip, 6-digit CAN, 3-line TD1 MRZ.
  v2,

  /// Generation could not be determined unambiguously.
  unknown,
}

extension CnieCardGenerationLabel on CnieCardGeneration {
  String get label => switch (this) {
    CnieCardGeneration.v1 => 'CNIE v1 (2008–2020 Layout)',
    CnieCardGeneration.v2 => 'CNIE v2 (2020+ Biometric / MRZ Layout)',
    CnieCardGeneration.unknown => 'Unclassified CNIE Layout',
  };
}

/// Script category recognized by an on-device OCR pass.
enum OcrScript { latin, arabic }

/// Single recognized text line with optional confidence score (0.0 to 1.0).
final class OcrLineObservation {
  const OcrLineObservation({
    required this.text,
    required this.script,
    this.confidence,
  });

  final String text;
  final OcrScript script;
  final double? confidence;
}

/// Output of capturing, preprocessing, and running dual OCR on one side of a CNIE.
final class CardSideScanResult {
  const CardSideScanResult({
    required this.side,
    required this.originalImagePath,
    required this.processedImagePath,
    required this.boundaryDetected,
    required this.perspectiveCorrected,
    required this.enhancedForOcr,
    required this.latinText,
    required this.latinLines,
    required this.arabicText,
    required this.arabicLines,
    required this.scannedAt,
    this.latinConfidence,
    this.arabicConfidence,
    this.arabicOcrWarning,
  });

  final CardSide side;
  final String originalImagePath;
  final String processedImagePath;
  final bool boundaryDetected;
  final bool perspectiveCorrected;
  final bool enhancedForOcr;
  final String latinText;
  final List<OcrLineObservation> latinLines;
  final double? latinConfidence;
  final String arabicText;
  final List<OcrLineObservation> arabicLines;
  final double? arabicConfidence;
  final String? arabicOcrWarning;
  final DateTime scannedAt;

  double? get combinedConfidence {
    final scores = <double>[
      ?latinConfidence,
      if (arabicConfidence != null && arabicText.trim().isNotEmpty)
        arabicConfidence!,
    ];
    if (scores.isEmpty) return null;
    return scores.reduce((a, b) => a + b) / scores.length;
  }
}

/// Exact provenance of an individual field across OCR, NFC, and manual review.
enum FieldOrigin {
  /// Extracted optically via on-device OCR (not cryptographically verified).
  ocr,

  /// Read from the CNIE chip via authorized PACE/BAC with valid Passive Auth (`EF.SOD`).
  nfcCryptographicallyVerified,

  /// Read from the CNIE chip via authorized PACE/BAC without full signature verification.
  nfcChip,

  /// Present in both NFC (authoritative) and OCR with matching values.
  nfcAndOcrMatch,

  /// Manually entered or corrected by the user during review.
  manual,
}

extension FieldOriginLabel on FieldOrigin {
  String get label => switch (this) {
    FieldOrigin.ocr => 'OCR',
    FieldOrigin.nfcCryptographicallyVerified => 'NFC Verified',
    FieldOrigin.nfcChip => 'NFC Chip',
    FieldOrigin.nfcAndOcrMatch => 'NFC Verified + OCR',
    FieldOrigin.manual => 'Manual Edit',
  };

  bool get isCryptographicallyVerified =>
      this == FieldOrigin.nfcCryptographicallyVerified ||
      this == FieldOrigin.nfcAndOcrMatch;
}

/// Provenance metadata preserved for each individual field.
final class FieldProvenance {
  const FieldProvenance({required this.origin, this.confidence, this.detail});

  final FieldOrigin origin;
  final double? confidence;
  final String? detail;
}

/// Validation warning or error produced when checking extracted fields.
final class ValidationIssue {
  const ValidationIssue({
    required this.fieldKey,
    required this.message,
    this.isError = false,
  });

  final String fieldKey;
  final String message;
  final bool isError;
}

/// Detected discrepancy between NFC chip data and OCR camera extraction.
final class CnieInconsistency {
  const CnieInconsistency({
    required this.fieldKey,
    required this.fieldLabel,
    required this.ocrValue,
    required this.nfcValue,
    required this.description,
  });

  final String fieldKey;
  final String fieldLabel;
  final String ocrValue;
  final String nfcValue;
  final String description;
}

/// Standardized Moroccan CNIE identity record matching the required 19-field JSON schema.
///
/// Missing fields are always `null` — values are never invented.
final class CnieDocumentRecord {
  const CnieDocumentRecord({
    this.documentType = 'CNIE',
    this.country = 'MAR',
    this.cinNumber,
    this.documentNumber,
    this.firstNameFr,
    this.lastNameFr,
    this.firstNameAr,
    this.lastNameAr,
    this.birthDate,
    this.birthPlaceFr,
    this.birthPlaceAr,
    this.expiryDate,
    this.nationality,
    this.gender,
    this.address,
    this.addressFr,
    this.addressAr,
    this.fatherName,
    this.fatherNameFr,
    this.fatherNameAr,
    this.motherName,
    this.motherNameFr,
    this.motherNameAr,
    this.civilRegistrationNumber,
    this.mrz,
    this.source = 'OCR',
    this.scannedAt,
  });

  final String documentType;
  final String country;
  final String? cinNumber;

  /// Separate MRZ document/card serial number (Line 1 chars 6..14); NOT the Moroccan CIN.
  final String? documentNumber;
  final String? firstNameFr;
  final String? lastNameFr;
  final String? firstNameAr;
  final String? lastNameAr;
  final String? birthDate;
  final String? birthPlaceFr;
  final String? birthPlaceAr;
  final String? expiryDate;
  final String? nationality;
  final String? gender;
  final String? address;
  final String? addressFr;
  final String? addressAr;
  final String? fatherName;
  final String? fatherNameFr;
  final String? fatherNameAr;
  final String? motherName;
  final String? motherNameFr;
  final String? motherNameAr;
  final String? civilRegistrationNumber;
  final String? mrz;
  final String source;
  final String? scannedAt;

  /// Produces the standardized JSON structure specified for export.
  /// Preserves the 19-key base schema and appends bilingual DG13 fields
  /// (`address_fr`, `address_ar`, `father_name_fr`, `father_name_ar`,
  /// `mother_name_fr`, `mother_name_ar`, `civil_registration_number`)
  /// whenever populated or when `source` includes `NFC`.
  Map<String, dynamic> toStandardJson() {
    final map = <String, dynamic>{
      'document_type': documentType,
      'country': country,
      'cin_number': _nullIfBlank(cinNumber),
      'first_name_fr': _nullIfBlank(firstNameFr),
      'last_name_fr': _nullIfBlank(lastNameFr),
      'first_name_ar': _nullIfBlank(firstNameAr),
      'last_name_ar': _nullIfBlank(lastNameAr),
      'birth_date': _nullIfBlank(birthDate),
      'birth_place_fr': _nullIfBlank(birthPlaceFr),
      'birth_place_ar': _nullIfBlank(birthPlaceAr),
      'expiry_date': _nullIfBlank(expiryDate),
      'nationality': _nullIfBlank(nationality),
      'gender': _nullIfBlank(gender),
      'address': _nullIfBlank(address),
      'father_name': _nullIfBlank(fatherName),
      'mother_name': _nullIfBlank(motherName),
      'mrz': _nullIfBlank(mrz),
      'source': source,
      'scanned_at': _nullIfBlank(scannedAt),
    };
    final includeExtended =
        source.contains('NFC') ||
        _nullIfBlank(addressFr) != null ||
        _nullIfBlank(addressAr) != null ||
        _nullIfBlank(fatherNameFr) != null ||
        _nullIfBlank(fatherNameAr) != null ||
        _nullIfBlank(motherNameFr) != null ||
        _nullIfBlank(motherNameAr) != null ||
        _nullIfBlank(civilRegistrationNumber) != null;
    if (includeExtended) {
      map['address_fr'] = _nullIfBlank(addressFr);
      map['address_ar'] = _nullIfBlank(addressAr);
      map['father_name_fr'] = _nullIfBlank(fatherNameFr);
      map['father_name_ar'] = _nullIfBlank(fatherNameAr);
      map['mother_name_fr'] = _nullIfBlank(motherNameFr);
      map['mother_name_ar'] = _nullIfBlank(motherNameAr);
      map['civil_registration_number'] = _nullIfBlank(civilRegistrationNumber);
    }
    return map;
  }

  /// Pretty-printed JSON representation for on-screen display, copying, and file export.
  String toPrettyJson() =>
      const JsonEncoder.withIndent('  ').convert(toStandardJson());

  CnieDocumentRecord copyWith({
    String? documentType,
    String? country,
    Object? cinNumber = _sentinel,
    Object? documentNumber = _sentinel,
    Object? firstNameFr = _sentinel,
    Object? lastNameFr = _sentinel,
    Object? firstNameAr = _sentinel,
    Object? lastNameAr = _sentinel,
    Object? birthDate = _sentinel,
    Object? birthPlaceFr = _sentinel,
    Object? birthPlaceAr = _sentinel,
    Object? expiryDate = _sentinel,
    Object? nationality = _sentinel,
    Object? gender = _sentinel,
    Object? address = _sentinel,
    Object? addressFr = _sentinel,
    Object? addressAr = _sentinel,
    Object? fatherName = _sentinel,
    Object? fatherNameFr = _sentinel,
    Object? fatherNameAr = _sentinel,
    Object? motherName = _sentinel,
    Object? motherNameFr = _sentinel,
    Object? motherNameAr = _sentinel,
    Object? civilRegistrationNumber = _sentinel,
    Object? mrz = _sentinel,
    String? source,
    Object? scannedAt = _sentinel,
  }) {
    return CnieDocumentRecord(
      documentType: documentType ?? this.documentType,
      country: country ?? this.country,
      cinNumber: identical(cinNumber, _sentinel)
          ? this.cinNumber
          : _nullIfBlank(cinNumber as String?),
      documentNumber: identical(documentNumber, _sentinel)
          ? this.documentNumber
          : _nullIfBlank(documentNumber as String?),
      firstNameFr: identical(firstNameFr, _sentinel)
          ? this.firstNameFr
          : _nullIfBlank(firstNameFr as String?),
      lastNameFr: identical(lastNameFr, _sentinel)
          ? this.lastNameFr
          : _nullIfBlank(lastNameFr as String?),
      firstNameAr: identical(firstNameAr, _sentinel)
          ? this.firstNameAr
          : _nullIfBlank(firstNameAr as String?),
      lastNameAr: identical(lastNameAr, _sentinel)
          ? this.lastNameAr
          : _nullIfBlank(lastNameAr as String?),
      birthDate: identical(birthDate, _sentinel)
          ? this.birthDate
          : _nullIfBlank(birthDate as String?),
      birthPlaceFr: identical(birthPlaceFr, _sentinel)
          ? this.birthPlaceFr
          : _nullIfBlank(birthPlaceFr as String?),
      birthPlaceAr: identical(birthPlaceAr, _sentinel)
          ? this.birthPlaceAr
          : _nullIfBlank(birthPlaceAr as String?),
      expiryDate: identical(expiryDate, _sentinel)
          ? this.expiryDate
          : _nullIfBlank(expiryDate as String?),
      nationality: identical(nationality, _sentinel)
          ? this.nationality
          : _nullIfBlank(nationality as String?),
      gender: identical(gender, _sentinel)
          ? this.gender
          : _nullIfBlank(gender as String?),
      address: identical(address, _sentinel)
          ? this.address
          : _nullIfBlank(address as String?),
      addressFr: identical(addressFr, _sentinel)
          ? this.addressFr
          : _nullIfBlank(addressFr as String?),
      addressAr: identical(addressAr, _sentinel)
          ? this.addressAr
          : _nullIfBlank(addressAr as String?),
      fatherName: identical(fatherName, _sentinel)
          ? this.fatherName
          : _nullIfBlank(fatherName as String?),
      fatherNameFr: identical(fatherNameFr, _sentinel)
          ? this.fatherNameFr
          : _nullIfBlank(fatherNameFr as String?),
      fatherNameAr: identical(fatherNameAr, _sentinel)
          ? this.fatherNameAr
          : _nullIfBlank(fatherNameAr as String?),
      motherName: identical(motherName, _sentinel)
          ? this.motherName
          : _nullIfBlank(motherName as String?),
      motherNameFr: identical(motherNameFr, _sentinel)
          ? this.motherNameFr
          : _nullIfBlank(motherNameFr as String?),
      motherNameAr: identical(motherNameAr, _sentinel)
          ? this.motherNameAr
          : _nullIfBlank(motherNameAr as String?),
      civilRegistrationNumber: identical(civilRegistrationNumber, _sentinel)
          ? this.civilRegistrationNumber
          : _nullIfBlank(civilRegistrationNumber as String?),
      mrz: identical(mrz, _sentinel) ? this.mrz : _nullIfBlank(mrz as String?),
      source: source ?? this.source,
      scannedAt: identical(scannedAt, _sentinel)
          ? this.scannedAt
          : _nullIfBlank(scannedAt as String?),
    );
  }

  /// Returns a field value by standardized JSON key name.
  String? valueForKey(String key) => switch (key) {
    'cin_number' => cinNumber,
    'document_number' => documentNumber,
    'first_name_fr' => firstNameFr,
    'last_name_fr' => lastNameFr,
    'first_name_ar' => firstNameAr,
    'last_name_ar' => lastNameAr,
    'birth_date' => birthDate,
    'birth_place_fr' => birthPlaceFr,
    'birth_place_ar' => birthPlaceAr,
    'expiry_date' => expiryDate,
    'nationality' => nationality,
    'gender' => gender,
    'address' => address,
    'address_fr' => addressFr,
    'address_ar' => addressAr,
    'father_name' => fatherName,
    'father_name_fr' => fatherNameFr,
    'father_name_ar' => fatherNameAr,
    'mother_name' => motherName,
    'mother_name_fr' => motherNameFr,
    'mother_name_ar' => motherNameAr,
    'civil_registration_number' => civilRegistrationNumber,
    'mrz' => mrz,
    _ => null,
  };

  /// Updates a single field by standardized JSON key name.
  CnieDocumentRecord withFieldValue(String key, String? value) => switch (key) {
    'cin_number' => copyWith(cinNumber: value),
    'document_number' => copyWith(documentNumber: value),
    'first_name_fr' => copyWith(firstNameFr: value),
    'last_name_fr' => copyWith(lastNameFr: value),
    'first_name_ar' => copyWith(firstNameAr: value),
    'last_name_ar' => copyWith(lastNameAr: value),
    'birth_date' => copyWith(birthDate: value),
    'birth_place_fr' => copyWith(birthPlaceFr: value),
    'birth_place_ar' => copyWith(birthPlaceAr: value),
    'expiry_date' => copyWith(expiryDate: value),
    'nationality' => copyWith(nationality: value),
    'gender' => copyWith(gender: value),
    'address' => copyWith(address: value),
    'address_fr' => copyWith(addressFr: value),
    'address_ar' => copyWith(addressAr: value),
    'father_name' => copyWith(fatherName: value),
    'father_name_fr' => copyWith(fatherNameFr: value),
    'father_name_ar' => copyWith(fatherNameAr: value),
    'mother_name' => copyWith(motherName: value),
    'mother_name_fr' => copyWith(motherNameFr: value),
    'mother_name_ar' => copyWith(motherNameAr: value),
    'civil_registration_number' => copyWith(civilRegistrationNumber: value),
    'mrz' => copyWith(mrz: value),
    _ => this,
  };

  static String? _nullIfBlank(String? value) {
    if (value == null) return null;
    final trimmed = value.trim();
    return trimmed.isEmpty ? null : trimmed;
  }
}

const Object _sentinel = Object();

/// Full extraction + validation + NFC merge bundle held strictly in volatile memory.
final class CnieExtractionBundle {
  const CnieExtractionBundle({
    required this.record,
    required this.generation,
    required this.provenance,
    required this.validationIssues,
    this.inconsistencies = const [],
    this.overallOcrConfidence,
    this.detectedCan,
    this.nfcCryptographicallyVerified = false,
    this.mrzCheckDigitsValid,
  });

  final CnieDocumentRecord record;
  final CnieCardGeneration generation;
  final Map<String, FieldProvenance> provenance;
  final List<ValidationIssue> validationIssues;
  final List<CnieInconsistency> inconsistencies;
  final double? overallOcrConfidence;

  /// Optional 6-digit CAN printed on CNIE v2 front (offered as a helper for NFC PACE).
  final String? detectedCan;

  /// Whether NFC data in this bundle passed Passive Authentication (`EF.SOD`).
  final bool nfcCryptographicallyVerified;

  /// Result of ICAO 9303 MRZ check-digit verification when MRZ was extracted.
  final bool? mrzCheckDigitsValid;

  bool get hasErrors => validationIssues.any((issue) => issue.isError);
  bool get hasInconsistencies => inconsistencies.isNotEmpty;

  CnieExtractionBundle copyWith({
    CnieDocumentRecord? record,
    CnieCardGeneration? generation,
    Map<String, FieldProvenance>? provenance,
    List<ValidationIssue>? validationIssues,
    List<CnieInconsistency>? inconsistencies,
    double? overallOcrConfidence,
    String? detectedCan,
    bool? nfcCryptographicallyVerified,
    bool? mrzCheckDigitsValid,
  }) {
    return CnieExtractionBundle(
      record: record ?? this.record,
      generation: generation ?? this.generation,
      provenance: provenance ?? this.provenance,
      validationIssues: validationIssues ?? this.validationIssues,
      inconsistencies: inconsistencies ?? this.inconsistencies,
      overallOcrConfidence: overallOcrConfidence ?? this.overallOcrConfidence,
      detectedCan: detectedCan ?? this.detectedCan,
      nfcCryptographicallyVerified:
          nfcCryptographicallyVerified ?? this.nfcCryptographicallyVerified,
      mrzCheckDigitsValid: mrzCheckDigitsValid ?? this.mrzCheckDigitsValid,
    );
  }
}
