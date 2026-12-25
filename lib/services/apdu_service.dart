import 'dart:async';
import 'dart:typed_data';

import 'package:annex/models/apdu_models.dart';
import 'package:annex/services/nfc_service.dart';
import 'package:eid/eid.dart' as eid;
import 'package:flutter/services.dart';

/// Exception thrown when an ISO-DEP APDU exchange fails at the transport or timeout level.
final class ApduCommunicationException implements Exception {
  const ApduCommunicationException(
    this.message, {
    this.cause,
    this.isConnectionLost = false,
  });

  final String message;
  final Object? cause;
  final bool isConnectionLost;

  @override
  String toString() => cause == null
      ? 'ApduCommunicationException: $message'
      : 'ApduCommunicationException: $message ($cause)';
}

/// Manages ISO 7816-4 APDU communication over an ISO-DEP smart card link,
/// with serialized access, timeout protection, automatic `61XX`/`6CXX` handling,
/// and hexadecimal exchange logging with redaction support.
class ApduService {
  ApduService({this.commandTimeout = const Duration(seconds: 9)});

  /// Timeout applied to each transceive operation on top of the Android IsoDep timeout.
  final Duration commandTimeout;

  /// Safe, read-only ISO 7816-4 instructions permitted in manual APDU Console input.
  ///
  /// Explicitly excludes write/update/delete/PIN-mutation commands to prevent
  /// accidental card mutation or PIN retry counter exhaustion.
  static const Set<int> allowedManualReadOnlyInstructions = {
    0xA4, // SELECT
    0xB0, // READ BINARY (even)
    0xB1, // READ BINARY (odd)
    0xB2, // READ RECORD
    0xC0, // GET RESPONSE
    0xCA, // GET DATA
    0x84, // GET CHALLENGE
  };

  /// Documented ISO 7816-4 & ICAO 9303 read-only commands exposed in the APDU Console.
  static const List<DocumentedApduCommand> documentedCommands = [
    DocumentedApduCommand(
      id: 'select_mf',
      title: 'SELECT Master File (3F00)',
      description: 'Selects the root Master File (MF) directory.',
      commandHex: '00 A4 00 0C 02 3F 00',
      specificationRef: 'ISO/IEC 7816-4 §7.1.1',
    ),
    DocumentedApduCommand(
      id: 'select_card_access',
      title: 'SELECT EF.CardAccess (011C)',
      description: 'Selects EF.CardAccess containing publicly readable PACE SecurityInfos.',
      commandHex: '00 A4 02 0C 02 01 1C',
      specificationRef: 'ICAO Doc 9303 Part 11',
    ),
    DocumentedApduCommand(
      id: 'read_card_access_head',
      title: 'READ BINARY (First 32 bytes)',
      description: 'Reads the first 32 bytes of the currently selected transparent EF (e.g., EF.CardAccess).',
      commandHex: '00 B0 00 00 20',
      specificationRef: 'ISO/IEC 7816-4 §7.2.3',
    ),
    DocumentedApduCommand(
      id: 'select_icao_aid',
      title: 'SELECT ICAO eMRTD Applet',
      description:
          'Selects the standard LDS1 eMRTD application (AID A0000002471001).',
      commandHex: '00 A4 04 0C 07 A0 00 00 02 47 10 01',
      specificationRef: 'ICAO Doc 9303 Part 10',
    ),
    DocumentedApduCommand(
      id: 'select_ef_com',
      title: 'SELECT EF.COM (011E)',
      description: 'Attempts to select EF.COM inside the eMRTD applet. Typically returns 6982 until PACE/BAC succeeds.',
      commandHex: '00 A4 02 0C 02 01 1E',
      specificationRef: 'ICAO Doc 9303 Part 10',
      requiresAuthNote: 'Protected (6982) before PACE/BAC',
    ),
    DocumentedApduCommand(
      id: 'select_ef_dg1',
      title: 'SELECT EF.DG1 (0101)',
      description: 'Attempts to select EF.DG1 (MRZ data). Expected to return 6982 before authentication, confirming access control.',
      commandHex: '00 A4 02 0C 02 01 01',
      specificationRef: 'ICAO Doc 9303 Part 10',
      requiresAuthNote: 'Protected (6982) before PACE/BAC',
    ),
    DocumentedApduCommand(
      id: 'get_challenge',
      title: 'GET CHALLENGE (8 bytes)',
      description: 'Requests an 8-byte random challenge. May return 6982/6D00 on PACE-only cards when BAC is disabled.',
      commandHex: '00 84 00 00 08',
      specificationRef: 'ISO/IEC 7816-4 §7.5.3',
    ),
  ];

