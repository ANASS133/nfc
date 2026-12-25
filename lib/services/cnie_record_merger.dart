import 'package:annex/models/cnie_models.dart';
import 'package:annex/models/cnie_ocr_models.dart';
import 'package:annex/services/cnie_parser_service.dart';

/// Unified merger combining:
/// 1) Authorized NFC chip results (PACE/BAC + EF.SOD Passive Auth)
/// 2) Explicit manual agent corrections
///
/// Preserves per-field `FieldProvenance`.
class CnieRecordMerger {
  CnieRecordMerger._();

  /// Merges optional pre-parsed/manual bundle and optional NFC chip result into
  /// one canonical `CnieExtractionBundle`.
  static CnieExtractionBundle? mergeAll({
    CnieExtractionBundle? ocrBundleOverride,
    CnieIdentityResult? nfcResult,
  }) {
    final CnieExtractionBundle? ocrBundle = ocrBundleOverride;

    final hasNfc =
        nfcResult != null && nfcResult.phase == CnieReadPhase.completed;
    final hasOcr = ocrBundle != null;

    if (!hasNfc && !hasOcr) return null;
    if (!hasNfc && hasOcr) return ocrBundle;

    final nfcVerified = (nfcResult!.passiveAuthSummary ?? '').startsWith(
      'Valid',
    );
    final nfcOrigin = nfcVerified
        ? FieldOrigin.nfcCryptographicallyVerified
        : FieldOrigin.nfcChip;
    final nfcFields = _extractNfcMap(nfcResult);

    if (!hasOcr) {
      final nfcRecord = nfcResult.toStandardNfcRecord().copyWith(
        birthDate: nfcFields['birth_date'],
        expiryDate: nfcFields['expiry_date'],
      );

      final provenance = <String, FieldProvenance>{
        for (final entry in nfcFields.entries)
          if (entry.value != null)
            entry.key: FieldProvenance(
              origin: nfcOrigin,
              detail: nfcResult.accessProtocolUsed,
            ),
      };

      return CnieExtractionBundle(
        record: nfcRecord,
        generation: CnieCardGeneration.v2,
        provenance: Map.unmodifiable(provenance),
        validationIssues: CnieParserService.validateRecord(nfcRecord),
        nfcCryptographicallyVerified: nfcVerified,
      );
    }

    // Both NFC and OCR exist — merge & detect NFC-vs-OCR mismatches alongside Recto-vs-Verso.
    final ocrRecord = ocrBundle.record;
    final mergedProvenance = Map<String, FieldProvenance>.from(
      ocrBundle.provenance,
    );
    final inconsistencies = <CnieInconsistency>[...ocrBundle.inconsistencies];

    const comparableFields = <String, String>{
      'cin_number': 'CIN / Identity Number',
      'document_number': 'Document Number (MRZ)',
      'first_name_fr': 'First Name (FR)',
      'last_name_fr': 'Last Name (FR)',
      'first_name_ar': 'First Name (AR)',
      'last_name_ar': 'Last Name (AR)',
      'birth_date': 'Birth Date',
      'birth_place_fr': 'Birth Place (FR)',
      'birth_place_ar': 'Birth Place (AR)',
      'expiry_date': 'Expiry Date',
      'nationality': 'Nationality',
      'gender': 'Gender',
      'address': 'Address',
      'address_fr': 'Address (FR)',
      'address_ar': 'Address (AR)',
      'father_name': 'Father Name',
      'father_name_fr': 'Father Name (FR)',
      'father_name_ar': 'Father Name (AR)',
      'mother_name': 'Mother Name',
      'mother_name_fr': 'Mother Name (FR)',
      'mother_name_ar': 'Mother Name (AR)',
      'civil_registration_number': 'Civil Registration No.',
    };

    var mergedRecord = ocrRecord.copyWith(
      source: 'NFC+OCR',
      scannedAt: (nfcResult.readAt ?? DateTime.now()).toUtc().toIso8601String(),
    );

    for (final entry in comparableFields.entries) {
      final key = entry.key;
      final label = entry.value;
      final nfcVal = nfcFields[key];
      final ocrVal = ocrRecord.valueForKey(key);
      final ocrProv = ocrBundle.provenance[key];

      if (nfcVal == null) continue;

      if (ocrVal != null) {
        if (_valuesMatch(key, ocrVal, nfcVal)) {
          mergedRecord = mergedRecord.withFieldValue(key, nfcVal);
          mergedProvenance[key] = FieldProvenance(
            origin: nfcVerified ? FieldOrigin.nfcAndOcrMatch : nfcOrigin,
            confidence: ocrProv?.confidence,
            detail: 'Matches between NFC chip and OCR',
          );
        } else {
          inconsistencies.add(
            CnieInconsistency(
              fieldKey: key,
              fieldLabel: label,
              ocrValue: ocrVal,
              nfcValue: nfcVal,
              description:
                  '$label differs between OCR ("$ocrVal") and NFC chip ("$nfcVal"). '
                  'Cryptographically read NFC value was prioritized.',
            ),
          );
          mergedRecord = mergedRecord.withFieldValue(key, nfcVal);
          mergedProvenance[key] = FieldProvenance(
            origin: nfcOrigin,
            detail: 'Overrides conflicting OCR value ("$ocrVal")',
          );
        }
      } else {
        mergedRecord = mergedRecord.withFieldValue(key, nfcVal);
        mergedProvenance[key] = FieldProvenance(
          origin: nfcOrigin,
          detail: nfcResult.accessProtocolUsed,
        );
      }
    }

    return CnieExtractionBundle(
      record: mergedRecord,
      generation: ocrBundle.generation == CnieCardGeneration.unknown
          ? CnieCardGeneration.v2
          : ocrBundle.generation,
      provenance: Map.unmodifiable(mergedProvenance),
      validationIssues: CnieParserService.validateRecord(
        mergedRecord,
        mrzCheckDigitsValid: ocrBundle.mrzCheckDigitsValid,
      ),
      inconsistencies: List.unmodifiable(inconsistencies),
      overallOcrConfidence: ocrBundle.overallOcrConfidence,
      detectedCan: ocrBundle.detectedCan,
      nfcCryptographicallyVerified: nfcVerified,
      mrzCheckDigitsValid: ocrBundle.mrzCheckDigitsValid,
    );
  }

