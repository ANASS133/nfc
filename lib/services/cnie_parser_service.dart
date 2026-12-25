import 'package:annex/models/cnie_ocr_models.dart';
import 'package:eid_icao/eid_icao.dart';

/// Multi-generation Moroccan CNIE (v1 2008–2020 & v2 2020+) OCR parser,
/// ISO 8601 date normalizer, and field validator.
///
/// Strictly avoids inventing missing fields — absent values remain `null`.
class CnieParserService {
  CnieParserService._();

  static final RegExp _cinRegex = RegExp(
    r'\b([A-Z0-9]{1,2})\s?([A-Z0-9]{4,6})\b',
  );
  static final RegExp _strictCinRegex = RegExp(r'^([A-Z]{1,2})(\d{4,6})$');
  static final RegExp _arabicCharsRegex = RegExp(r'[\u0600-\u06FF]');
  static final RegExp _dateTokenRegex = RegExp(
    r'(\d{2}[./\-]\d{2}[./\-]\d{4}|\d{4}[./\-]\d{2}[./\-]\d{2})',
  );

  /// Official Moroccan CNIE / CIN regional issuance prefixes (DGSN / provinces & prefectures).
  static const Set<String> _knownMoroccanCinPrefixes = {
    'A',
    'AA',
    'AB',
    'AD',
    'AE',
    'B',
    'BA',
    'BB',
    'BE',
    'BH',
    'BJ',
    'BK',
    'BL',
    'BM',
    'C',
    'CB',
    'CD',
    'CN',
    'D',
    'DA',
    'DB',
    'DC',
    'DJ',
    'DN',
    'DO',
    'E',
    'EE',
    'EF',
    'F',
    'FA',
    'FB',
    'FC',
    'FD',
    'FE',
    'FG',
    'FH',
    'FJ',
    'FK',
    'FL',
    'G',
    'GA',
    'GB',
    'GC',
    'GD',
    'GE',
    'GF',
    'GG',
    'GH',
    'GI',
    'GJ',
    'GK',
    'GM',
    'GN',
    'GY',
    'H',
    'HA',
    'HH',
    'I',
    'IA',
    'IB',
    'IC',
    'ID',
    'IE',
    'J',
    'JA',
    'JB',
    'JC',
    'JD',
    'JE',
    'JF',
    'JH',
    'JK',
    'JM',
    'JT',
    'JY',
    'JZ',
    'K',
    'KA',
    'KB',
    'L',
    'LA',
    'LB',
    'LC',
    'LE',
    'LF',
    'LG',
    'M',
    'MA',
    'MC',
    'MD',
    'N',
    'O',
    'OD',
    'P',
    'PA',
    'PB',
    'Q',
    'QA',
    'R',
    'S',
    'SA',
    'SB',
    'SH',
    'SJ',
    'SL',
    'T',
    'TA',
    'TK',
    'U',
    'UA',
    'UB',
    'UC',
    'UD',
    'V',
    'VA',
    'VM',
    'W',
    'WA',
    'WB',
    'X',
    'XA',
    'Y',
    'Z',
    'ZG',
    'ZH',
  };

  /// Canonical Moroccan cities & provinces (French -> Arabic) for OCR typo normalization.
  static const Map<String, String> _moroccanCitiesFrToAr = {
    'SETTAT': 'سطات',
    'BERRECHID': 'برشيد',
    'BEN AHMED': 'بن أحمد',
    'EL BROUJ': 'البروج',
    'CASABLANCA': 'الدار البيضاء',
    'MOHAMMEDIA': 'المحمدية',
    'RABAT': 'الرباط',
    'SALE': 'سلا',
    'TEMARA': 'تمارة',
    'SKHIRAT': 'الصخيرات',
    'KENITRA': 'القنيطرة',
    'MARRAKECH': 'مراكش',
    'FES': 'فاس',
    'MEKNES': 'مكناس',
    'TANGER': 'طنجة',
    'TETOUAN': 'تطوان',
    'AGADIR': 'أكادير',
    'INEZGANE': 'إنزكان',
    'AIT MELLOUL': 'أيت ملول',
    'OUJDA': 'وجدة',
    'NADOR': 'الناظور',
    'BERKANE': 'بركان',
    'TAOURIRT': 'تاوريرت',
    'SAFI': 'آسفي',
    'EL JADIDA': 'الجديدة',
    'SIDI BENNOUR': 'سيدي بنور',
    'BENI MELLAL': 'بني ملال',
    'KHOURIBGA': 'خريبكة',
    'FKIH BEN SALAH': 'الفقيه بن صالح',
    'AZILAL': 'أزيلال',
    'KHENIFRA': 'خنيفرة',
    'TAZA': 'تازة',
    'AL HOCEIMA': 'الحسيمة',
    'LARACHE': 'العرائش',
    'CHEFCHAOUEN': 'شفشاون',
    'OUAZZANE': 'وزان',
    'KHEMISSET': 'الخميسات',
    'SIDI KACEM': 'سيدي قاسم',
    'SIDI SLIMANE': 'سيدي سليمان',
    'ERRACHIDIA': 'الرشيدية',
    'OUARZAZATE': 'ورزازات',
    'ZAGORA': 'زاكورة',
    'TINGHIR': 'تنغير',
    'MIDELT': 'ميدلت',
    'TAROUDANT': 'تارودانت',
    'TIZNIT': 'تيزنيت',
    'ESSAOUIRA': 'الصويرة',
    'KALAAT SRAGHNA': 'قلعة السراغنة',
    'YOUSSOUFIA': 'اليوسفية',
    'BEN GUERIR': 'بن جرير',
    'SEFROU': 'صفرو',
    'IFRANE': 'إفران',
    'EL HAJEB': 'الحاجب',
    'BOULEMANE': 'بولمان',
    'GUERCIF': 'جرسيف',
    'GUELMIM': 'كلميم',
    'TATA': 'طاطا',
    'TAN TAN': 'طانطان',
    'LAAYOUNE': 'العيون',
    'DAKHLA': 'الداخلة',
    'SMARA': 'السمارة',
    'BOUJDOUR': 'بوجدور',
  };

  /// Boilerplate French/Latin header words that are never cardholder names.
  static const List<String> _latinHeaderKeywords = [
    'ROYAUME',
    'MAROC',
    'CARTE',
    'NATIONALE',
    'IDENTITE',
    'ELECTRONIQUE',
    'VALABLE',
    'JUSQU',
    'NE LE',
    'NEE LE',
    'DATE',
    'NAISSANCE',
    'LIEU',
    'ADRESSE',
    'FILS DE',
    'FILLE DE',
    'SEXE',
    'ETAT CIVIL',
    'SPECIMEN',
    'CAN',
    'CNIE',
    'CIN',
    'MAR',
    'DGSN',
  ];