  IsoDepLink? _link;
  final List<ApduLogEntry> _logs = [];
  int _nextLogId = 1;
  Future<void> _queue = Future<void>.value();
  void Function()? _onLogsChanged;
  Timer? _logNotifyTimer;

  bool get isConnected => _link != null;
  bool get isNativeJmrtdLink => _link is NativeIsoDepLink;

  /// Records an external APDU exchange (e.g. from native JMRTD) into the APDU Console.
  void recordExternalExchange({
    required Uint8List commandBytes,
    required Uint8List responseBytes,
    required String label,
    bool redactCommandData = false,
    bool redactResponseData = false,
    bool secureMessagingWrapped = false,
  }) {
    final response = responseBytes.length >= 2
        ? Iso7816Response.fromBytes(responseBytes)
        : null;
    _recordLog(
      ApduLogEntry(
        id: _nextLogId++,
        timestamp: DateTime.now(),
        label: label,
        commandBytes: Uint8List.fromList(commandBytes),
        response: response,
        duration: Duration.zero,
        redactCommandData: redactCommandData,
        redactResponseData: redactResponseData,
        secureMessagingWrapped: secureMessagingWrapped,
      ),
    );
  }

  /// Records a batch of external APDU exchanges (e.g. from native JMRTD) in one pass.
  void recordExternalExchanges(List<Map<String, Object?>> batch) {
    if (batch.isEmpty) return;
    final now = DateTime.now();
    for (final item in batch) {
      final cmd = item['commandBytes'];
      final rsp = item['responseBytes'];
      if (cmd is! Uint8List || rsp is! Uint8List) continue;
      final response = rsp.length >= 2 ? Iso7816Response.fromBytes(rsp) : null;
      _logs.add(
        ApduLogEntry(
          id: _nextLogId++,
          timestamp: now,
          label: item['label']?.toString() ?? 'JMRTD',
          commandBytes: Uint8List.fromList(cmd),
          response: response,
          duration: Duration.zero,
          redactCommandData: item['redactCommandData'] == true,
          redactResponseData: item['redactResponseData'] == true,
          secureMessagingWrapped: item['secureMessagingWrapped'] == true,
        ),
      );
    }
    if (_logs.length > 500) {
      _logs.removeRange(0, _logs.length - 500);
    }
    _scheduleLogsNotification();
  }

  List<ApduLogEntry> get logs => List.unmodifiable(_logs);

  set onLogsChanged(void Function()? callback) {
    _onLogsChanged = callback;
  }

  /// Attaches an active ISO-DEP smart card link.
  void attachLink(IsoDepLink? link) {
    _link = link;
  }

  /// Detaches the current ISO-DEP link (e.g., when scanning stops or card is removed).
  void detachLink() {
    _link = null;
  }

  /// Clears all APDU logs from volatile memory.
  void clearLogs() {
    _logNotifyTimer?.cancel();
    _logNotifyTimer = null;
    _logs.clear();
    _onLogsChanged?.call();
  }

  /// Releases pending log notification timers.
  void dispose() {
    _logNotifyTimer?.cancel();
    _logNotifyTimer = null;
  }

  /// Validates that a manually entered APDU is a documented read-only instruction.
  static String? validateManualReadOnlyCommand(Uint8List bytes) {
    if (bytes.length < 4) {
      return 'APDU must contain at least 4 bytes (CLA INS P1 P2).';
    }
    try {
      Iso7816Command.fromBytes(bytes);
    } on FormatException catch (error) {
      return error.message;
    }
    final cla = bytes[0];
    final ins = bytes[1];
    // Reject secure-messaging or proprietary destructive classes/instructions manually.
    if (cla != 0x00 && cla != 0x0C) {
      return 'Only standard ISO 7816-4 CLA 0x00 (or 0x0C) is allowed in manual mode.';
    }
    if (!allowedManualReadOnlyInstructions.contains(ins)) {
      final insHex = ins.toRadixString(16).padLeft(2, '0').toUpperCase();
      return 'Instruction 0x$insHex is blocked for card safety. '
          'Only documented read-only commands (A4, B0, B1, B2, C0, CA, 84) are permitted.';
    }
    return null;
  }

  /// Serializes execution so overlapping APDU operations never corrupt smart card state.
  Future<T> runExclusive<T>(Future<T> Function() action) {
    final completer = Completer<T>();
    _queue = _queue.then((_) async {
      try {
        completer.complete(await action());
      } catch (error, stackTrace) {
        completer.completeError(error, stackTrace);
      }
    });
    return completer.future;
  }

