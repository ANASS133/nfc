import 'dart:convert';

import 'package:annex/models/cnie_models.dart';
import 'package:annex/models/cnie_ocr_models.dart';
import 'package:annex/services/cnie_parser_service.dart';
import 'package:annex/services/cnie_record_merger.dart';
import 'package:annex/services/cnie_scan_controller.dart';
import 'package:annex/services/nfc_lab_controller.dart';
import 'package:eid_icao/eid_icao.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  String buildValidMoroccanTd1Mrz({
    required String docNum,
    required String birthYyMmDd,
    required String sex,
    required String expiryYyMmDd,
    required String lastName,
    required String firstName,
  }) {
    final doc9 = docNum.padRight(9, '<');
    final docCd = mrzCheckDigit(doc9);
    final line1 = 'I<MAR$doc9$docCd'.padRight(30, '<');

    final birthCd = mrzCheckDigit(birthYyMmDd);
    final expCd = mrzCheckDigit(expiryYyMmDd);
    final l2Prefix = '$birthYyMmDd$birthCd$sex$expiryYyMmDd${expCd}MAR'
        .padRight(29, '<');
    final compositeInput =
        line1.substring(5, 30) +
        l2Prefix.substring(0, 7) +
        l2Prefix.substring(8, 15) +
        l2Prefix.substring(18, 29);
    final compCd = mrzCheckDigit(compositeInput);
    final line2 = '$l2Prefix$compCd';
    final line3 = '$lastName<<$firstName'.padRight(30, '<');
    return '$line1\n$line2\n$line3';
  }

  group(
    'CnieParserService multi-generation parsing & ISO 8601 normalization',
    () {
      test('normalizes European, ISO, and Arabic-Indic dates and rejects invalid dates', () {
        expect(
          CnieParserService.normalizeDateToIso('14.05.1995'),
          '1995-05-14',
        );
        expect(
          CnieParserService.normalizeDateToIso('05/12/2031'),
          '2031-12-05',
        );
        expect(
          CnieParserService.normalizeDateToIso('1990-01-09'),
          '1990-01-09',
        );
        expect(
          CnieParserService.normalizeDateToIso('١٤/٠٥/١٩٩٥'),
          '1995-05-14',
        );
        expect(CnieParserService.normalizeDateToIso('31.02.1995'), isNull);
        expect(CnieParserService.normalizeDateToIso('not-a-date'), isNull);
      });

      test('parses CNIE v2 front + back (Arabic, French, CAN, valid TD1 MRZ) into exact JSON schema', () {
        final validMrz = buildValidMoroccanTd1Mrz(
          docNum: 'AB123456',
          birthYyMmDd: '950514',
          sex: 'M',
          expiryYyMmDd: '310514',
          lastName: 'BENALI',
          firstName: 'YOUSSEF',
        );

        final front = CardSideScanResult(
          side: CardSide.front,
          originalImagePath: 'front.jpg',
          processedImagePath: 'front_proc.jpg',
          boundaryDetected: true,
          perspectiveCorrected: true,
          enhancedForOcr: true,
          latinText: '''
ROYAUME DU MAROC
CARTE NATIONALE D'IDENTITE ELECTRONIQUE
YOUSSEF
BENALI
Né le 14.05.1995
à SETTAT
Valable jusqu'au 14.05.2031
N° AB123456
CAN 482910
''',
          latinLines: const [],
          latinConfidence: 0.94,
          arabicText: '''
المملكة المغربية
البطاقة الوطنية للتعريف الإلكترونية
يوسف
بنعلي
تاريخ الازدياد 14.05.1995
بـ سطات
صالحة إلى غاية 14.05.2031
''',
          arabicLines: const [],
          arabicConfidence: 0.82,
          scannedAt: DateTime.utc(2026, 12, 24, 13, 0, 0),
        );

        final back = CardSideScanResult(
          side: CardSide.back,
          originalImagePath: 'back.jpg',
          processedImagePath: 'back_proc.jpg',
          boundaryDetected: true,
          perspectiveCorrected: true,
          enhancedForOcr: true,
          latinText: validMrz,
          latinLines: const [],
          latinConfidence: 0.96,
          arabicText: '',
          arabicLines: const [],
          arabicConfidence: null,
          scannedAt: DateTime.utc(2026, 12, 24, 13, 0, 5),
        );

        final bundle = CnieParserService.parseFromScans(
          front: front,
          back: back,
        );
        final json = bundle.record.toStandardJson();

        expect(bundle.generation, CnieCardGeneration.v2);
        expect(bundle.mrzCheckDigitsValid, isTrue);
        expect(bundle.detectedCan, '482910');
        expect(bundle.validationIssues, isEmpty);

        // Verify exact 19-key standardized JSON schema
        expect(
          json.keys.toList(),
          equals([
            'document_type',
            'country',
            'cin_number',
            'first_name_fr',
            'last_name_fr',
            'first_name_ar',
            'last_name_ar',
            'birth_date',
            'birth_place_fr',
            'birth_place_ar',
            'expiry_date',
            'nationality',
            'gender',
            'address',
            'father_name',
            'mother_name',
            'mrz',
            'source',
            'scanned_at',
          ]),
        );

        expect(json['document_type'], 'CNIE');
        expect(json['country'], 'MAR');
        expect(json['cin_number'], 'AB123456');
        expect(json['first_name_fr'], 'YOUSSEF');
        expect(json['last_name_fr'], 'BENALI');
        expect(json['first_name_ar'], 'يوسف');
        expect(json['last_name_ar'], 'بنعلي');
        expect(json['birth_date'], '1995-05-14');
        expect(json['birth_place_fr'], 'SETTAT');
        expect(json['birth_place_ar'], 'سطات');
        expect(json['expiry_date'], '2031-05-14');
        expect(json['nationality'], 'MAR');
        expect(json['gender'], 'M');
        // Absent on CNIE v2 printed faces -> strictly null (never invented)
        expect(json['address'], isNull);
        expect(json['father_name'], isNull);
        expect(json['mother_name'], isNull);
        expect(json['mrz'], validMrz);
        expect(json['source'], 'OCR');
        expect(json['scanned_at'], '2026-12-24T13:00:05.000Z');

        // Pretty JSON roundtrips cleanly
        final decoded =
            jsonDecode(bundle.record.toPrettyJson()) as Map<String, dynamic>;
        expect(decoded['cin_number'], 'AB123456');
      });

      test(
        'parses CNIE v1 layout (filiation & address on back, no MRZ -> null)',
        () {
          final front = CardSideScanResult(
            side: CardSide.front,
            originalImagePath: 'v1_front.jpg',
            processedImagePath: 'v1_front_proc.jpg',
            boundaryDetected: true,
            perspectiveCorrected: false,
            enhancedForOcr: true,
            latinText: '''
ROYAUME DU MAROC
CARTE NATIONALE D'IDENTITE
SALMA
EL IDRISSI
Née le 03/11/1988
à CASABLANCA
Valable jusqu'au 03/11/2028
W987654
''',
            latinLines: const [],
            latinConfidence: 0.89,
            arabicText: '''
المملكة المغربية
سلمى
الإدريسي
بـ الدار البيضاء
''',
            arabicLines: const [],
            arabicConfidence: 0.78,
            scannedAt: DateTime.utc(2026, 12, 24, 13, 5, 0),
          );

          final back = CardSideScanResult(
            side: CardSide.back,
            originalImagePath: 'v1_back.jpg',
            processedImagePath: 'v1_back_proc.jpg',
            boundaryDetected: true,
            perspectiveCorrected: false,
            enhancedForOcr: true,
            latinText: '''
Fille de AHMED EL IDRISSI et de FATIMA ZAHRA
Adresse: 14 RUE MOHAMMED V SETTAT
Sexe: F
''',
            latinLines: const [],
            latinConfidence: 0.86,
            arabicText: '',
            arabicLines: const [],
            scannedAt: DateTime.utc(2026, 12, 24, 13, 5, 10),
          );

          final bundle = CnieParserService.parseFromScans(
            front: front,
            back: back,
          );
          final rec = bundle.record;

          expect(bundle.generation, CnieCardGeneration.v1);
          expect(rec.cinNumber, 'W987654');
          expect(rec.firstNameFr, 'SALMA');
          expect(rec.lastNameFr, 'EL IDRISSI');
          expect(rec.firstNameAr, 'سلمى');
          expect(rec.lastNameAr, 'الإدريسي');
          expect(rec.birthDate, '1988-11-03');
          expect(rec.birthPlaceFr, 'CASABLANCA');
          expect(rec.birthPlaceAr, 'الدار البيضاء');
          expect(rec.expiryDate, '2028-11-03');
          expect(rec.gender, 'F');
          expect(rec.fatherName, 'AHMED EL IDRISSI');
          expect(rec.motherName, 'FATIMA ZAHRA');
          expect(rec.address, '14 RUE MOHAMMED V SETTAT');
          expect(rec.mrz, isNull);
          expect(rec.nationality, isNull);
        },
      );
    },
  );

  group('IdentityMergeService NFC + OCR merging & inconsistency detection', () {
    test('merges NFC verified data with OCR Arabic/address fields and flags mismatches', () {
      final ocrBundle = CnieExtractionBundle(
        record: const CnieDocumentRecord(
          cinNumber: 'AB123456',
          firstNameFr: 'YOUSSEF',
          lastNameFr: 'BENALI',
          firstNameAr: 'يوسف',
          lastNameAr: 'بنعلي',
          // Intentional 1-day OCR misread vs NFC chip
          birthDate: '1995-05-15',
          birthPlaceFr: 'SETTAT',
          expiryDate: '2031-05-14',
          nationality: 'MAR',
          gender: 'M',
          source: 'OCR',
        ),
        generation: CnieCardGeneration.v2,
        provenance: const {
          'cin_number': FieldProvenance(
            origin: FieldOrigin.ocr,
            confidence: 0.9,
          ),
          'first_name_fr': FieldProvenance(
            origin: FieldOrigin.ocr,
            confidence: 0.9,
          ),
          'last_name_fr': FieldProvenance(
            origin: FieldOrigin.ocr,
            confidence: 0.9,
          ),
          'first_name_ar': FieldProvenance(
            origin: FieldOrigin.ocr,
            confidence: 0.8,
          ),
          'last_name_ar': FieldProvenance(
            origin: FieldOrigin.ocr,
            confidence: 0.8,
          ),
          'birth_date': FieldProvenance(
            origin: FieldOrigin.ocr,
            confidence: 0.7,
          ),
          'birth_place_fr': FieldProvenance(
            origin: FieldOrigin.ocr,
            confidence: 0.85,
          ),
          'expiry_date': FieldProvenance(
            origin: FieldOrigin.ocr,
            confidence: 0.9,
          ),
          'nationality': FieldProvenance(
            origin: FieldOrigin.ocr,
            confidence: 0.95,
          ),
          'gender': FieldProvenance(origin: FieldOrigin.ocr, confidence: 0.95),
        },
        validationIssues: const [],
        overallOcrConfidence: 0.88,
      );

      final nfcResult = CnieIdentityResult(
        phase: CnieReadPhase.completed,
        statusMessage: 'Authorized read completed',
        firstName: const IdentityField(
          label: 'First Name',
          status: IdentityFieldStatus.retrieved,
          value: 'YOUSSEF',
        ),
        lastName: const IdentityField(
          label: 'Last Name',
          status: IdentityFieldStatus.retrieved,
          value: 'BENALI',
        ),
        dateOfBirth: const IdentityField(
          label: 'Date of Birth',
          status: IdentityFieldStatus.retrieved,
          value: '1995-05-14',
        ),
        identityCardNumber: const IdentityField(
          label: 'Identity Card Number',
          status: IdentityFieldStatus.retrieved,
          value: 'AB123456',
        ),
        expirationDate: const IdentityField(
          label: 'Expiration Date',
          status: IdentityFieldStatus.retrieved,
          value: '2031-05-14',
        ),
        photoStatus: IdentityFieldStatus.retrieved,
        nationality: 'MAR',
        issuingState: 'MAR',
        sex: 'Male (M)',
        accessProtocolUsed: 'PACE (Secure Messaging)',
        passiveAuthSummary: 'Valid (3 DGs hashed; CSCA chain unverified)',
        readAt: DateTime.utc(2026, 12, 24, 13, 10, 0),
      );

      final merged = CnieRecordMerger.mergeAll(
        ocrBundleOverride: ocrBundle,
        nfcResult: nfcResult,
      )!;

      expect(merged.record.source, 'NFC+OCR');
      expect(merged.nfcCryptographicallyVerified, isTrue);

      // Inconsistency on birth_date detected and resolved with NFC value
      expect(merged.inconsistencies.length, 1);
      expect(merged.inconsistencies.first.fieldKey, 'birth_date');
      expect(merged.inconsistencies.first.ocrValue, '1995-05-15');
      expect(merged.inconsistencies.first.nfcValue, '1995-05-14');
      expect(merged.record.birthDate, '1995-05-14');
      expect(
        merged.provenance['birth_date']?.origin,
        FieldOrigin.nfcCryptographicallyVerified,
      );

      // Matching field preserves NFC+OCR verified match provenance
      expect(
        merged.provenance['cin_number']?.origin,
        FieldOrigin.nfcAndOcrMatch,
      );
      expect(
        merged.provenance['cin_number']?.origin.isCryptographicallyVerified,
        isTrue,
      );

      // OCR-only Arabic & birth_place fields stay preserved and explicitly marked as OCR
      expect(merged.record.firstNameAr, 'يوسف');
      expect(merged.provenance['first_name_ar']?.origin, FieldOrigin.ocr);
      expect(
        merged.provenance['first_name_ar']?.origin.isCryptographicallyVerified,
        isFalse,
      );
      expect(merged.record.birthPlaceFr, 'SETTAT');
    });

    test('supports manual user correction with ISO date normalization and null clearing', () {
      final nfc = NfcLabController();
      final controller = CnieScanController(nfcController: nfc);
      controller.updateFieldManually('birth_date', '14/05/1995');
      controller.updateFieldManually('cin_number', 'ab123456');

      expect(controller.activeDocumentRecord.birthDate, '1995-05-14');
      expect(controller.activeDocumentRecord.cinNumber, 'AB123456');
      expect(
        controller.mergedBundle?.provenance['birth_date']?.origin,
        FieldOrigin.manual,
      );

      controller.updateFieldManually('cin_number', '');
      expect(controller.activeDocumentRecord.cinNumber, isNull);
      controller.dispose();
      nfc.dispose();
    });
  });

  group('Moroccan CIN prefix repair, city normalization & MRZ authority', () {
    test(
      'repairs common OCR digit/letter confusions in Moroccan CIN numbers',
      () {
        expect(CnieParserService.repairAndNormalizeCin('8K123456'), 'BK123456');
        expect(CnieParserService.repairAndNormalizeCin('W812345'), 'WB12345');
        expect(CnieParserService.repairAndNormalizeCin('WA12O456'), 'WA120456');
        expect(CnieParserService.repairAndNormalizeCin('JE5I234'), 'JE51234');
        expect(CnieParserService.repairAndNormalizeCin('NE1995'), isNull);
      },
    );

    test('normalizes minor OCR typos on Moroccan cities in French & Arabic without inventing unknown places', () {
      expect(CnieParserService.normalizeMoroccanPlaceFr('5ETTAT'), 'SETTAT');
      expect(
        CnieParserService.normalizeMoroccanPlaceFr('CA5ABLANCA'),
        'CASABLANCA',
      );
      expect(
        CnieParserService.normalizeMoroccanPlaceAr('الدار البىضاء'),
        'الدار البيضاء',
      );
      expect(CnieParserService.normalizeMoroccanPlaceAr('سطا ت'), 'سطات');
      // Unknown small commune is preserved as-is, never replaced with a wrong city
      expect(
        CnieParserService.normalizeMoroccanPlaceFr('OULED SAID'),
        'OULED SAID',
      );
    });

    test(
      'prioritizes check-digit-validated TD1 MRZ over noisy printed front OCR',
      () {
        final validMrz = buildValidMoroccanTd1Mrz(
          docNum: 'AB123456',
          birthYyMmDd: '950514',
          sex: 'M',
          expiryYyMmDd: '310514',
          lastName: 'BENALI',
          firstName: 'YOUSSEF',
        );

        final noisyFront = CardSideScanResult(
          side: CardSide.front,
          originalImagePath: 'f.jpg',
          processedImagePath: 'fp.jpg',
          boundaryDetected: true,
          perspectiveCorrected: true,
          enhancedForOcr: true,
          latinText: '''
ROYAUME DU MAROC
CARTE NATIONALE D'IDENTITE ELECTRONIQUE
YOUSSEF
BENALI
Né le 15.05.1995
à 5ETTAT
Valable jusqu'au 14.05.2031
N° AB123458
CAN 482910
''',
          latinLines: const [],
          latinConfidence: 0.84,
          arabicText: '',
          arabicLines: const [],
          scannedAt: DateTime.utc(2026, 12, 24),
        );

        final back = CardSideScanResult(
          side: CardSide.back,
          originalImagePath: 'b.jpg',
          processedImagePath: 'bp.jpg',
          boundaryDetected: true,
          perspectiveCorrected: true,
          enhancedForOcr: true,
          latinText: validMrz,
          latinLines: const [],
          latinConfidence: 0.96,
          arabicText: '',
          arabicLines: const [],
          scannedAt: DateTime.utc(2026, 12, 24),
        );

        final bundle = CnieParserService.parseFromScans(
          front: noisyFront,
          back: back,
        );
        expect(bundle.mrzCheckDigitsValid, isTrue);
        // Valid MRZ overrides single-digit printed OCR typos on CIN and birth date
        expect(bundle.record.cinNumber, 'AB123456');
        expect(bundle.record.birthDate, '1995-05-14');
        // City typo on front is repaired to canonical Moroccan city
        expect(bundle.record.birthPlaceFr, 'SETTAT');
      },
    );
  });
}