  /// Boilerplate Arabic header words that are never cardholder names.
  static const List<String> _arabicBoilerplateKeywords = [
    'المملكة',
    'المغربية',
    'البطاقة',
    'الوطنية',
    'للتعريف',
    'الإلكترونية',
    'الالكترونية',
    'صالحة',
    'إلى غاية',
    'الى غاية',
    'تاريخ',
    'الازدياد',
    'مكان',
    'العنوان',
    'الجنس',
    'الحالة',
    'المدنية',
    'رقم',
    'نموذج',
  ];

  /// Parses front and/or back OCR scan results into a validated `CnieExtractionBundle`.
  static CnieExtractionBundle parseFromScans({
    CardSideScanResult? front,
    CardSideScanResult? back,
  }) {
    final frontLatinLines = _cleanLines(front?.latinLines, front?.latinText);
    final backLatinLines = _cleanLines(back?.latinLines, back?.latinText);
    final frontArabicLines = _cleanLines(front?.arabicLines, front?.arabicText);
    final backArabicLines = _cleanLines(back?.arabicLines, back?.arabicText);

    final allLatinLines = [...frontLatinLines, ...backLatinLines];
    final allArabicLines = [...frontArabicLines, ...backArabicLines];

    // 1. Extract & validate TD1 MRZ if present (typically CNIE v2 back).
    final mrzExtraction =
        _extractTd1Mrz(backLatinLines) ?? _extractTd1Mrz(frontLatinLines);

    // 2. Determine CNIE generation (v2 if MRZ or CAN present; v1 if filiation/address on back).
    final detectedCan = _extractCan(frontLatinLines);
    final hasV1BackMarkers = backLatinLines.any((l) {
      final norm = _normalizeLatin(l);
      return norm.contains('FILS DE') ||
          norm.contains('FILLE DE') ||
          norm.contains('ADRESSE');
    });
    final generation = (mrzExtraction != null || detectedCan != null)
        ? CnieCardGeneration.v2
        : hasV1BackMarkers
        ? CnieCardGeneration.v1
        : CnieCardGeneration.unknown;

    // 3. Extract French/Latin fields from front & back.
    // When TD1 MRZ check digits are cryptographically valid, MRZ is authoritative
    // for CIN, birth/expiry dates, Latin names, gender, and nationality.
    final mrzValid = mrzExtraction?.parsed.isValid == true;
    final frontCin = _extractCinNumber(frontLatinLines);
    final backCin = _extractCinNumber(backLatinLines);
    final mrzCin = _extractCinFromMrz(mrzExtraction?.parsed);
    final cinNumber = mrzValid
        ? (mrzCin ?? frontCin ?? backCin)
        : (frontCin ?? mrzCin ?? backCin);

    final labeledDates = _extractDates(allLatinLines, allArabicLines);
    final mrzBirthDate = _formatPartialDate(mrzExtraction?.parsed.birthDate);
    final mrzExpiryDate = _formatDateTime(mrzExtraction?.parsed.expiryDate);
    final birthDate = mrzValid
        ? (mrzBirthDate ?? labeledDates.birthDate)
        : (labeledDates.birthDate ?? mrzBirthDate);
    final expiryDate = mrzValid
        ? (mrzExpiryDate ?? labeledDates.expiryDate)
        : (labeledDates.expiryDate ?? mrzExpiryDate);

    final birthPlaceFr = normalizeMoroccanPlaceFr(
      _extractBirthPlaceFr(frontLatinLines),
    );
    final birthPlaceAr = normalizeMoroccanPlaceAr(
      _extractBirthPlaceAr(frontArabicLines),
    );

    final latinNames = _extractLatinNames(frontLatinLines);
    final mrzFirstName = _nonEmpty(mrzExtraction?.parsed.firstNames);
    final mrzLastName = _nonEmpty(mrzExtraction?.parsed.lastName);
    final firstNameFr = mrzValid
        ? (mrzFirstName ?? latinNames.firstName)
        : (mrzFirstName ?? latinNames.firstName);
    final lastNameFr = mrzValid
        ? (mrzLastName ?? latinNames.lastName)
        : (mrzLastName ?? latinNames.lastName);

    final arabicNames = _extractArabicNames(frontArabicLines);
    final firstNameAr = arabicNames.firstName;
    final lastNameAr = arabicNames.lastName;

    final parentageFr = _extractParentageFr(backLatinLines);
    final parentageAr = _extractParentageAr(backArabicLines);
    final fatherName = parentageFr.father ?? parentageAr.father;
    final motherName = parentageFr.mother ?? parentageAr.mother;

    final address =
        _extractAddressFr(backLatinLines) ?? _extractAddressAr(backArabicLines);

    final gender =
        _sexFromMrz(mrzExtraction?.parsed.sex) ??
        _extractGender(
          allLatinLines,
          allArabicLines,
          parentageFr.inferredGender,
        );

    final nationality =
        _nonEmpty(mrzExtraction?.parsed.nationality) ??
        _extractNationality(allLatinLines, allArabicLines);

    final scannedAt = (back?.scannedAt ?? front?.scannedAt ?? DateTime.now())
        .toUtc()
        .toIso8601String();

    final record = CnieDocumentRecord(
      documentType: 'CNIE',
      country: 'MAR',
      cinNumber: cinNumber,
      firstNameFr: firstNameFr,
      lastNameFr: lastNameFr,
      firstNameAr: firstNameAr,
      lastNameAr: lastNameAr,
      birthDate: birthDate,
      birthPlaceFr: birthPlaceFr,
      birthPlaceAr: birthPlaceAr,
      expiryDate: expiryDate,
      nationality: nationality,
      gender: gender,
      address: address,
      fatherName: fatherName,
      motherName: motherName,
      mrz: mrzExtraction?.canonicalText,
      source: 'OCR',
      scannedAt: scannedAt,
    );

    final latinConf = _averageConfidence([
      front?.latinConfidence,
      back?.latinConfidence,
    ]);
    final arabicConf = _averageConfidence([
      front?.arabicConfidence,
      back?.arabicConfidence,
    ]);
    final overallConf = _averageConfidence([
      front?.combinedConfidence,
      back?.combinedConfidence,
    ]);

    final provenance = <String, FieldProvenance>{};
    void tag(String key, double? conf, {String? detail}) {
      if (record.valueForKey(key) != null) {
        provenance[key] = FieldProvenance(
          origin: FieldOrigin.ocr,
          confidence: conf,
          detail: detail,
        );
      }
    }

    tag('cin_number', latinConf);
    tag('first_name_fr', latinConf);
    tag('last_name_fr', latinConf);
    tag('first_name_ar', arabicConf);
    tag('last_name_ar', arabicConf);
    tag('birth_date', latinConf);
    tag('birth_place_fr', latinConf);
    tag('birth_place_ar', arabicConf);
    tag('expiry_date', latinConf);
    tag('nationality', latinConf);
    tag('gender', latinConf);
    tag(
      'address',
      address != null && _arabicCharsRegex.hasMatch(address)
          ? arabicConf
          : latinConf,
    );
    tag(
      'father_name',
      fatherName != null && _arabicCharsRegex.hasMatch(fatherName)
          ? arabicConf
          : latinConf,
    );
    tag(
      'mother_name',
      motherName != null && _arabicCharsRegex.hasMatch(motherName)
          ? arabicConf
          : latinConf,
    );
    tag(
      'mrz',
      latinConf,
      detail: mrzExtraction == null
          ? null
          : mrzExtraction.parsed.isValid
          ? 'TD1 check digits valid'
          : 'Check digit warning: ${mrzExtraction.parsed.invalidFields.map((f) => f.name).join(', ')}',
    );

    final issues = validateRecord(
      record,
      mrzCheckDigitsValid: mrzExtraction?.parsed.isValid,
    );

    return CnieExtractionBundle(
      record: record,
      generation: generation,
      provenance: Map.unmodifiable(provenance),
      validationIssues: issues,
      overallOcrConfidence: overallConf,
      detectedCan: detectedCan,
      mrzCheckDigitsValid: mrzExtraction?.parsed.isValid,
    );
  }

