import 'dart:typed_data';

/// Formats raw bytes as upper-case space-separated hexadecimal (e.g. `00 A4 04 0C`).
String formatHex(List<int> bytes, {String separator = ' '}) {
  if (bytes.isEmpty) return '';
  final buffer = StringBuffer();
  for (var i = 0; i < bytes.length; i++) {
    if (i > 0 && separator.isNotEmpty) buffer.write(separator);
    buffer.write((bytes[i] & 0xFF).toRadixString(16).padLeft(2, '0'));
  }
  return buffer.toString().toUpperCase();
}

/// Parses a hexadecimal string (with optional spaces, colons, or `0x` prefixes) into bytes.
///
/// Throws a [FormatException] when the string is empty, has odd length, or contains non-hex characters.
Uint8List parseHex(String input) {
  final cleaned = input
      .replaceAll(RegExp(r'0[xX]'), '')
      .replaceAll(RegExp(r'[\s:_-]+'), '');
  if (cleaned.isEmpty) {
    throw const FormatException('Hexadecimal input cannot be empty.');
  }
  if (cleaned.length.isOdd) {
    throw const FormatException(
      'Hexadecimal input must contain an even number of characters.',
    );
  }
  if (!RegExp(r'^[0-9a-fA-F]+$').hasMatch(cleaned)) {
    throw const FormatException(
      'Hexadecimal input contains invalid characters (expected 0-9, A-F).',
    );
  }
  final out = Uint8List(cleaned.length ~/ 2);
  for (var i = 0; i < out.length; i++) {
    out[i] = int.parse(cleaned.substring(i * 2, i * 2 + 2), radix: 16);
  }
  return out;
}

/// ISO/IEC 7816-4 Command APDU model supporting Cases 1-4 (short and extended length).
final class Iso7816Command {
  Iso7816Command({
    required this.cla,
    required this.ins,
    required this.p1,
    required this.p2,
    List<int>? data,
    this.le,
    this.label,
    this.isSensitive = false,
  }) : data = Uint8List.fromList(data ?? const []) {
    RangeError.checkValueInInterval(cla, 0, 0xFF, 'cla');
    RangeError.checkValueInInterval(ins, 0, 0xFF, 'ins');
    RangeError.checkValueInInterval(p1, 0, 0xFF, 'p1');
    RangeError.checkValueInInterval(p2, 0, 0xFF, 'p2');
    RangeError.checkValueInInterval(this.data.length, 0, 0xFFFF, 'data.length');
    if (le != null) {
      RangeError.checkValueInInterval(le!, 1, 0x10000, 'le');
    }
  }

  /// Parses raw command APDU bytes.
  factory Iso7816Command.fromBytes(
    Uint8List bytes, {
    String? label,
    bool isSensitive = false,
  }) {
    if (bytes.length < 4) {
      throw const FormatException(
        'ISO 7816-4 command APDU must be at least 4 bytes (CLA INS P1 P2).',
      );
    }
    final cla = bytes[0];
    final ins = bytes[1];
    final p1 = bytes[2];
    final p2 = bytes[3];

    if (bytes.length == 4) {
      return Iso7816Command(
        cla: cla,
        ins: ins,
        p1: p1,
        p2: p2,
        label: label,
        isSensitive: isSensitive,
      );
    }

    final b4 = bytes[4];
    if (bytes.length == 5) {
      return Iso7816Command(
        cla: cla,
        ins: ins,
        p1: p1,
        p2: p2,
        le: b4 == 0 ? 256 : b4,
        label: label,
        isSensitive: isSensitive,
      );
    }

    if (b4 != 0) {
      final dataEnd = 5 + b4;
      if (bytes.length == dataEnd) {
        return Iso7816Command(
          cla: cla,
          ins: ins,
          p1: p1,
          p2: p2,
          data: bytes.sublist(5, dataEnd),
          label: label,
          isSensitive: isSensitive,
        );
      }
      if (bytes.length == dataEnd + 1) {
        final leByte = bytes[dataEnd];
        return Iso7816Command(
          cla: cla,
          ins: ins,
          p1: p1,
          p2: p2,
          data: bytes.sublist(5, dataEnd),
          le: leByte == 0 ? 256 : leByte,
          label: label,
          isSensitive: isSensitive,
        );
      }
      throw const FormatException('Command length does not match Lc.');
    }

    // Extended length APDU
    if (bytes.length < 7) {
      throw const FormatException('Truncated extended-length APDU.');
    }
    final extVal = (bytes[5] << 8) | bytes[6];
    if (bytes.length == 7) {
      return Iso7816Command(
        cla: cla,
        ins: ins,
        p1: p1,
        p2: p2,
        le: extVal == 0 ? 0x10000 : extVal,
        label: label,
        isSensitive: isSensitive,
      );
    }
    final dataEnd = 7 + extVal;
    if (extVal == 0 ||
        (bytes.length != dataEnd && bytes.length != dataEnd + 2)) {
      throw const FormatException('Extended command length does not match Lc.');
    }
    if (bytes.length == dataEnd) {
      return Iso7816Command(
        cla: cla,
        ins: ins,
        p1: p1,
        p2: p2,
        data: bytes.sublist(7, dataEnd),
        label: label,
        isSensitive: isSensitive,
      );
    }
    final leVal = (bytes[dataEnd] << 8) | bytes[dataEnd + 1];
    return Iso7816Command(
      cla: cla,
      ins: ins,
      p1: p1,
      p2: p2,
      data: bytes.sublist(7, dataEnd),
      le: leVal == 0 ? 0x10000 : leVal,
      label: label,
      isSensitive: isSensitive,
    );
  }