  /// Sends a structured ISO 7816-4 command and handles `61XX` (`GET RESPONSE`) and `6CXX` retries.
  Future<Iso7816Response> sendCommand(
    Iso7816Command command, {
    bool handleChaining = true,
    bool redactResponseData = false,
  }) {
    return runExclusive(
      () => _sendCommandUnlocked(
        command,
        handleChaining: handleChaining,
        redactResponseData: redactResponseData,
      ),
    );
  }

  /// Sends a raw APDU hex string after validating that it is a documented read-only command.
  Future<Iso7816Response> sendManualReadOnlyHex(
    String hexInput, {
    String? label,
  }) async {
    final bytes = parseHex(hexInput);
    final validationError = validateManualReadOnlyCommand(bytes);
    if (validationError != null) {
      throw FormatException(validationError);
    }
    final command = Iso7816Command.fromBytes(
      bytes,
      label: label ?? 'Manual APDU (${formatHex(bytes.sublist(0, 4))})',
    );
    return sendCommand(command);
  }

  /// Sends a raw APDU byte array directly (used by `CardTransport` bridge for `eid_icao`).
  Future<Uint8List> transceiveRaw(
    Uint8List commandBytes, {
    required String label,
    bool redactCommandData = false,
    bool redactResponseData = false,
    bool secureMessagingWrapped = false,
  }) async {
    final link = _link;
    if (link == null) {
      throw const ApduCommunicationException(
        'No ISO-DEP smart card connected. Place the CNIE behind the phone first.',
      );
    }
    final stopwatch = Stopwatch()..start();
    final now = DateTime.now();
    try {
      final rawResponse = await link
          .transceive(commandBytes)
          .timeout(
            commandTimeout,
            onTimeout: () => throw TimeoutException(
              'APDU transceive timed out after ${commandTimeout.inSeconds}s.',
            ),
          );
      stopwatch.stop();
      final response = Iso7816Response.fromBytes(rawResponse);
      _recordLog(
        ApduLogEntry(
          id: _nextLogId++,
          timestamp: now,
          label: label,
          commandBytes: Uint8List.fromList(commandBytes),
          response: response,
          duration: stopwatch.elapsed,
          redactCommandData: redactCommandData,
          redactResponseData: redactResponseData,
          secureMessagingWrapped: secureMessagingWrapped,
        ),
      );
      return rawResponse;
    } on TimeoutException catch (error) {
      stopwatch.stop();
      final message =
          error.message ?? 'Card response timed out. Keep card steady.';
      _recordLog(
        ApduLogEntry(
          id: _nextLogId++,
          timestamp: now,
          label: label,
          commandBytes: Uint8List.fromList(commandBytes),
          duration: stopwatch.elapsed,
          errorMessage: message,
          redactCommandData: redactCommandData,
          redactResponseData: redactResponseData,
          secureMessagingWrapped: secureMessagingWrapped,
        ),
      );
      throw ApduCommunicationException(message, cause: error);
    } on PlatformException catch (error) {
      stopwatch.stop();
      final message = _friendlyPlatformError(error);
      _recordLog(
        ApduLogEntry(
          id: _nextLogId++,
          timestamp: now,
          label: label,
          commandBytes: Uint8List.fromList(commandBytes),
          duration: stopwatch.elapsed,
          errorMessage: message,
          redactCommandData: redactCommandData,
          redactResponseData: redactResponseData,
          secureMessagingWrapped: secureMessagingWrapped,
        ),
      );
      final isLost = _isTagLostError(error);
      if (isLost) {
        _link = null;
      }
      throw ApduCommunicationException(
        message,
        cause: error,
        isConnectionLost: isLost,
      );
    } on FormatException catch (error) {
      stopwatch.stop();
      _recordLog(
        ApduLogEntry(
          id: _nextLogId++,
          timestamp: now,
          label: label,
          commandBytes: Uint8List.fromList(commandBytes),
          duration: stopwatch.elapsed,
          errorMessage: error.message,
          redactCommandData: redactCommandData,
          redactResponseData: redactResponseData,
          secureMessagingWrapped: secureMessagingWrapped,
        ),
      );
      throw ApduCommunicationException(error.message, cause: error);
    } catch (error) {
      stopwatch.stop();
      final message = 'Unexpected APDU error: $error';
      _recordLog(
        ApduLogEntry(
          id: _nextLogId++,
          timestamp: now,
          label: label,
          commandBytes: Uint8List.fromList(commandBytes),
          duration: stopwatch.elapsed,
          errorMessage: message,
          redactCommandData: redactCommandData,
          redactResponseData: redactResponseData,
          secureMessagingWrapped: secureMessagingWrapped,
        ),
      );
      throw ApduCommunicationException(message, cause: error);
    }
  }

