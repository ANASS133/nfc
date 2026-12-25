import 'dart:typed_data';

import 'package:annex/models/apdu_models.dart';
import 'package:annex/services/apdu_service.dart';
import 'package:annex/services/nfc_service.dart';
import 'package:flutter_test/flutter_test.dart';

final class _FakeIsoDepLink implements IsoDepLink {
  _FakeIsoDepLink(this.handler);

  final Future<Uint8List> Function(Uint8List command) handler;
  final List<Uint8List> sentCommands = [];
  int _timeoutMs = 5000;

  @override
  Future<Uint8List> transceive(Uint8List command) async {
    sentCommands.add(Uint8List.fromList(command));
    return handler(command);
  }

  @override
  Future<int> getMaxTransceiveLength() async => 261;

  @override
  Future<int> getTimeout() async => _timeoutMs;

  @override
  Future<void> setTimeout(int timeoutMs) async {
    _timeoutMs = timeoutMs;
  }
}

void main() {
  group('ISO 7816-4 APDU encoding & hex utilities', () {
    test('parses and formats hex strings consistently', () {
      final bytes = parseHex('00 a4 04:0c 07 A0000002471001');
      expect(formatHex(bytes), '00 A4 04 0C 07 A0 00 00 02 47 10 01');
    });

    test('rejects invalid hex strings', () {
      expect(() => parseHex(''), throwsFormatException);
      expect(() => parseHex('00A'), throwsFormatException);
      expect(() => parseHex('00 ZZ'), throwsFormatException);
    });

    test('encodes and parses Cases 1-4 short and extended APDUs', () {
      final case1 = Iso7816Command(cla: 0x00, ins: 0x84, p1: 0x00, p2: 0x00);
      expect(formatHex(case1.toBytes()), '00 84 00 00');
      expect(Iso7816Command.fromBytes(case1.toBytes()).le, isNull);

      final case2 = Iso7816Command(
        cla: 0x00,
        ins: 0xB0,
        p1: 0x00,
        p2: 0x00,
        le: 256,
      );
      expect(formatHex(case2.toBytes()), '00 B0 00 00 00');
      expect(Iso7816Command.fromBytes(case2.toBytes()).le, 256);

      final case3 = Iso7816Command(
        cla: 0x00,
        ins: 0xA4,
        p1: 0x04,
        p2: 0x0C,
        data: const [0xA0, 0x00, 0x00, 0x02, 0x47, 0x10, 0x01],
      );
      expect(formatHex(case3.toBytes()), '00 A4 04 0C 07 A0 00 00 02 47 10 01');
      expect(Iso7816Command.fromBytes(case3.toBytes()).data.length, 7);

      final extendedCase2 = Iso7816Command(
        cla: 0x00,
        ins: 0xB0,
        p1: 0x00,
        p2: 0x00,
        le: 512,
      );
      expect(extendedCase2.isExtended, isTrue);
      expect(formatHex(extendedCase2.toBytes()), '00 B0 00 00 00 02 00');
      expect(Iso7816Command.fromBytes(extendedCase2.toBytes()).le, 512);
    });

    test('decodes standard ISO 7816-4 status words', () {
      expect(describeStatusWord(0x90, 0x00), contains('Success'));
      expect(describeStatusWord(0x69, 0x82), contains('Security status'));
      expect(describeStatusWord(0x6A, 0x82), contains('not found'));
      expect(describeStatusWord(0x63, 0xC2), contains('2 retry'));
      expect(describeStatusWord(0x61, 0x10), contains('16 bytes'));
    });
  });

  group('ApduService safety, chaining, timeouts & redaction', () {
    test('blocks non-read-only manual instructions for card safety', () {
      // Allowed read-only SELECT and READ BINARY
      expect(
        ApduService.validateManualReadOnlyCommand(
          parseHex('00 A4 00 0C 02 3F 00'),
        ),
        isNull,
      );
      expect(
        ApduService.validateManualReadOnlyCommand(parseHex('00 B0 00 00 08')),
        isNull,
      );

      // Blocked: VERIFY (0x20), UPDATE BINARY (0xD6), DELETE FILE (0xE4)
      expect(
        ApduService.validateManualReadOnlyCommand(
          parseHex('00 20 00 01 04 31 32 33 34'),
        ),
        isNotNull,
      );
      expect(
        ApduService.validateManualReadOnlyCommand(
          parseHex('00 D6 00 00 02 AA BB'),
        ),
        isNotNull,
      );
      expect(
        ApduService.validateManualReadOnlyCommand(parseHex('00 E4 00 00')),
        isNotNull,
      );
    });

    test('automatically handles 61XX GET RESPONSE chaining', () async {
      final link = _FakeIsoDepLink((cmd) async {
        if (cmd[1] == 0xB0) {
          return Uint8List.fromList([0xAA, 0xBB, 0x61, 0x02]);
        }
        if (cmd[1] == 0xC0) {
          return Uint8List.fromList([0xCC, 0xDD, 0x90, 0x00]);
        }
        return Uint8List.fromList([0x6D, 0x00]);
      });

      final service = ApduService()..attachLink(link);
      final response = await service.sendCommand(
        Iso7816Command(cla: 0x00, ins: 0xB0, p1: 0x00, p2: 0x00, le: 4),
      );

      expect(response.isSuccess, isTrue);
      expect(formatHex(response.data), 'AA BB CC DD');
      expect(link.sentCommands.length, 2);
      expect(link.sentCommands[1][1], 0xC0);
    });

    test(
      'handles 6CXX wrong Le by retrying with card-requested length',
      () async {
        final link = _FakeIsoDepLink((cmd) async {
          if (cmd[4] == 0x08) {
            return Uint8List.fromList([0x6C, 0x04]);
          }
          if (cmd[4] == 0x04) {
            return Uint8List.fromList([0x01, 0x02, 0x03, 0x04, 0x90, 0x00]);
          }
          return Uint8List.fromList([0x67, 0x00]);
        });

        final service = ApduService()..attachLink(link);
        final response = await service.sendCommand(
          Iso7816Command(cla: 0x00, ins: 0xB0, p1: 0x00, p2: 0x00, le: 8),
        );

        expect(response.isSuccess, isTrue);
        expect(formatHex(response.data), '01 02 03 04');
      },
    );

    test('redacts sensitive payloads from exported diagnostic logs', () async {
      final link = _FakeIsoDepLink(
        (_) async => Uint8List.fromList([0xDE, 0xAD, 0xBE, 0xEF, 0x90, 0x00]),
      );

      final service = ApduService()..attachLink(link);
      await service.sendCommand(
        Iso7816Command(
          cla: 0x00,
          ins: 0xA4,
          p1: 0x02,
          p2: 0x0C,
          data: const [0x11, 0x22],
          isSensitive: true,
          label: 'Sensitive Test',
        ),
        redactResponseData: true,
      );

      final exported = service.exportRedactedLogs();
      expect(exported, contains('[REDACTED:'));
      expect(exported, isNot(contains('DE AD BE EF')));
      expect(exported, isNot(contains('11 22')));
    });

    test('surfaces timeout errors cleanly', () async {
      final link = _FakeIsoDepLink((_) async {
        await Future<void>.delayed(const Duration(milliseconds: 200));
        return Uint8List.fromList([0x90, 0x00]);
      });

      final service = ApduService(
        commandTimeout: const Duration(milliseconds: 30),
      )..attachLink(link);

      await expectLater(
        service.sendCommand(
          Iso7816Command(cla: 0x00, ins: 0xA4, p1: 0x00, p2: 0x0C),
        ),
        throwsA(isA<ApduCommunicationException>()),
      );
      expect(service.logs.last.errorMessage, contains('timed out'));
    });
  });
}