  /// Normalizes common Moroccan/European date strings (`DD.MM.YYYY`, `DD/MM/YYYY`,
  /// `YYYY-MM-DD`, Arabic-Indic digits) into ISO 8601 (`YYYY-MM-DD`), or `null` if invalid.
  static String? normalizeDateToIso(String? raw) {
    if (raw == null) return null;
    final ascii = _convertArabicDigits(raw).trim();
    if (ascii.isEmpty) return null;

    // YYYY-MM-DD / YYYY/MM/DD / YYYY.MM.DD
    final ymd = RegExp(r'^(\d{4})[./\-\s](\d{1,2})[./\-\s](\d{1,2})$')
        .firstMatch(ascii);
    if (ymd != null) {
      return _buildValidatedIsoDate(
        int.parse(ymd.group(1)!),
        int.parse(ymd.group(2)!),
        int.parse(ymd.group(3)!),
      );
    }

    // DD.MM.YYYY / DD/MM/YYYY / DD-MM-YYYY
    final dmy = RegExp(r'^(\d{1,2})[./\-\s](\d{1,2})[./\-\s](\d{4})$')
        .firstMatch(ascii);
    if (dmy != null) {
      return _buildValidatedIsoDate(
        int.parse(dmy.group(3)!),
        int.parse(dmy.group(2)!),
        int.parse(dmy.group(1)!),
      );
    }

    return null;
  }

  /// Validates all populated fields in a `CnieDocumentRecord` without inventing missing data.
  static List<ValidationIssue> validateRecord(
    CnieDocumentRecord record, {
    bool? mrzCheckDigitsValid,
  }) {
    final issues = <ValidationIssue>[];

    if (record.cinNumber != null) {
      final cin = record.cinNumber!.toUpperCase().replaceAll(
        RegExp(r'\s+'),
        '',
      );
      if (!RegExp(r'^[A-Z]{1,2}\d{4,6}$').hasMatch(cin)) {
        issues.add(
          ValidationIssue(
            fieldKey: 'cin_number',
            message:
                'CIN "$cin" does not match standard Moroccan format (1–2 letters + 4–6 digits).',
          ),
        );
      }
    }

    final dob = _tryParseIsoDate(record.birthDate);
    if (record.birthDate != null && dob == null) {
      issues.add(
        ValidationIssue(
          fieldKey: 'birth_date',
          message: 'Birth date must use ISO 8601 format (YYYY-MM-DD).',
          isError: true,
        ),
      );
    } else if (dob != null && dob.isAfter(DateTime.now().toUtc())) {
      issues.add(
        const ValidationIssue(
          fieldKey: 'birth_date',
          message: 'Birth date is in the future.',
          isError: true,
        ),
      );
    }

    final exp = _tryParseIsoDate(record.expiryDate);
    if (record.expiryDate != null && exp == null) {
      issues.add(
        ValidationIssue(
          fieldKey: 'expiry_date',
          message: 'Expiry date must use ISO 8601 format (YYYY-MM-DD).',
          isError: true,
        ),
      );
    } else if (dob != null && exp != null && !exp.isAfter(dob)) {
      issues.add(
        const ValidationIssue(
          fieldKey: 'expiry_date',
          message: 'Expiry date must be after birth date.',
          isError: true,
        ),
      );
    }

    if (record.gender != null && record.gender != 'M' && record.gender != 'F') {
      issues.add(
        ValidationIssue(
          fieldKey: 'gender',
          message: 'Gender should be "M" or "F" (found "${record.gender}").',
        ),
      );
    }

    if (record.firstNameAr != null &&
        !_arabicCharsRegex.hasMatch(record.firstNameAr!)) {
      issues.add(
        const ValidationIssue(
          fieldKey: 'first_name_ar',
          message:
              'Arabic first name does not contain Arabic script characters.',
        ),
      );
    }

    if (record.lastNameAr != null &&
        !_arabicCharsRegex.hasMatch(record.lastNameAr!)) {
      issues.add(
        const ValidationIssue(
          fieldKey: 'last_name_ar',
          message:
              'Arabic last name does not contain Arabic script characters.',
        ),
      );
    }

    if (record.mrz != null) {
      try {
        final parsed = IcaoMrz.parse(record.mrz!);
        if (!parsed.isValid) {
          issues.add(
            ValidationIssue(
              fieldKey: 'mrz',
              message:
                  'MRZ check digit mismatch on: ${parsed.invalidFields.map((f) => f.name).join(', ')}. Review manually.',
            ),
          );
        }
      } on FormatException {
        issues.add(
          const ValidationIssue(
            fieldKey: 'mrz',
            message:
                'Extracted MRZ does not conform to ICAO TD1/TD2/TD3 layout.',
          ),
        );
      }
    } else if (mrzCheckDigitsValid == false) {
      issues.add(
        const ValidationIssue(
          fieldKey: 'mrz',
          message: 'MRZ check digit verification failed.',
        ),
      );
    }

    return List.unmodifiable(issues);
  }

