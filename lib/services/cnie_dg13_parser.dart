import 'dart:convert';

/// Detected structural format of `EF.DG13` tag `0C` UTF-8 payload.
enum Dg13Format { json, xml, keyValue, delimited, plainText, empty }

/// Redacted structural metadata for one segment/field inside `EF.DG13` tag `0C`.
/// Never contains personal values.
final class Dg13SegmentMetadata {
  const Dg13SegmentMetadata({
    required this.index,
    required this.length,
    required this.byteLength,
    required this.script,
    this.label,
    this.mappedField,
  });

  final int index;
  final int length;
  final int byteLength;
  final String script;
  final String? label;
  final String? mappedField;
}

/// Structured, non-speculative parse result for Moroccan CNIE `EF.DG13` (tag `0C`).
///
/// Only maps fields whose labels/semantics are explicitly identified;
/// never guesses unlabeled positional fields or fabricates missing values.
final class CnieDg13ParseResult {
  const CnieDg13ParseResult({
    required this.format,
    required this.rawText,
    this.delimiter,
    this.segments = const [],
    this.segmentMetadata = const [],
    this.labeledEntries = const {},
    this.cinNumber,
    this.firstNameAr,
    this.lastNameAr,
    this.firstNameFr,
    this.lastNameFr,
    this.birthPlaceAr,
    this.birthPlaceFr,
    this.address,
    this.addressAr,
    this.addressFr,
    this.fatherName,
    this.fatherNameFr,
    this.fatherNameAr,
    this.motherName,
    this.motherNameFr,
    this.motherNameAr,
    this.civilRegistrationNumber,
  });

  final Dg13Format format;
  final String rawText;
  final String? delimiter;
  final List<String> segments;
  final List<Dg13SegmentMetadata> segmentMetadata;
  final Map<String, String> labeledEntries;

  final String? cinNumber;
  final String? firstNameAr;
  final String? lastNameAr;
  final String? firstNameFr;
  final String? lastNameFr;
  final String? birthPlaceAr;
  final String? birthPlaceFr;
  final String? address;
  final String? addressAr;
  final String? addressFr;
  final String? fatherName;
  final String? fatherNameFr;
  final String? fatherNameAr;
  final String? motherName;
  final String? motherNameFr;
  final String? motherNameAr;
  final String? civilRegistrationNumber;

  List<String> get explicitFieldLabels =>
      List.unmodifiable(labeledEntries.keys);

  List<Dg13SegmentMetadata> get unmappedSegments => segmentMetadata
      .where((s) => s.mappedField == null)
      .toList(growable: false);

  bool get hasAnyMappedField =>
      cinNumber != null ||
      firstNameAr != null ||
      lastNameAr != null ||
      firstNameFr != null ||
      lastNameFr != null ||
      birthPlaceAr != null ||
      birthPlaceFr != null ||
      address != null ||
      addressAr != null ||
      addressFr != null ||
      fatherName != null ||
      fatherNameFr != null ||
      fatherNameAr != null ||
      motherName != null ||
      motherNameFr != null ||
      motherNameAr != null ||
      civilRegistrationNumber != null;

  /// Exports a strictly redacted structural summary of `DG13` tag `0C`
  /// (format, delimiter, explicit labels, segment indices, lengths, scripts,
  /// and mapped vs unmapped status) with ZERO personal values.
  String toRedactedStructureReport() {
    final totalBytes = utf8.encode(rawText).length;
    final buf = StringBuffer()
      ..writeln('--- EF.DG13 (Tag 0C) Redacted Structure ---')
      ..writeln(
        'Format: ${format.name}'
        '${delimiter != null ? ' • Delimiter: "$delimiter"' : ''}'
        ' • Total: ${rawText.length} chars ($totalBytes UTF-8 B)',
      )
      ..writeln(
        'Explicit Labels (${explicitFieldLabels.length}): '
        '${explicitFieldLabels.isEmpty ? 'None' : explicitFieldLabels.join(', ')}',
      )
      ..writeln(
        'Segments (${segmentMetadata.length}, unmapped=${unmappedSegments.length}):',
      );
    for (final s in segmentMetadata) {
      final labelPart = s.label != null ? 'label="${s.label}", ' : '';
      final mappedPart = s.mappedField ?? 'unmapped';
      buf.writeln(
        '  [${s.index}] ${labelPart}chars=${s.length}, bytes=${s.byteLength}, '
        'script=${s.script}, mappedTo=$mappedPart',
      );
    }
    return buf.toString();
  }
}

/// Parser for `EF.DG13` tag `0C` UTF-8 content.
class CnieDg13Parser {
  CnieDg13Parser._();