  /// Creates an `eid.SharedCardTransport` adapter so `eid_icao` runs directly
  /// over this service with full APDU logging and sensitive payload redaction.
  eid.SharedCardTransport createEidTransport() => _ApduEidTransport(this);

  /// Records a redacted logical APDU exchange reported by `IcaoReader.onApdu`.
  void recordLogicalExchange(
    eid.ApduExchange exchange, {
    required bool redactSensitive,
  }) {
    final cmdBytes = Uint8List.fromList(exchange.command);
    final cla = cmdBytes.isNotEmpty ? cmdBytes[0] : 0;
    final ins = cmdBytes.length >= 2 ? cmdBytes[1] : 0;
    final isAuthOrSecret =
        ins == 0x86 || // GENERAL AUTHENTICATE (PACE)
        ins == 0x82 || // EXTERNAL AUTHENTICATE (BAC)
        ins == 0x22 || // MSE:Set AT
        ins == 0x20; // VERIFY
    final label = _labelForInstruction(cmdBytes);
    Iso7816Response? parsedResponse;
    if (exchange.response != null && exchange.response!.length >= 2) {
      parsedResponse = Iso7816Response.fromBytes(exchange.response!);
    }
    _recordLog(
      ApduLogEntry(
        id: _nextLogId++,
        timestamp: exchange.time,
        label: label,
        commandBytes: cmdBytes,
        response: parsedResponse,
        duration: exchange.duration,
        redactCommandData: redactSensitive || isAuthOrSecret,
        redactResponseData:
            redactSensitive || isAuthOrSecret || ins == 0xB0 || ins == 0xB1,
        secureMessagingWrapped: (cla & 0x0C) == 0x0C,
      ),
    );
  }

  /// Exports all logs with sensitive payloads redacted for safe sharing/debugging.
  String exportRedactedLogs({String? headerSummary}) {
    final buffer = StringBuffer();
    buffer.writeln('=== CNIE NFC Lab Diagnostic Log (Redacted) ===');
    buffer.writeln('Generated: ${DateTime.now().toUtc().toIso8601String()}');
    buffer.writeln(
      'Privacy Notice: Sensitive payloads, credentials, and identity fields are redacted.',
    );
    buffer.writeln();
    if (headerSummary != null && headerSummary.trim().isNotEmpty) {
      buffer.writeln(headerSummary.trim());
      buffer.writeln();
    }
    buffer.writeln('--- APDU Transcript (${_logs.length} entries) ---');
    if (_logs.isEmpty) {
      buffer.writeln('(No APDU commands logged in this session)');
    } else {
      for (final entry in _logs) {
        buffer.writeln(entry.toRedactedExportLine());
      }
    }
    return buffer.toString();
  }

  Future<Iso7816Response> _sendCommandUnlocked(
    Iso7816Command command, {
    required bool handleChaining,
    required bool redactResponseData,
  }) async {
    final raw = await transceiveRaw(
      command.toBytes(),
      label: command.label ?? _labelForInstruction(command.toBytes()),
      redactCommandData: command.isSensitive,
      redactResponseData: redactResponseData,
    );
    var response = Iso7816Response.fromBytes(raw);

    if (!handleChaining) return response;

    // Handle 6CXX: retry with exact Le requested by card.
    if (response.sw1 == 0x6C) {
      final adjustedLe = response.sw2 == 0 ? 256 : response.sw2;
      final retryCmd = Iso7816Command(
        cla: command.cla,
        ins: command.ins,
        p1: command.p1,
        p2: command.p2,
        data: command.data,
        le: adjustedLe,
        label: '${command.label ?? 'APDU'} (Le=$adjustedLe retry)',
        isSensitive: command.isSensitive,
      );
      final retryRaw = await transceiveRaw(
        retryCmd.toBytes(),
        label: retryCmd.label!,
        redactCommandData: retryCmd.isSensitive,
        redactResponseData: redactResponseData,
      );
      response = Iso7816Response.fromBytes(retryRaw);
    }

    // Handle 61XX: issue GET RESPONSE (00 C0 00 00 XX) until complete.
    if (response.sw1 == 0x61) {
      final accumulated = BytesBuilder(copy: false)..add(response.data);
      var guard = 0;
      while (response.sw1 == 0x61 && guard < 16) {
        guard++;
        final remaining = response.sw2 == 0 ? 256 : response.sw2;
        final getRespCmd = Iso7816Command(
          cla: 0x00,
          ins: 0xC0,
          p1: 0x00,
          p2: 0x00,
          le: remaining,
          label: 'GET RESPONSE ($remaining bytes)',
        );
        final chunkRaw = await transceiveRaw(
          getRespCmd.toBytes(),
          label: getRespCmd.label!,
          redactResponseData: redactResponseData,
        );
        response = Iso7816Response.fromBytes(chunkRaw);
        accumulated.add(response.data);
      }
      return Iso7816Response(
        data: accumulated.takeBytes(),
        sw1: response.sw1,
        sw2: response.sw2,
      );
    }

    return response;
  }