  static List<String> _cleanLines(
    List<OcrLineObservation>? observations,
    String? rawText,
  ) {
    if (observations != null && observations.isNotEmpty) {
      return observations
          .map((o) => o.text.trim())
          .where((t) => t.isNotEmpty)
          .toList(growable: false);
    }
    if (rawText == null || rawText.trim().isEmpty) return const [];
    return rawText
        .split(RegExp(r'\r?\n'))
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty)
        .toList(growable: false);
  }

  static _MrzExtraction? _extractTd1Mrz(List<String> lines) {
    if (lines.length < 3) return null;

    final cleaned = lines
        .map(_sanitizeMrzLineCandidate)
        .toList(growable: false);
    for (var i = 0; i <= cleaned.length - 3; i++) {
      final l1 = cleaned[i];
      if (!RegExp(r'^[IAC][A-Z0-9<]MAR').hasMatch(l1) &&
          !(l1.length >= 26 && l1.contains('<<') && l1.startsWith('I'))) {
        continue;
      }
      final l2 = _repairTd1Line2(cleaned[i + 1]);
      final l3 = _repairTd1Line3(cleaned[i + 2]);
      if (l1.length < 24 || l2.length < 24 || l3.length < 10) continue;

      final candidate = '${_fit30(l1)}\n${_fit30(l2)}\n${_fit30(l3)}';
      try {
        final parsed = IcaoMrz.parse(candidate);
        if (parsed.format == IcaoMrzFormat.td1) {
          return _MrzExtraction(parsed: parsed, canonicalText: parsed.text);
        }
      } on FormatException {
        continue;
      }
    }
    return null;
  }

  static String _sanitizeMrzLineCandidate(String raw) {
    return raw
        .toUpperCase()
        .replaceAll('«', '<<')
        .replaceAll('‹', '<')
        .replaceAll('>', '<')
        .replaceAll(' ', '')
        .replaceAll(RegExp(r'[^A-Z0-9<]'), '');
  }

  static String _repairTd1Line2(String line) {
    if (line.length < 15) return line;
    final chars = line.split('');
    String digitFix(String c) => switch (c) {
      'O' || 'Q' || 'D' => '0',
      'I' || 'L' => '1',
      'Z' => '2',
      'S' => '5',
      'G' => '6',
      'B' => '8',
      _ => c,
    };
    // Birth date YYMMDD + check (0..6) and expiry date YYMMDD + check (8..14)
    for (var i = 0; i <= 6 && i < chars.length; i++) {
      chars[i] = digitFix(chars[i]);
    }
    for (var i = 8; i <= 14 && i < chars.length; i++) {
      chars[i] = digitFix(chars[i]);
    }
    if (chars.length >= 30) {
      chars[29] = digitFix(chars[29]);
    }
    return chars.join();
  }

  static String _repairTd1Line3(String line) {
    return line
        .replaceAll('0', 'O')
        .replaceAll('1', 'I')
        .replaceAll('5', 'S')
        .replaceAll('8', 'B');
  }

  static String _fit30(String line) {
    if (line.length == 30) return line;
    if (line.length < 30) return line.padRight(30, '<');
    return line.substring(0, 30);
  }

  /// Repairs common OCR digit/letter confusions in a Moroccan CIN token
  /// (e.g., `8K123456` -> `BK123456`, `WA12O456` -> `WA120456`, `W812345` -> `WB12345`)
  /// and validates against official Moroccan regional prefixes.
  static String? repairAndNormalizeCin(
    String raw, {
    bool requireKnownPrefix = false,
  }) {
    final compact = _convertArabicDigits(raw)
        .toUpperCase()
        .replaceAll(RegExp(r'[^A-Z0-9]'), '');
    if (compact.length < 5 || compact.length > 8) return null;

    // Try 2-letter prefix first if total length allows (6..8), then 1-letter prefix (5..7).
    for (final prefixLen in const [2, 1]) {
      final digitsLen = compact.length - prefixLen;
      if (digitsLen < 4 || digitsLen > 6) continue;

      final rawPrefix = compact.substring(0, prefixLen);
      final rawDigits = compact.substring(prefixLen);

      final fixedPrefix = _repairPrefixToLetters(rawPrefix);
      final fixedDigits = _repairSuffixToDigits(rawDigits);
      if (fixedPrefix == null || fixedDigits == null) continue;

      if (fixedPrefix == 'NE' ||
          fixedPrefix == 'LE' ||
          fixedPrefix == 'DE' ||
          fixedPrefix == 'AU' ||
          fixedPrefix == 'DU' ||
          fixedPrefix == 'ET' ||
          fixedPrefix == 'EN' ||
          fixedPrefix == 'NO') {
        continue;
      }

      if (_knownMoroccanCinPrefixes.contains(fixedPrefix)) {
        return '$fixedPrefix$fixedDigits';
      }
      if (!requireKnownPrefix &&
          _strictCinRegex.hasMatch('$rawPrefix$rawDigits')) {
        return '$rawPrefix$rawDigits';
      }
    }
    return null;
  }

  static String? _repairPrefixToLetters(String raw) {
    final sb = StringBuffer();
    for (var i = 0; i < raw.length; i++) {
      final ch = raw[i];
      final fixed = switch (ch) {
        '0' => 'O',
        '1' => 'I',
        '5' => 'S',
        '8' => 'B',
        '2' => 'Z',
        '6' => 'G',
        _ => ch,
      };
      if (!RegExp(r'^[A-Z]$').hasMatch(fixed)) return null;
      sb.write(fixed);
    }
    return sb.toString();
  }

  static String? _repairSuffixToDigits(String raw) {
    final sb = StringBuffer();
    for (var i = 0; i < raw.length; i++) {
      final ch = raw[i];
      final fixed = switch (ch) {
        'O' || 'Q' || 'D' => '0',
        'I' || 'L' => '1',
        'Z' => '2',
        'S' => '5',
        'G' => '6',
        'B' => '8',
        _ => ch,
      };
      if (!RegExp(r'^\d$').hasMatch(fixed)) return null;
      sb.write(fixed);
    }
    return sb.toString();
  }

  /// Normalizes minor OCR typos on known Moroccan city/province names in French
  /// without ever inventing a city for unrelated or empty input.
  static String? normalizeMoroccanPlaceFr(String? raw) {
    if (raw == null) return null;
    final norm = _normalizeLatin(raw)
        .replaceAll('0', 'O')
        .replaceAll('1', 'I')
        .replaceAll('5', 'S')
        .replaceAll('7', 'T')
        .replaceAll('8', 'B')
        .replaceAll(RegExp(r'[^A-Z\s\-]'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    if (norm.length < 2) return null;
    if (_moroccanCitiesFrToAr.containsKey(norm)) return norm;

    String? bestCity;
    var bestDist = 999;
    for (final city in _moroccanCitiesFrToAr.keys) {
      if ((city.length - norm.length).abs() > 2) continue;
      final d = _levenshtein(norm, city);
      final maxAllowed = city.length >= 7 ? 2 : 1;
      if (d <= maxAllowed && d < bestDist) {
        bestDist = d;
        bestCity = city;
      }
    }
    return bestCity ?? raw.trim();
  }

  /// Normalizes Arabic OCR noise & minor typos on known Moroccan cities/provinces.
  static String? normalizeMoroccanPlaceAr(String? raw) {
    if (raw == null) return null;
    final cleaned = _cleanArabicText(raw);
    if (cleaned == null) return null;

    final compactKey = _foldArabicForMatch(cleaned);
    for (final arCity in _moroccanCitiesFrToAr.values) {
      if (_foldArabicForMatch(arCity) == compactKey) return arCity;
    }

    String? bestCity;
    var bestDist = 999;
    for (final arCity in _moroccanCitiesFrToAr.values) {
      final cityKey = _foldArabicForMatch(arCity);
      if ((cityKey.length - compactKey.length).abs() > 2) continue;
      final d = _levenshtein(compactKey, cityKey);
      final maxAllowed = cityKey.length >= 6 ? 2 : 1;
      if (d <= maxAllowed && d < bestDist) {
        bestDist = d;
        bestCity = arCity;
      }
    }
    return bestCity ?? cleaned;
  }

  static String _foldArabicForMatch(String input) => input
      .replaceAll('أ', 'ا')
      .replaceAll('إ', 'ا')
      .replaceAll('آ', 'ا')
      .replaceAll('ى', 'ي')
      .replaceAll('ة', 'ه')
      .replaceAll(RegExp(r'\s+'), '');

  static int _levenshtein(String a, String b) {
    if (a == b) return 0;
    if (a.isEmpty) return b.length;
    if (b.isEmpty) return a.length;
    final prev = List<int>.generate(b.length + 1, (i) => i);
    final curr = List<int>.filled(b.length + 1, 0);
    for (var i = 1; i <= a.length; i++) {
      curr[0] = i;
      for (var j = 1; j <= b.length; j++) {
        final cost = a.codeUnitAt(i - 1) == b.codeUnitAt(j - 1) ? 0 : 1;
        final del = prev[j] + 1;
        final ins = curr[j - 1] + 1;
        final sub = prev[j - 1] + cost;
        curr[j] = del < ins ? (del < sub ? del : sub) : (ins < sub ? ins : sub);
      }
      for (var j = 0; j <= b.length; j++) {
        prev[j] = curr[j];
      }
    }
    return prev[b.length];
  }

  /// Extracts a Moroccan national identity number (`cin_number`, e.g. `AB123456`)
  /// from TD1 MRZ optional data / DG11 personal number.
  ///
  /// Strictly avoids returning the separate MRZ card/document serial number (`document_number`).
  static String? extractMoroccanCinFromMrz({
    String? optionalData1,
    String? optionalData2,
    String? personalNumber,
    String? rawMrzText,
  }) {
    final candidates = <String>[
      ?personalNumber,
      ?optionalData1,
      ?optionalData2,
    ];

    if (rawMrzText != null && rawMrzText.trim().isNotEmpty) {
      final lines = rawMrzText
          .split(RegExp(r'\r?\n'))
          .map((l) => l.trim().toUpperCase())
          .where((l) => l.isNotEmpty)
          .toList();
      if (lines.isNotEmpty && lines[0].length >= 16) {
        candidates.add(lines[0].substring(15));
      }
      if (lines.length >= 2 && lines[1].length >= 29) {
        candidates.add(lines[1].substring(18, 29));
      }
    }

    for (final raw in candidates) {
      final cleaned = raw.toUpperCase().replaceAll('<', ' ').trim();
      if (cleaned.isEmpty) continue;
      for (final token in cleaned.split(RegExp(r'\s+'))) {
        final compact = token.replaceAll(RegExp(r'[^A-Z0-9]'), '');
        if (_strictCinRegex.hasMatch(compact)) {
          return compact;
        }
        final repaired = repairAndNormalizeCin(compact);
        if (repaired != null) {
          return repaired;
        }
      }
    }
    return null;
  }

  static String? _extractCinFromMrz(IcaoMrz? mrz) {
    if (mrz == null) return null;
    final candidates = [
      mrz.documentNumber,
      mrz.optionalData,
      mrz.optionalData2,
    ];
    for (final raw in candidates) {
      final repaired = repairAndNormalizeCin(raw);
      if (repaired != null) return repaired;
    }
    return _nonEmpty(mrz.documentNumber);
  }

  static String? _extractCinNumber(List<String> lines) {
    // First pass: look on lines explicitly labeled with N°, CIN, CNIE.
    for (final line in lines) {
      final norm = _normalizeLatin(line);
      if (norm.contains('N°') ||
          norm.contains('NO ') ||
          norm.contains('CIN') ||
          norm.contains('CNIE')) {
        final match = _findCinInLine(norm, allowFuzzyRepair: true);
        if (match != null) return match;
      }
    }
    // Second pass: scan non-MRZ lines for standalone Moroccan CIN pattern.
    for (final line in lines) {
      if (line.contains('<<')) continue;
      final norm = _normalizeLatin(line);
      if (norm.contains('ROYAUME') || norm.contains('CARTE')) continue;
      final match = _findCinInLine(norm, allowFuzzyRepair: false);
      if (match != null) return match;
    }
    // Third pass: fuzzy repair on unlabeled lines requiring a known Moroccan prefix.
    for (final line in lines) {
      if (line.contains('<<')) continue;
      final norm = _normalizeLatin(line);
      if (norm.contains('ROYAUME') || norm.contains('CARTE')) continue;
      final match = _findCinInLine(norm, allowFuzzyRepair: true);
      if (match != null) return match;
    }
    return null;
  }

  static String? _findCinInLine(
    String normalizedLine, {
    required bool allowFuzzyRepair,
  }) {
    for (final match in _cinRegex.allMatches(normalizedLine)) {
      final token = '${match.group(1)!}${match.group(2)!}';
      if (!allowFuzzyRepair) {
        if (!_strictCinRegex.hasMatch(token)) continue;
      } else {
        // Require at least 3 actual digits so plain words like "MAROCAINE" never match.
        final digitCount = RegExp(r'\d').allMatches(token).length;
        if (digitCount < 3) continue;
      }
      final repaired = repairAndNormalizeCin(
        token,
        requireKnownPrefix: allowFuzzyRepair,
      );
      if (repaired != null) return repaired;
    }
    return null;
  }

  static String? _extractCan(List<String> frontLatinLines) {
    for (final line in frontLatinLines) {
      final ascii = _convertArabicDigits(line).toUpperCase();
      final labeled = RegExp(r'CAN\s*[:#\-]?\s*(\d{6})\b').firstMatch(ascii);
      if (labeled != null) return labeled.group(1);
    }
    for (final line in frontLatinLines) {
      final ascii = _convertArabicDigits(line).trim();
      if (RegExp(r'^\d{6}$').hasMatch(ascii)) {
        return ascii;
      }
    }
    return null;
  }

  static ({String? birthDate, String? expiryDate}) _extractDates(
    List<String> latinLines,
    List<String> arabicLines,
  ) {
    String? birthDate;
    String? expiryDate;
    final unlabeledDates = <String>[];

    for (var i = 0; i < latinLines.length; i++) {
      final line = latinLines[i];
      if (line.contains('<<')) continue;
      final norm = _normalizeLatin(line);
      final dateMatch = _dateTokenRegex.firstMatch(_convertArabicDigits(line));
      final iso = dateMatch == null
          ? null
          : normalizeDateToIso(dateMatch.group(1));

      if (norm.contains('NE LE') ||
          norm.contains('NEE LE') ||
          norm.contains('NE(E) LE') ||
          norm.contains('NAISSANCE')) {
        if (iso != null) {
          birthDate ??= iso;
        } else if (i + 1 < latinLines.length) {
          final nextMatch = _dateTokenRegex.firstMatch(
            _convertArabicDigits(latinLines[i + 1]),
          );
          if (nextMatch != null) {
            birthDate ??= normalizeDateToIso(nextMatch.group(1));
          }
        }
      } else if (norm.contains('VALABLE') ||
          norm.contains('JUSQU') ||
          norm.contains('EXPIR')) {
        if (iso != null) {
          expiryDate ??= iso;
        } else if (i + 1 < latinLines.length) {
          final nextMatch = _dateTokenRegex.firstMatch(
            _convertArabicDigits(latinLines[i + 1]),
          );
          if (nextMatch != null) {
            expiryDate ??= normalizeDateToIso(nextMatch.group(1));
          }
        }
      } else if (iso != null) {
        unlabeledDates.add(iso);
      }
    }

    for (final line in arabicLines) {
      final ascii = _convertArabicDigits(line);
      final match = _dateTokenRegex.firstMatch(ascii);
      if (match == null) continue;
      final iso = normalizeDateToIso(match.group(1));
      if (iso == null) continue;
      if (line.contains('ازدياد') || line.contains('ميلاد')) {
        birthDate ??= iso;
      } else if (line.contains('صالحة') || line.contains('غاية')) {
        expiryDate ??= iso;
      } else {
        unlabeledDates.add(iso);
      }
    }

    // If two distinct unlabeled dates were found and neither was labeled,
    // the older date is birth date and the newer date is expiry date.
    if (birthDate == null && expiryDate == null) {
      final unique = unlabeledDates.toSet().toList()..sort();
      if (unique.length >= 2) {
        birthDate = unique.first;
        expiryDate = unique.last;
      }
    } else if (birthDate != null && expiryDate == null) {
      final later =
          unlabeledDates.where((d) => d.compareTo(birthDate!) > 0).toList()
            ..sort();
      if (later.isNotEmpty) expiryDate = later.last;
    } else if (expiryDate != null && birthDate == null) {
      final earlier =
          unlabeledDates.where((d) => d.compareTo(expiryDate!) < 0).toList()
            ..sort();
      if (earlier.isNotEmpty) birthDate = earlier.first;
    }

    return (birthDate: birthDate, expiryDate: expiryDate);
  }

  static String? _extractBirthPlaceFr(List<String> frontLatinLines) {
    for (var i = 0; i < frontLatinLines.length; i++) {
      final raw = frontLatinLines[i];
      final norm = _normalizeLatin(raw);
      final inlineMatch = RegExp(
        r'(?:NE\(?E\)?\s+LE\s+\S+\s+A|LIEU\s+DE\s+NAISSANCE\s*:?|^\s*A)\s+([A-Z0-9][A-Z0-9\s\-]{2,})$',
      ).firstMatch(norm);
      if (inlineMatch != null) {
        final place = normalizeMoroccanPlaceFr(inlineMatch.group(1)!);
        if (place != null && !_isLatinHeader(place)) return place;
      }
      if ((norm.contains('NE LE') ||
              norm.contains('NEE LE') ||
              norm.contains('NE(E) LE')) &&
          i + 1 < frontLatinLines.length) {
        final nextNorm = _normalizeLatin(frontLatinLines[i + 1]);
        final nextMatch = RegExp(r'^A\s+([A-Z0-9][A-Z0-9\s\-]{2,})$')
            .firstMatch(nextNorm);
        if (nextMatch != null) {
          final place = normalizeMoroccanPlaceFr(nextMatch.group(1)!);
          if (place != null && !_isLatinHeader(place)) return place;
        }
      }
    }
    return null;
  }

  static String? _extractBirthPlaceAr(List<String> frontArabicLines) {
    for (final line in frontArabicLines) {
      final match = RegExp(
        r'(?:مكان\s+الازدياد\s*:?|بـ\s*|ب\s+)([\u0600-\u06FF\s]{2,})',
      ).firstMatch(line);
      if (match != null) {
        final candidate = _cleanArabicText(match.group(1)!);
        if (candidate != null && !_isArabicBoilerplate(candidate)) {
          return candidate;
        }
      }
    }
    return null;
  }

  static ({String? firstName, String? lastName}) _extractLatinNames(
    List<String> frontLatinLines,
  ) {
    String? labeledFirst;
    String? labeledLast;

    for (var i = 0; i < frontLatinLines.length; i++) {
      final norm = _normalizeLatin(frontLatinLines[i]);
      final firstMatch = RegExp(r'^PRENOMS?\s*:?\s*(.*)$').firstMatch(norm);
      if (firstMatch != null) {
        final val = _cleanLatinName(firstMatch.group(1)!);
        if (val != null) {
          labeledFirst = val;
        } else if (i + 1 < frontLatinLines.length) {
          labeledFirst = _cleanLatinName(
            _normalizeLatin(frontLatinLines[i + 1]),
          );
        }
      }
      final lastMatch = RegExp(r'^NOM\s*:?\s*(.*)$').firstMatch(norm);
      if (lastMatch != null) {
        final val = _cleanLatinName(lastMatch.group(1)!);
        if (val != null) {
          labeledLast = val;
        } else if (i + 1 < frontLatinLines.length) {
          labeledLast = _cleanLatinName(
            _normalizeLatin(frontLatinLines[i + 1]),
          );
        }
      }
    }

    if (labeledFirst != null || labeledLast != null) {
      return (firstName: labeledFirst, lastName: labeledLast);
    }

    // Positional extraction for Moroccan CNIE v1/v2 front layout:
    // Name lines appear as clean Latin uppercase lines before "Né(e) le".
    final candidates = <String>[];
    for (final line in frontLatinLines) {
      final norm = _normalizeLatin(line);
      if (norm.contains('NE LE') ||
          norm.contains('NEE LE') ||
          norm.contains('NE(E) LE') ||
          norm.contains('VALABLE')) {
        break;
      }
      if (_isLatinHeader(norm)) continue;
      if (RegExp(r'\d').hasMatch(norm)) continue;
      final cleaned = _cleanLatinName(norm);
      if (cleaned != null && cleaned.length >= 2) {
        candidates.add(cleaned);
      }
    }

    if (candidates.length >= 2) {
      return (firstName: candidates[0], lastName: candidates[1]);
    }
    if (candidates.length == 1) {
      return (firstName: null, lastName: candidates[0]);
    }
    return (firstName: null, lastName: null);
  }

  static ({String? firstName, String? lastName}) _extractArabicNames(
    List<String> frontArabicLines,
  ) {
    String? labeledFirst;
    String? labeledLast;

    for (var i = 0; i < frontArabicLines.length; i++) {
      final line = frontArabicLines[i];
      if (line.contains('الاسم الشخصي')) {
        final after = _cleanArabicText(line.replaceFirst('الاسم الشخصي', ''));
        labeledFirst =
            after ??
            (i + 1 < frontArabicLines.length
                ? _cleanArabicText(frontArabicLines[i + 1])
                : null);
      } else if (line.contains('الاسم العائلي')) {
        final after = _cleanArabicText(line.replaceFirst('الاسم العائلي', ''));
        labeledLast =
            after ??
            (i + 1 < frontArabicLines.length
                ? _cleanArabicText(frontArabicLines[i + 1])
                : null);
      }
    }

    if (labeledFirst != null || labeledLast != null) {
      return (firstName: labeledFirst, lastName: labeledLast);
    }

    final candidates = <String>[];
    for (final line in frontArabicLines) {
      if (line.contains('ازدياد') || line.contains('صالحة')) break;
      final cleaned = _cleanArabicText(line);
      if (cleaned == null || cleaned.length < 2) continue;
      if (_isArabicBoilerplate(cleaned)) continue;
      if (cleaned.startsWith('بـ') || cleaned.startsWith('ب ')) continue;
      candidates.add(cleaned);
    }

    if (candidates.length >= 2) {
      return (firstName: candidates[0], lastName: candidates[1]);
    }
    if (candidates.length == 1) {
      return (firstName: null, lastName: candidates[0]);
    }
    return (firstName: null, lastName: null);
  }

  static ({String? father, String? mother, String? inferredGender})
  _extractParentageFr(List<String> backLatinLines) {
    String? father;
    String? mother;
    String? inferredGender;

    for (var i = 0; i < backLatinLines.length; i++) {
      final norm = _normalizeLatin(backLatinLines[i]);
      final filsMatch = RegExp(r'\b(FILS|FILLE)\s+DE\s+(.+)').firstMatch(norm);
      if (filsMatch != null) {
        inferredGender = filsMatch.group(1) == 'FILS' ? 'M' : 'F';
        final remainder = filsMatch.group(2)!;
        final split = remainder.split(RegExp(r'\s+ET\s+DE\s+'));
        father = _cleanLatinName(split.first);
        if (split.length > 1) {
          mother = _cleanLatinName(split[1]);
        }
      }
      if (mother == null) {
        final etDeMatch = RegExp(r'^ET\s+DE\s+(.+)$').firstMatch(norm);
        if (etDeMatch != null) {
          mother = _cleanLatinName(etDeMatch.group(1)!);
        }
      }
    }

    return (father: father, mother: mother, inferredGender: inferredGender);
  }

  static ({String? father, String? mother}) _extractParentageAr(
    List<String> backArabicLines,
  ) {
    String? father;
    String? mother;

    for (final line in backArabicLines) {
      final match = RegExp(
        r'(?:بن|بنت)\s+([\u0600-\u06FF\s]+?)(?:\s+و\s+([\u0600-\u06FF\s]+))?$',
      ).firstMatch(line);
      if (match != null) {
        father ??= _cleanArabicText(match.group(1)!);
        if (match.group(2) != null) {
          mother ??= _cleanArabicText(match.group(2)!);
        }
      }
    }
    return (father: father, mother: mother);
  }

  static String? _extractAddressFr(List<String> backLatinLines) {
    for (var i = 0; i < backLatinLines.length; i++) {
      final norm = _normalizeLatin(backLatinLines[i]);
      final match = RegExp(r'^ADRESSE\s*:?\s*(.*)$').firstMatch(norm);
      if (match == null) continue;
      final parts = <String>[];
      final inline = match.group(1)!.trim();
      if (inline.isNotEmpty) parts.add(inline);
      if (i + 1 < backLatinLines.length) {
        final next = backLatinLines[i + 1].trim();
        final nextNorm = _normalizeLatin(next);
        if (!next.contains('<<') &&
            !nextNorm.startsWith('SEXE') &&
            !nextNorm.startsWith('ETAT CIVIL') &&
            !nextNorm.startsWith('FILS') &&
            !nextNorm.startsWith('FILLE')) {
          parts.add(next);
        }
      }
      final joined = parts.join(' ').trim();
      if (joined.isNotEmpty) return joined;
    }
    return null;
  }

  static String? _extractAddressAr(List<String> backArabicLines) {
    for (var i = 0; i < backArabicLines.length; i++) {
      final line = backArabicLines[i];
      if (!line.contains('العنوان')) continue;
      final after = _cleanArabicText(line.replaceFirst('العنوان', ''));
      if (after != null) return after;
      if (i + 1 < backArabicLines.length) {
        final next = _cleanArabicText(backArabicLines[i + 1]);
        if (next != null && !_isArabicBoilerplate(next)) return next;
      }
    }
    return null;
  }

  static String? _extractGender(
    List<String> latinLines,
    List<String> arabicLines,
    String? parentageGender,
  ) {
    for (final line in latinLines) {
      final norm = _normalizeLatin(line);
      final match = RegExp(r'\bSEXE\s*:?\s*([MF])\b').firstMatch(norm);
      if (match != null) return match.group(1);
    }
    for (final line in arabicLines) {
      if (line.contains('ذكر')) return 'M';
      if (line.contains('أنثى') || line.contains('انثى')) return 'F';
    }
    return parentageGender;
  }

  static String? _extractNationality(
    List<String> latinLines,
    List<String> arabicLines,
  ) {
    for (final line in latinLines) {
      final norm = _normalizeLatin(line);
      if (norm.contains('ROYAUME')) continue;
      if (norm.contains('MAROCAINE') || norm.contains('NATIONALITE MAR')) {
        return 'MAR';
      }
    }
    for (final line in arabicLines) {
      if (line.contains('المملكة')) continue;
      if (line.contains('الجنسية') &&
          (line.contains('مغربية') || line.contains('مغربي'))) {
        return 'MAR';
      }
    }
    return null;
  }

  static String? _sexFromMrz(Sex? sex) => switch (sex) {
    Sex.male => 'M',
    Sex.female => 'F',
    _ => null,
  };

  static bool _isLatinHeader(String normalized) {
    for (final kw in _latinHeaderKeywords) {
      if (normalized == kw || normalized.contains(kw)) return true;
    }
    return false;
  }

  static bool _isArabicBoilerplate(String text) {
    for (final kw in _arabicBoilerplateKeywords) {
      if (text.contains(kw)) return true;
    }
    return false;
  }

  static String? _cleanLatinName(String raw) {
    final cleaned = raw
        .replaceAll(RegExp(r'[^A-Za-zÀ-ÿ\-\s]'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    return cleaned.length < 2 ? null : cleaned;
  }

  static String? _cleanArabicText(String raw) {
    final cleaned = raw
        // Strip Arabic diacritics (harakat) and tatweel elongation noise.
        .replaceAll(RegExp(r'[\u064B-\u065F\u0670\u0640]'), '')
        .replaceAll(RegExp(r'[^\u0600-\u06FF\s]'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    return cleaned.isEmpty ? null : cleaned;
  }

  static String _normalizeLatin(String input) {
    return input
        .toUpperCase()
        .replaceAll('É', 'E')
        .replaceAll('È', 'E')
        .replaceAll('Ê', 'E')
        .replaceAll('Ë', 'E')
        .replaceAll('À', 'A')
        .replaceAll('Â', 'A')
        .replaceAll('Ä', 'A')
        .replaceAll('Î', 'I')
        .replaceAll('Ï', 'I')
        .replaceAll('Ô', 'O')
        .replaceAll('Ö', 'O')
        .replaceAll('Ù', 'U')
        .replaceAll('Û', 'U')
        .replaceAll('Ü', 'U')
        .replaceAll('Ç', 'C')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  static String _convertArabicDigits(String input) {
    const arabicDigits = '٠١٢٣٤٥٦٧٨٩';
    const persianDigits = '۰۱۲۳۴۵۶۷۸۹';
    final buffer = StringBuffer();
    for (final rune in input.runes) {
      final ch = String.fromCharCode(rune);
      final idxAr = arabicDigits.indexOf(ch);
      if (idxAr >= 0) {
        buffer.write(idxAr);
        continue;
      }
      final idxFa = persianDigits.indexOf(ch);
      if (idxFa >= 0) {
        buffer.write(idxFa);
        continue;
      }
      buffer.write(ch);
    }
    return buffer.toString();
  }

  static String? _buildValidatedIsoDate(int year, int month, int day) {
    if (year < 1900 ||
        year > 2150 ||
        month < 1 ||
        month > 12 ||
        day < 1 ||
        day > 31) {
      return null;
    }
    final dt = DateTime.utc(year, month, day);
    if (dt.year != year || dt.month != month || dt.day != day) return null;
    return _formatDateTime(dt);
  }

  static DateTime? _tryParseIsoDate(String? iso) {
    if (iso == null) return null;
    final match = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$').firstMatch(iso);
    if (match == null) return null;
    final y = int.parse(match.group(1)!);
    final m = int.parse(match.group(2)!);
    final d = int.parse(match.group(3)!);
    final dt = DateTime.utc(y, m, d);
    return (dt.year == y && dt.month == m && dt.day == d) ? dt : null;
  }

  static String? _formatPartialDate(PartialDate? date) {
    if (date == null || date.month == null || date.day == null) return null;
    return _buildValidatedIsoDate(date.year, date.month!, date.day!);
  }

  static String? _formatDateTime(DateTime? dt) {
    if (dt == null) return null;
    final y = dt.year.toString().padLeft(4, '0');
    final m = dt.month.toString().padLeft(2, '0');
    final d = dt.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  static String? _nonEmpty(String? value) {
    if (value == null) return null;
    final trimmed = value.trim();
    return trimmed.isEmpty ? null : trimmed;
  }

  static double? _averageConfidence(List<double?> values) {
    final valid = values.whereType<double>().toList(growable: false);
    if (valid.isEmpty) return null;
    return valid.reduce((a, b) => a + b) / valid.length;
  }
}

final class _MrzExtraction {
  const _MrzExtraction({required this.parsed, required this.canonicalText});

  final IcaoMrz parsed;
  final String canonicalText;
}