  final int cla;
  final int ins;
  final int p1;
  final int p2;
  final Uint8List data;
  final int? le;
  final String? label;

  /// Marks commands whose payload may hold credentials or sensitive material.
  final bool isSensitive;

  bool get isExtended => data.length > 255 || (le ?? 0) > 256;

  Uint8List toBytes() {
    final builder = BytesBuilder(copy: false)..add([cla, ins, p1, p2]);
    final extended = isExtended;
    if (extended) builder.addByte(0x00);
    if (data.isNotEmpty) {
      if (extended) {
        builder.add([(data.length >> 8) & 0xFF, data.length & 0xFF]);
      } else {
        builder.addByte(data.length & 0xFF);
      }
      builder.add(data);
    }
    if (le != null) {
      if (extended) {
        final encodedLe = le == 0x10000 ? 0 : le!;
        builder.add([(encodedLe >> 8) & 0xFF, encodedLe & 0xFF]);
      } else {
        final encodedLe = le == 256 ? 0 : le!;
        builder.addByte(encodedLe & 0xFF);
      }
    }
    return builder.takeBytes();
  }

  String toHex() => formatHex(toBytes());
}

/// ISO/IEC 7816-4 Response APDU with status word (SW1/SW2) classification.
final class Iso7816Response {
  factory Iso7816Response.fromBytes(Uint8List rawBytes) {
    if (rawBytes.length < 2) {
      throw FormatException(
        'Invalid ISO 7816-4 response: expected at least 2 status bytes, got ${rawBytes.length}.',
      );
    }
    final split = rawBytes.length - 2;
    return Iso7816Response(
      data: Uint8List.fromList(rawBytes.sublist(0, split)),
      sw1: rawBytes[split],
      sw2: rawBytes[split + 1],
    );
  }

  const Iso7816Response({
    required this.data,
    required this.sw1,
    required this.sw2,
  });

  final Uint8List data;
  final int sw1;
  final int sw2;

  int get statusWord => (sw1 << 8) | sw2;

  String get statusWordHex => formatHex([sw1, sw2], separator: '');

  bool get isSuccess => statusWord == 0x9000;

  bool get isWarning => sw1 == 0x62 || sw1 == 0x63;

  bool get isAccessProtected =>
      statusWord == 0x6982 || statusWord == 0x6985 || statusWord == 0x6983;

  bool get isNotFoundOrUnsupported =>
      statusWord == 0x6A82 ||
      statusWord == 0x6A81 ||
      statusWord == 0x6D00 ||
      statusWord == 0x6E00;

  Uint8List toRawBytes() {
    final builder = BytesBuilder(copy: false)
      ..add(data)
      ..add([sw1, sw2]);
    return builder.takeBytes();
  }

  String get statusDescription => describeStatusWord(sw1, sw2);
}