  void _recordLog(ApduLogEntry entry) {
    _logs.add(entry);
    // Cap in-memory transcript to keep RAM usage bounded.
    if (_logs.length > 500) {
      _logs.removeRange(0, _logs.length - 500);
    }
    _scheduleLogsNotification();
  }

  void _scheduleLogsNotification() {
    if (_onLogsChanged == null || (_logNotifyTimer?.isActive ?? false)) {
      return;
    }
    // Coalesce bursts (e.g., 145+ APDUs during a JMRTD read) into ~16 Hz UI updates.
    _logNotifyTimer = Timer(const Duration(milliseconds: 60), () {
      _logNotifyTimer = null;
      _onLogsChanged?.call();
    });
  }

  static String _labelForInstruction(Uint8List bytes) {
    if (bytes.length < 2) return 'APDU';
    final ins = bytes[1];
    final sm = (bytes[0] & 0x0C) == 0x0C;
    final prefix = sm ? 'SM ' : '';
    return switch (ins) {
      0xA4 => '${prefix}SELECT',
      0xB0 => '${prefix}READ BINARY',
      0xB1 => '${prefix}READ BINARY (ODD)',
      0xB2 => '${prefix}READ RECORD',
      0xC0 => '${prefix}GET RESPONSE',
      0xCA => '${prefix}GET DATA',
      0x84 => '${prefix}GET CHALLENGE',
      0x82 => '${prefix}EXTERNAL AUTHENTICATE',
      0x86 => '${prefix}GENERAL AUTHENTICATE (PACE)',
      0x22 => '${prefix}MSE:SET AT',
      0x88 => '${prefix}INTERNAL AUTHENTICATE',
      _ =>
        '${prefix}APDU INS=${ins.toRadixString(16).padLeft(2, '0').toUpperCase()}',
    };
  }

  static bool _isTagLostError(PlatformException error) {
    if (error.code == 'TAG_LOST') return true;
    final text = '${error.code} ${error.message ?? ''}'.toLowerCase();
    return text.contains('tag_lost') ||
        text.contains('taglost') ||
        text.contains('tag was lost') ||
        text.contains('not connected') ||
        text.contains('ioexception');
  }

  static String _friendlyPlatformError(PlatformException error) {
    if (_isTagLostError(error)) {
      return 'Card connection lost. Keep the CNIE flat and still against the phone\'s NFC antenna.';
    }
    return error.message ?? 'NFC platform error (${error.code}).';
  }
}

/// Bridges `ApduService` to `eid.SharedCardTransport` for `eid_icao` PACE/BAC sessions.
final class _ApduEidTransport implements eid.SharedCardTransport {
  _ApduEidTransport(this._apduService);

  final ApduService _apduService;

  @override
  Future<T> exclusive<T>(Future<T> Function() action) =>
      _apduService.runExclusive(action);

  @override
  Future<Uint8List> transmit(Uint8List command) async {
    final isSecureMessaging = command.isNotEmpty && (command[0] & 0x0C) == 0x0C;
    final ins = command.length >= 2 ? command[1] : 0;
    final isAuthStep = ins == 0x86 || ins == 0x82 || ins == 0x22 || ins == 0x88;
    try {
      return await _apduService.transceiveRaw(
        command,
        label: ApduService._labelForInstruction(command),
        redactCommandData: isSecureMessaging || isAuthStep,
        redactResponseData:
            isSecureMessaging || isAuthStep || ins == 0xB0 || ins == 0xB1,
        secureMessagingWrapped: isSecureMessaging,
      );
    } on ApduCommunicationException catch (error) {
      throw eid.CardTransportException(error.message, cause: error.cause);
    }
  }
}