  static final RegExp _arabicChars = RegExp(
    r'[\u0600-\u06FF\u0750-\u077F\uFB50-\uFDFF\uFE70-\uFEFF]',
  );
  static final RegExp _latinChars = RegExp(r'[A-Za-zÀ-ÿ]');
  static final RegExp _digitChars = RegExp(r'\d');

  /// Parses decoded UTF-8 text from `EF.DG13` tag `0C`.
  /// Preserves exact Arabic spelling without transliteration or guessing.
  static CnieDg13ParseResult parse(String? rawText) {
    final text = (rawText ?? '').trim();
    if (text.isEmpty) {
      return const CnieDg13ParseResult(format: Dg13Format.empty, rawText: '');
    }

    // 1. JSON object (supports nested maps flattened cleanly)
    if (text.startsWith('{')) {
      try {
        final decoded = jsonDecode(text);
        if (decoded is Map<String, dynamic>) {
          final entries = <String, String>{};
          _flattenJsonMap(decoded, '', entries);
          return _buildMappedResult(
            format: Dg13Format.json,
            rawText: rawText!,
            entries: entries,
            segments: entries.values.toList(growable: false),
          );
        }
      } catch (_) {
        // Not valid JSON; continue structural detection.
      }
    }

    // 2. XML document (supports leaf elements)
    if (text.startsWith('<') && text.contains('>')) {
      final xmlTagPattern = RegExp(r'<([^\s>/]+)(?:\s[^>]*)?>([^<]+)</\1>');
      final entries = <String, String>{};
      for (final m in xmlTagPattern.allMatches(text)) {
        final key = m.group(1)?.trim();
        final val = m.group(2)?.trim();
        if (key != null && val != null && val.isNotEmpty) {
          entries[key] = val;
        }
      }
      if (entries.isNotEmpty) {
        return _buildMappedResult(
          format: Dg13Format.xml,
          rawText: rawText!,
          entries: entries,
          segments: entries.values.toList(growable: false),
        );
      }
    }

    // 3. Key-value lines or delimited key-value pairs (e.g. "key: value" or "key=value")
    final detectedDelim = _detectDelimiter(text);
    final rawParts = detectedDelim == null
        ? [text]
        : (detectedDelim == '\n'
                  ? text.split(RegExp(r'\r?\n'))
                  : text.split(detectedDelim))
              .map((p) => p.trim())
              .where((p) => p.isNotEmpty)
              .toList(growable: false);

    final kvEntries = <String, String>{};
    final partLabels = <int, String>{};
    final kvRegex = RegExp(r'^([^:=]{2,56})\s*[:=]\s*(.+)$');
    for (var i = 0; i < rawParts.length; i++) {
      final m = kvRegex.firstMatch(rawParts[i]);
      if (m != null) {
        final k = m.group(1)!.trim();
        final v = m.group(2)!.trim();
        if (v.isNotEmpty) {
          kvEntries[k] = v;
          partLabels[i] = k;
        }
      }
    }

    if (kvEntries.isNotEmpty &&
        kvEntries.length >= (rawParts.length / 2).ceil()) {
      return _buildMappedResult(
        format: Dg13Format.keyValue,
        rawText: rawText!,
        delimiter: _displayDelimiter(detectedDelim),
        entries: kvEntries,
        segments: rawParts,
        partLabels: partLabels,
      );
    }

    // 4. Delimited segments (non-keyValue): record all segments & labels if any,
    //    never guessing unlabeled positional fields.
    if (detectedDelim != null && rawParts.length >= 2) {
      return _buildMappedResult(
        format: Dg13Format.delimited,
        rawText: rawText!,
        delimiter: _displayDelimiter(detectedDelim),
        entries: kvEntries,
        segments: rawParts,
        partLabels: partLabels,
        explicitCinFallback: _findExplicitCinSegment(rawParts),
      );
    }

    // 5. Plain unstructured text — expose verbatim for local inspection without guessing
    return _buildMappedResult(
      format: Dg13Format.plainText,
      rawText: rawText!,
      entries: kvEntries,
      segments: [text],
      partLabels: partLabels,
    );
  }

  static void _flattenJsonMap(
    Map<String, dynamic> map,
    String prefix,
    Map<String, String> out,
  ) {
    for (final entry in map.entries) {
      final key = prefix.isEmpty ? entry.key : '$prefix.${entry.key}';
      final val = entry.value;
      if (val is Map<String, dynamic>) {
        _flattenJsonMap(val, key, out);
      } else if (val != null) {
        final s = val.toString().trim();
        if (s.isNotEmpty) out[key] = s;
      }
    }
  }

  static String? _detectDelimiter(String text) {
    if (text.contains('\n')) return '\n';
    for (final d in const ['|', ';', '\t', '<']) {
      if (text.contains(d)) return d;
    }
    return null;
  }

  static String? _displayDelimiter(String? d) => switch (d) {
    null => null,
    '\n' => r'\n',
    '\t' => r'\t',
    _ => d,
  };