  static Map<String, String?> _extractNfcMap(CnieIdentityResult nfc) {
    final std = nfc.toStandardNfcRecord();
    return <String, String?>{
      'cin_number': std.cinNumber,
      'document_number': std.documentNumber,
      'first_name_fr': std.firstNameFr,
      'last_name_fr': std.lastNameFr,
      'first_name_ar': std.firstNameAr,
      'last_name_ar': std.lastNameAr,
      'birth_date':
          CnieParserService.normalizeDateToIso(std.birthDate) ?? std.birthDate,
      'birth_place_fr': std.birthPlaceFr,
      'birth_place_ar': std.birthPlaceAr,
      'expiry_date':
          CnieParserService.normalizeDateToIso(std.expiryDate) ??
          std.expiryDate,
      'nationality': std.nationality,
      'gender': std.gender,
      'address': std.address,
      'address_fr': std.addressFr,
      'address_ar': std.addressAr,
      'father_name': std.fatherName,
      'father_name_fr': std.fatherNameFr,
      'father_name_ar': std.fatherNameAr,
      'mother_name': std.motherName,
      'mother_name_fr': std.motherNameFr,
      'mother_name_ar': std.motherNameAr,
      'civil_registration_number': std.civilRegistrationNumber,
      'mrz': std.mrz,
    };
  }

  static bool _valuesMatch(String key, String a, String b) {
    if (key == 'cin_number') {
      return _foldAlphaNum(a) == _foldAlphaNum(b);
    }
    return _foldWords(a) == _foldWords(b);
  }

  static String _foldWords(String value) => value
      .toUpperCase()
      .replaceAll('É', 'E')
      .replaceAll('È', 'E')
      .replaceAll('Ê', 'E')
      .replaceAll('À', 'A')
      .replaceAll('Â', 'A')
      .replaceAll('Ç', 'C')
      .replaceAll(RegExp(r'[\s\-]+'), ' ')
      .trim();

  static String _foldAlphaNum(String input) =>
      input.toUpperCase().replaceAll(RegExp(r'[^A-Z0-9\u0600-\u06FF]'), '');
}