/// Maps standard ISO/IEC 7816-4 status words (SW1 SW2) to human-readable descriptions.
String describeStatusWord(int sw1, int sw2) {
  final sw = (sw1 << 8) | sw2;
  if (sw == 0x9000) return 'Success (Normal processing)';
  if (sw1 == 0x61) {
    return 'More data available ($sw2 byte${sw2 == 1 ? '' : 's'} remaining)';
  }
  if (sw == 0x6281) return 'Warning: Part of returned data may be corrupted';
  if (sw == 0x6282) return 'Warning: End of file reached before Le bytes';
  if (sw == 0x6283) return 'Warning: Selected file invalidated';
  if (sw1 == 0x63 && (sw2 & 0xF0) == 0xC0) {
    final retries = sw2 & 0x0F;
    return 'Verification failed ($retries retry attempt${retries == 1 ? '' : 's'} remaining)';
  }
  if (sw == 0x6300) return 'Warning: State unchanged / verification failed';
  if (sw == 0x6400) return 'Execution error: State unchanged';
  if (sw == 0x6581) return 'Memory failure';
  if (sw == 0x6700) return 'Wrong length (Lc or Le invalid)';
  if (sw == 0x6881) return 'Logical channel not supported';
  if (sw == 0x6882) return 'Secure messaging not supported';
  if (sw == 0x6981) return 'Command incompatible with file structure';
  if (sw == 0x6982) {
    return 'Security status not satisfied (Authentication required)';
  }
  if (sw == 0x6983) return 'Authentication method blocked';
  if (sw == 0x6984) return 'Referenced data invalidated';
  if (sw == 0x6985) return 'Conditions of use not satisfied';
  if (sw == 0x6986) return 'Command not allowed (no current EF)';
  if (sw == 0x6987) return 'Expected secure messaging data objects missing';
  if (sw == 0x6988) return 'Incorrect secure messaging data objects';
  if (sw == 0x6A80) return 'Incorrect parameters in command data field';
  if (sw == 0x6A81) return 'Function not supported';
  if (sw == 0x6A82) return 'File or application not found';
  if (sw == 0x6A83) return 'Record not found';
  if (sw == 0x6A84) return 'Not enough memory space in file';
  if (sw == 0x6A86) return 'Incorrect parameters P1-P2';
  if (sw == 0x6A87) return 'Lc inconsistent with P1-P2';
  if (sw == 0x6A88) return 'Referenced data not found';
  if (sw == 0x6B00) return 'Wrong parameters P1-P2 (offset outside file)';
  if (sw1 == 0x6C) {
    return 'Wrong Le field (exact available length: $sw2 bytes)';
  }
  if (sw == 0x6D00) return 'Instruction code (INS) not supported or invalid';
  if (sw == 0x6E00) return 'Class (CLA) not supported';
  if (sw == 0x6F00) return 'Card internal error (no precise diagnosis)';
  return 'ISO 7816-4 Status 0x${formatHex([sw1, sw2], separator: '')}';
}

/// A single logged APDU exchange with redaction metadata for exportable diagnostics.
final class ApduLogEntry {
  const ApduLogEntry({
    required this.id,
    required this.timestamp,
    required this.label,
    required this.commandBytes,
    required this.duration,
    this.response,
    this.errorMessage,
    this.redactCommandData = false,
    this.redactResponseData = false,
    this.secureMessagingWrapped = false,
  });

  final int id;
  final DateTime timestamp;
  final String label;
  final Uint8List commandBytes;
  final Iso7816Response? response;
  final Duration duration;
  final String? errorMessage;

  /// When true, command payload bytes are redacted in exported diagnostic logs.
  final bool redactCommandData;

  /// When true, response payload bytes are redacted in exported diagnostic logs.
  final bool redactResponseData;

  /// Indicates the command ran inside an established Secure Messaging session.
  final bool secureMessagingWrapped;

  bool get isSuccess => response?.isSuccess ?? false;

  String get commandHex => formatHex(commandBytes);

  String get responseDataHex =>
      response == null ? '' : formatHex(response!.data);

  String get responseFullHex =>
      response == null ? '' : formatHex(response!.toRawBytes());

  String get statusWordHex => response?.statusWordHex ?? 'ERR';

  String get statusDescription =>
      errorMessage ?? response?.statusDescription ?? 'No response';

  /// Safe, redacted representation for exporting or sharing diagnostic logs.
  String toRedactedExportLine() {
    final ts = timestamp.toUtc().toIso8601String();
    final cmdDisplay = redactCommandData && commandBytes.length > 4
        ? '${formatHex(commandBytes.sublist(0, 4))} [REDACTED: ${commandBytes.length - 4} bytes]'
        : commandHex;
    final String rspDisplay;
    if (errorMessage != null) {
      rspDisplay = 'ERROR ($errorMessage)';
    } else if (response == null) {
      rspDisplay = 'NO RESPONSE';
    } else if (redactResponseData && response!.data.isNotEmpty) {
      rspDisplay =
          '[REDACTED: ${response!.data.length} bytes] SW=${response!.statusWordHex} (${response!.statusDescription})';
    } else {
      final dataPart = response!.data.isEmpty
          ? ''
          : '${formatHex(response!.data)} ';
      rspDisplay =
          '${dataPart}SW=${response!.statusWordHex} (${response!.statusDescription})';
    }
    final smTag = secureMessagingWrapped ? ' [SM]' : '';
    return '[$ts] #$id $label$smTag (${duration.inMilliseconds}ms)\n'
        '  >> $cmdDisplay\n'
        '  << $rspDisplay';
  }
}

/// Predefined documented ISO 7816-4 / ICAO 9303 read-only commands for diagnostics.
final class DocumentedApduCommand {
  const DocumentedApduCommand({
    required this.id,
    required this.title,
    required this.description,
    required this.commandHex,
    required this.specificationRef,
    this.requiresAuthNote,
  });

  final String id;
  final String title;
  final String description;
  final String commandHex;
  final String specificationRef;
  final String? requiresAuthNote;
}