  static CnieDg13ParseResult _buildMappedResult({
    required Dg13Format format,
    required String rawText,
    String? delimiter,
    required Map<String, String> entries,
    required List<String> segments,
    Map<int, String> partLabels = const {},
    String? explicitCinFallback,
  }) {
    final mappedByLabel = <String, String>{};

    String? pick(String targetField, List<String> keys) {
      for (final entry in entries.entries) {
        final normKey = _normalizeLabelKey(entry.key);
        for (final target in keys) {
          if (normKey == target) {
            mappedByLabel[entry.key] = targetField;
            return entry.value;
          }
        }
      }
      return null;
    }

    final cin =
        pick('cin_number', [
          'cin',
          'cinnumber',
          'cnie',
          'numerocin',
          'رقمالمعطى',
          'رقمالبطاقة',
          'رقمالبطاقةالوطنية',
        ]) ??
        explicitCinFallback;

    final firstArRaw = pick('first_name_ar', [
      'firstnamear',
      'prenomar',
      'givennamear',
      'الاسمالشخصي',
      'الاسم',
    ]);
    final lastArRaw = pick('last_name_ar', [
      'lastnamear',
      'nomar',
      'surnamear',
      'الاسمالعائلي',
      'الاسمالكامل',
      'النسب',
    ]);
    final firstFr = pick('first_name_fr', [
      'firstnamefr',
      'prenomfr',
      'prenom',
    ]);
    final lastFr = pick('last_name_fr', ['lastnamefr', 'nomfr', 'nom']);

    final birthPlaceArExplicit = pick('birth_place_ar', [
      'birthplacear',
      'lieunaissancear',
      'placeofbirthar',
      'مكانالازديادبالعربية',
      'مكانالازدياد',
    ]);
    final birthPlaceFrExplicit = pick('birth_place_fr', [
      'birthplacefr',
      'lieunaissancefr',
      'lieunaissance',
      'lieudenaissance',
    ]);
    final birthPlaceGeneric = pick('birth_place', [
      'birthplace',
      'placeofbirth',
    ]);

    final addrAr = pick('address_ar', [
      'addressar',
      'adressear',
      'العنوانبالعربية',
      'عنوانالسكنى',
      'العنوان',
    ]);
    final addrFr = pick('address_fr', [
      'addressfr',
      'adressefr',
      'adressederesidence',
      'adresse',
    ]);
    final addrGeneric = pick('address', ['address', 'permanentaddress']);

    final fatherFr = pick('father_name_fr', [
      'filiationpaternellefr',
      'fathernamefr',
      'prenomperefr',
      'nomperefr',
      'nomduperefr',
    ]);
    final fatherAr = pick('father_name_ar', [
      'filiationpaternellear',
      'fathernamear',
      'اسمالأببالعربية',
      'اسمالأب',
      'الأب',
    ]);
    final fatherGeneric = pick('father_name', [
      'fathername',
      'filiationpaternelle',
      'prenompere',
      'nompere',
      'nomdupere',
      'prenomdupere',
      'filsde',
      'pere',
      'بنملاحظةالأب',
    ]);
    final motherFr = pick('mother_name_fr', [
      'filiationmaternellefr',
      'mothernamefr',
      'prenommerefr',
      'nommerefr',
      'nomdelamerefr',
    ]);
    final motherAr = pick('mother_name_ar', [
      'filiationmaternellear',
      'mothernamear',
      'اسمالأمبالعربية',
      'اسمالأم',
      'الأم',
    ]);
    final motherGeneric = pick('mother_name', [
      'mothername',
      'filiationmaternelle',
      'prenommere',
      'nommere',
      'nomdelamere',
      'prenomdelamere',
      'etde',
      'mere',
    ]);
    final civilReg = pick('civil_registration_number', [
      'numeroetatcivil',
      'civilregistrationnumber',
      'etatcivil',
      'ndetatcivil',
      'numerodetatcivil',
      'registrecivil',
      'registredetatcivil',
      'رقمالحالةالمدنية',
      'الحالةالمدنية',
      'سجلالحالةالمدنية',
    ]);

    final resolvedFatherAr =
        fatherAr ??
        (fatherGeneric != null && _arabicChars.hasMatch(fatherGeneric)
            ? fatherGeneric
            : null);
    final resolvedFatherFr =
        fatherFr ??
        (fatherGeneric != null && !_arabicChars.hasMatch(fatherGeneric)
            ? fatherGeneric
            : null);
    final combinedFather = resolvedFatherAr ?? resolvedFatherFr;

    final resolvedMotherAr =
        motherAr ??
        (motherGeneric != null && _arabicChars.hasMatch(motherGeneric)
            ? motherGeneric
            : null);
    final resolvedMotherFr =
        motherFr ??
        (motherGeneric != null && !_arabicChars.hasMatch(motherGeneric)
            ? motherGeneric
            : null);
    final combinedMother = resolvedMotherAr ?? resolvedMotherFr;

    final firstAr = firstArRaw != null && _arabicChars.hasMatch(firstArRaw)
        ? firstArRaw
        : null;
    final lastAr = lastArRaw != null && _arabicChars.hasMatch(lastArRaw)
        ? lastArRaw
        : null;

    final resolvedBirthPlaceAr =
        birthPlaceArExplicit ??
        (birthPlaceGeneric != null && _arabicChars.hasMatch(birthPlaceGeneric)
            ? birthPlaceGeneric
            : null);
    final resolvedBirthPlaceFr =
        birthPlaceFrExplicit ??
        (birthPlaceGeneric != null && !_arabicChars.hasMatch(birthPlaceGeneric)
            ? birthPlaceGeneric
            : null);

    final resolvedAddressAr =
        addrAr ??
        (addrGeneric != null && _arabicChars.hasMatch(addrGeneric)
            ? addrGeneric
            : null);
    final resolvedAddressFr =
        addrFr ??
        (addrGeneric != null && !_arabicChars.hasMatch(addrGeneric)
            ? addrGeneric
            : null);
    final combinedAddress = [
      ?resolvedAddressAr,
      if (resolvedAddressFr != null && resolvedAddressFr != resolvedAddressAr)
        resolvedAddressFr,
    ].join(' / ');

    final metadata = <Dg13SegmentMetadata>[];
    if (format == Dg13Format.json || format == Dg13Format.xml) {
      var idx = 0;
      for (final entry in entries.entries) {
        metadata.add(
          Dg13SegmentMetadata(
            index: idx++,
            length: entry.value.length,
            byteLength: utf8.encode(entry.value).length,
            script: _detectScript(entry.value),
            label: entry.key,
            mappedField: mappedByLabel[entry.key],
          ),
        );
      }
    } else {
      for (var i = 0; i < segments.length; i++) {
        final seg = segments[i];
        final label = partLabels[i];
        final mapped = label != null
            ? mappedByLabel[label]
            : (explicitCinFallback != null &&
                      seg.toUpperCase().replaceAll(RegExp(r'\s+'), '') ==
                          explicitCinFallback
                  ? 'cin_number'
                  : null);
        metadata.add(
          Dg13SegmentMetadata(
            index: i,
            length: seg.length,
            byteLength: utf8.encode(seg).length,
            script: _detectScript(seg),
            label: label,
            mappedField: mapped,
          ),
        );
      }
    }

    return CnieDg13ParseResult(
      format: format,
      rawText: rawText,
      delimiter: delimiter,
      segments: List.unmodifiable(segments),
      segmentMetadata: List.unmodifiable(metadata),
      labeledEntries: Map.unmodifiable(entries),
      cinNumber: cin,
      firstNameAr: firstAr,
      lastNameAr: lastAr,
      firstNameFr: firstFr,
      lastNameFr: lastFr,
      birthPlaceAr: resolvedBirthPlaceAr,
      birthPlaceFr: resolvedBirthPlaceFr,
      address: combinedAddress.isEmpty ? null : combinedAddress,
      addressAr: resolvedAddressAr,
      addressFr: resolvedAddressFr,
      fatherName: combinedFather,
      fatherNameFr: resolvedFatherFr,
      fatherNameAr: resolvedFatherAr,
      motherName: combinedMother,
      motherNameFr: resolvedMotherFr,
      motherNameAr: resolvedMotherAr,
      civilRegistrationNumber: civilReg,
    );
  }

  static String _normalizeLabelKey(String key) => key
      .toLowerCase()
      .replaceAll('é', 'e')
      .replaceAll('è', 'e')
      .replaceAll('ê', 'e')
      .replaceAll('à', 'a')
      .replaceAll('â', 'a')
      .replaceAll(RegExp(r"[\s_\-'’°.]"), '');

  static String _detectScript(String s) {
    final hasAr = _arabicChars.hasMatch(s);
    final hasLat = _latinChars.hasMatch(s);
    final hasDig = _digitChars.hasMatch(s);
    if (hasAr && hasLat) return 'mixed';
    if (hasAr) return 'arabic';
    if (hasLat) return 'latin';
    if (hasDig) return 'numeric';
    return 'other';
  }

  static String? _findExplicitCinSegment(List<String> parts) {
    final strictCin = RegExp(r'^[A-Z]{1,2}\d{4,6}$');
    for (final p in parts) {
      final clean = p.toUpperCase().replaceAll(RegExp(r'\s+'), '');
      if (strictCin.hasMatch(clean)) return clean;
    }
    return null;
  }
}
