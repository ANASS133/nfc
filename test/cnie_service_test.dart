import 'dart:convert';
import 'dart:typed_data';

import 'package:annex/models/apdu_models.dart';
import 'package:annex/models/card_technical_info.dart';
import 'package:annex/models/cnie_models.dart';
import 'package:annex/models/cnie_ocr_models.dart';
import 'package:annex/models/nfc_status.dart';
import 'package:annex/services/apdu_service.dart';
import 'package:annex/services/cnie_dg13_parser.dart';
import 'package:annex/services/cnie_record_merger.dart';
import 'package:annex/services/cnie_service.dart';
import 'package:annex/services/nfc_lab_controller.dart';
import 'package:annex/services/nfc_service.dart';
import 'package:eid_icao/eid_icao.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

final class _FakeNfcService extends NfcService {
  _FakeNfcService(this.status);
  final NfcHardwareStatus status;
  bool started = false;
  Future<void> Function(DiscoveredCard card)? _onCardDiscovered;

  @override
  Future<NfcHardwareStatus> checkAvailability() async => status;

  @override
  void listenToAdapterChanges(
    void Function(NfcHardwareStatus status) onChange,
  ) {}

  @override
  Future<void> startScanning({
    required Future<void> Function(DiscoveredCard card) onCardDiscovered,
    required void Function(String message) onError,
  }) async {
    started = true;
    _onCardDiscovered = onCardDiscovered;
  }

  Future<void> simulateCardTap(IsoDepLink link) async {
    final cb = _onCardDiscovered;
    if (cb == null) {
      throw StateError('NFC scanning was not started before simulating tap.');
    }
    await cb(
      DiscoveredCard(
        technicalInfo: CardTechnicalInfo(
          tagId: Uint8List.fromList([0x01, 0x02, 0x03, 0x04]),
          technologies: const ['IsoDep', 'NfcA'],
          isIsoDepSupported: true,
          detectedAt: DateTime.utc(2026, 1, 1),
        ),
        isoDepLink: link,
      ),
    );
  }

  Future<void> simulateDiscoveredCard(DiscoveredCard card) async {
    final cb = _onCardDiscovered;
    if (cb == null) {
      throw StateError('NFC scanning was not started before simulating tap.');
    }
    await cb(card);
  }

  @override
  Future<void> stopScanning() async {
    started = false;
    _onCardDiscovered = null;
  }
}

final class _ProtocolTestLink implements IsoDepLink {
  _ProtocolTestLink(this._handler);

  final Uint8List Function(Uint8List command) _handler;

  @override
  Future<Uint8List> transceive(Uint8List command) async => _handler(command);

  @override
  Future<int> getMaxTransceiveLength() async => 261;

  @override
  Future<int> getTimeout() async => 5000;

  @override
  Future<void> setTimeout(int timeoutMs) async {}
}

void main() {
  // Sample DER-encoded EF.CardAccess containing:
  // SET (0x31) -> SEQUENCE (0x30) ->
  //   OID 0.4.0.127.0.7.2.2.4.2.2 (id-PACE-ECDH-GM-AES-CBC-CMAC-128)
  //   INTEGER 2 (version)
  //   INTEGER 13 (Brainpool P256r1)
  final sampleCardAccessDer = parseHex(
    '31 14 '
    '30 12 '
    '06 0A 04 00 7F 00 07 02 02 04 02 02 '
    '02 01 02 '
    '02 01 0D',
  );

  group('CnieService EF.CardAccess parsing & protocol discovery', () {
    test('parses DER EF.CardAccess PACE SecurityInfos accurately', () {
      final caps = CnieService.parseCardAccessPaceCapabilities(
        sampleCardAccessDer,
      );
      expect(caps.length, 1);
      expect(caps.first.oid, '0.4.0.127.0.7.2.2.4.2.2');
      expect(caps.first.version, 2);
      expect(caps.first.parameterId, 13);
      expect(caps.first.isSupportedByClient, isTrue);
      expect(caps.first.displayName, contains('PACE-ECDH-GM-AES-CBC-CMAC-128'));
      expect(caps.first.displayName, contains('Brainpool P256r1'));
    });

    test('computes total DER TLV length from header bytes', () {
      expect(
        CnieService.computeDerTotalLength(sampleCardAccessDer.sublist(0, 8)),
        sampleCardAccessDer.length,
      );
    });

    test(
      'probes PACE + ICAO eMRTD card and confirms DG1 is protected',
      () async {
        final link = _ProtocolTestLink((cmd) {
          final hex = formatHex(cmd);
          if (hex == '00 A4 00 0C 02 3F 00') {
            return Uint8List.fromList([0x90, 0x00]);
          }
          if (hex == '00 A4 02 0C 02 01 1C') {
            return Uint8List.fromList([0x90, 0x00]);
          }
          if (cmd[1] == 0xB0) {
            final offset = (cmd[2] << 8) | cmd[3];
            final le = cmd[4];
            final end = (offset + le).clamp(0, sampleCardAccessDer.length);
            return Uint8List.fromList([
              ...sampleCardAccessDer.sublist(offset, end),
              0x90,
              0x00,
            ]);
          }
          if (hex == '00 A4 04 0C 07 A0 00 00 02 47 10 01') {
            return Uint8List.fromList([0x90, 0x00]);
          }
          if (hex == '00 A4 02 0C 02 01 01') {
            // Security status not satisfied before PACE/BAC
            return Uint8List.fromList([0x69, 0x82]);
          }
          return Uint8List.fromList([0x6A, 0x82]);
        });

        final apdu = ApduService()..attachLink(link);
        final cnie = CnieService(apdu);
        final result = await cnie.probeCardProtocols();

        expect(result.cardAccessFound, isTrue);
        expect(result.supportsPace, isTrue);
        expect(result.supportsCanAccess, isTrue);
        expect(result.icaoAppletSelected, isTrue);
        expect(result.dg1UnauthenticatedStatusWord, '6982');
        expect(result.summary, contains('6982'));
      },
    );

    test(
      'reports unsupported cleanly when proprietary card returns 6A82',
      () async {
        final link = _ProtocolTestLink((_) => Uint8List.fromList([0x6A, 0x82]));
        final apdu = ApduService()..attachLink(link);
        final cnie = CnieService(apdu);

        final result = await cnie.probeCardProtocols();
        expect(result.cardAccessFound, isFalse);
        expect(result.icaoAppletSelected, isFalse);
        expect(result.supportsPace, isFalse);
        expect(result.summary, contains('proprietary'));
      },
    );
  });

  group('CnieService credential validation & redaction', () {
    test('validates CAN format and hides secrets in toString', () {
      const creds = CnieCredentials.can('123456');
      expect(creds.toString(), isNot(contains('123456')));
      expect(creds.toString(), contains('REDACTED'));

      final key = CnieService.buildAccessKey(creds);
      expect(key.paceReference, 2);

      expect(
        () => CnieService.buildAccessKey(const CnieCredentials.can('AB12')),
        throwsFormatException,
      );
      expect(
        () => CnieService.buildAccessKey(const CnieCredentials.can('')),
        throwsFormatException,
      );
    });

    test('builds MRZ access key from structured fields', () {
      final key = CnieService.buildAccessKey(
        CnieCredentials.mrzFields(
          documentNumber: 'AB123456',
          dateOfBirth: DateTime.utc(1995, 5, 14),
          expirationDate: DateTime.utc(2031, 5, 14),
        ),
      );
      expect(key.paceReference, 1);
    });

    test(
      'enforces strict 6-digit CAN validation without echoing CAN in messages',
      () {
        expect(CnieService.validateSixDigitCan('482910'), isNull);
        final shortErr = CnieService.validateSixDigitCan('12345');
        expect(shortErr, isNotNull);
        expect(shortErr, isNot(contains('12345')));
        expect(CnieService.validateSixDigitCan('1234567'), isNotNull);
        expect(CnieService.validateSixDigitCan('12A456'), isNotNull);
        expect(CnieService.validateSixDigitCan(''), isNotNull);
      },
    );
  });

  group('CNIE NFC — CAN Authentication states & NFC JSON schema', () {
    test('distinguishes authorizationRequired, invalidCan, nfcHardwareUnavailable, nfcDisabled, and cardNotDetected', () async {
      // 1. Authorization required
      final c1 = NfcLabController(
        nfcService: _FakeNfcService(NfcHardwareStatus.enabled),
      );
      await c1.startCanAuthenticationFlow(
        can: '482910',
        ownerAuthorizationConfirmed: false,
      );
      expect(c1.canAuthStatus, CnieCanAuthStatus.authorizationRequired);

      // 2. Invalid CAN
      await c1.startCanAuthenticationFlow(
        can: '123',
        ownerAuthorizationConfirmed: true,
      );
      expect(c1.canAuthStatus, CnieCanAuthStatus.invalidCan);

      // 3. Card not detected on short timeout
      await c1.startCanAuthenticationFlow(
        can: '482910',
        ownerAuthorizationConfirmed: true,
        cardTimeout: const Duration(milliseconds: 60),
      );
      expect(c1.canAuthStatus, CnieCanAuthStatus.waitingForCard);
      await Future<void>.delayed(const Duration(milliseconds: 120));
      expect(c1.canAuthStatus, CnieCanAuthStatus.cardNotDetected);
      c1.dispose();

      // 4. NFC hardware unavailable
      final c2 = NfcLabController(
        nfcService: _FakeNfcService(NfcHardwareStatus.unsupported),
      );
      await c2.startCanAuthenticationFlow(
        can: '482910',
        ownerAuthorizationConfirmed: true,
      );
      expect(c2.canAuthStatus, CnieCanAuthStatus.nfcHardwareUnavailable);
      c2.dispose();

      // 5. NFC disabled
      final c3 = NfcLabController(
        nfcService: _FakeNfcService(NfcHardwareStatus.disabled),
      );
      await c3.startCanAuthenticationFlow(
        can: '482910',
        ownerAuthorizationConfirmed: true,
      );
      expect(c3.canAuthStatus, CnieCanAuthStatus.nfcDisabled);
      c3.dispose();
    });

    test('maps DG1 + DG11 chip document into standardized JSON with separate documentNumber & cin_number', () {
      // Build valid synthetic TD1 MRZ for DG1 where documentNumber (card serial) != cin_number (optional data)
      final doc9 = '998877665'.padRight(9, '<');
      final docCd = mrzCheckDigit(doc9);
      final l1 = 'I<MAR$doc9${docCd}AB123456'.padRight(30, '<');
      final birthCd = mrzCheckDigit('950514');
      final expCd = mrzCheckDigit('310514');
      final l2Pre = '950514${birthCd}M310514${expCd}MAR'.padRight(29, '<');
      final comp = mrzCheckDigit(
        l1.substring(5, 30) +
            l2Pre.substring(0, 7) +
            l2Pre.substring(8, 15) +
            l2Pre.substring(18, 29),
      );
      final mrzText =
          '$l1\n$l2Pre$comp\n${'BENALI<<YOUSSEF'.padRight(30, '<')}';

      // Build synthetic DG11 TLV containing Arabic other name (5F0F), birthPlace (5F11), address (5F42)
      Uint8List tlv(List<int> tagBytes, List<int> val) =>
          Uint8List.fromList([...tagBytes, val.length, ...val]);
      final dg11Body = BytesBuilder()
        ..add(tlv([0x5F, 0x0F], utf8.encode('يوسف بنعلي')))
        ..add(tlv([0x5F, 0x11], utf8.encode('SETTAT<سطات')))
        ..add(tlv([0x5F, 0x42], utf8.encode('14 RUE HASSAN II<SETTAT')));
      final dg11Bytes = tlv([0x6B], dg11Body.takeBytes());

      final doc = IcaoDocument.fromFiles(
        sod: Uint8List(0),
        dataGroups: {IcaoDataGroup.dg11: dg11Bytes},
        mrz: IcaoMrz.parse(mrzText),
        accessProtocol: IcaoAccessProtocol.pace,
      );

      final result = CnieService.mapDocumentToResult(doc);
      expect(result.canAuthStatus, CnieCanAuthStatus.dataSuccessfullyRetrieved);
      expect(result.secureMessagingEstablished, isTrue);
      expect(result.documentNumber.value, '998877665');
      expect(result.identityCardNumber.value, 'AB123456');
      expect(result.firstName.value, 'YOUSSEF');
      expect(result.lastName.value, 'BENALI');
      expect(result.firstNameAr.value, 'يوسف');
      expect(result.lastNameAr.value, 'بنعلي');
      expect(result.birthPlace.value, 'SETTAT');
      expect(result.birthPlaceAr.value, 'سطات');
      expect(result.address.value, '14 RUE HASSAN II, SETTAT');
      expect(result.genderField.value, 'M');

      final json = result.toStandardNfcRecord().toStandardJson();
      expect(json['source'], 'NFC');
      expect(json['cin_number'], 'AB123456');
      expect(json['first_name_fr'], 'YOUSSEF');
      expect(json['first_name_ar'], 'يوسف');
      expect(json['birth_place_fr'], 'SETTAT');
      expect(json['birth_place_ar'], 'سطات');
      expect(json['address'], '14 RUE HASSAN II, SETTAT');
      expect(json['father_name'], isNull);
      expect(json['mother_name'], isNull);
    });
  });

  group('Strict 3-mode NFC authentication separation (PACE-CAN / PACE-MRZ / BAC-MRZ)', () {
    test('PACE-CAN starts with ONLY a 6-digit CAN and zero MRZ parameters, using eid_icao IcaoCanKey', () async {
      final key = CnieService.buildAccessKey(
        const CnieCredentials.can('482910'),
      );
      expect(key, isA<IcaoCanKey>());
      expect(key.paceReference, 2);

      final fakeNfc = _FakeNfcService(NfcHardwareStatus.enabled);
      final controller = NfcLabController(nfcService: fakeNfc);

      await controller.startCanAuthenticationFlow(
        can: '482910',
        ownerAuthorizationConfirmed: true,
      );

      expect(fakeNfc.started, isTrue);
      expect(controller.canAuthStatus, CnieCanAuthStatus.waitingForCard);
      expect(controller.lastAttemptedMethod, CnieAuthMethod.paceCan);
      expect(controller.isWaitingForCanCard, isTrue);

      await controller.cancelCanAuthenticationFlow();
      controller.dispose();
    });

    test('PACE-CAN reports unsupportedProtocol with explicit MRZ switch and NEVER silently falls back to BAC/MRZ when EF.CardAccess is absent', () async {
      final sentApdus = <String>[];
      final bacOnlyCard = _ProtocolTestLink((cmd) {
        final hex = formatHex(cmd);
        sentApdus.add(hex);
        if (hex == '00 A4 00 0C 02 3F 00') {
          return Uint8List.fromList([0x90, 0x00]);
        }
        if (hex == '00 A4 02 0C 02 01 1C') {
          // No EF.CardAccess -> card does not support PACE
          return Uint8List.fromList([0x6A, 0x82]);
        }
        if (hex == '00 A4 04 0C 07 A0 00 00 02 47 10 01') {
          return Uint8List.fromList([0x90, 0x00]);
        }
        return Uint8List.fromList([0x69, 0x82]);
      });

      final fakeNfc = _FakeNfcService(NfcHardwareStatus.enabled);
      final controller = NfcLabController(nfcService: fakeNfc);

      await controller.startCanAuthenticationFlow(
        can: '482910',
        ownerAuthorizationConfirmed: true,
      );
      await fakeNfc.simulateCardTap(bacOnlyCard);

      expect(controller.canAuthStatus, CnieCanAuthStatus.unsupportedProtocol);
      expect(controller.shouldOfferMrzSwitch, isTrue);
      // Must NEVER silently attempt BAC GET CHALLENGE (00 84 00 00 08)
      expect(sentApdus.any((h) => h.startsWith('00 84')), isFalse);

      controller.dispose();
    });

    test('PACE-CAN sends MSE:Set AT with CAN reference (83 01 02), requires no MRZ, and offers MRZ switch if chip refuses CAN', () async {
      final sentApdus = <String>[];
      final paceRefusesCanCard = _ProtocolTestLink((cmd) {
        final hex = formatHex(cmd);
        sentApdus.add(hex);
        if (hex == '00 A4 00 0C 02 3F 00' || hex == '00 A4 02 0C 02 01 1C') {
          return Uint8List.fromList([0x90, 0x00]);
        }
        if (cmd[1] == 0xB0) {
          final offset = (cmd[2] << 8) | cmd[3];
          final le = cmd[4];
          final end = (offset + le).clamp(0, sampleCardAccessDer.length);
          return Uint8List.fromList([
            ...sampleCardAccessDer.sublist(offset, end),
            0x90,
            0x00,
          ]);
        }
        if (cmd[1] == 0x22 && cmd[2] == 0xC1 && cmd[3] == 0xA4) {
          // Chip refuses PACE-CAN MSE:Set AT (e.g., 6A88 Referenced data not found)
          return Uint8List.fromList([0x6A, 0x88]);
        }
        return Uint8List.fromList([0x69, 0x82]);
      });

      final fakeNfc = _FakeNfcService(NfcHardwareStatus.enabled);
      final controller = NfcLabController(nfcService: fakeNfc);

      await controller.startCanAuthenticationFlow(
        can: '482910',
        ownerAuthorizationConfirmed: true,
      );
      await fakeNfc.simulateCardTap(paceRefusesCanCard);

      // Verify eid_icao sent MSE:Set AT with password reference 0x02 (CAN, NOT MRZ 0x01)
      final mseCommand = sentApdus.firstWhere(
        (h) => h.startsWith('00 22 C1 A4'),
        orElse: () => '',
      );
      expect(mseCommand, isNotEmpty);
      expect(mseCommand, contains('83 01 02'));
      expect(mseCommand, isNot(contains('83 01 01')));

      // Must stop cleanly with unsupportedProtocol and offer explicit MRZ switch (no silent BAC)
      expect(controller.canAuthStatus, CnieCanAuthStatus.unsupportedProtocol);
      expect(controller.shouldOfferMrzSwitch, isTrue);
      expect(sentApdus.any((h) => h.startsWith('00 84')), isFalse);

      controller.dispose();
    });

    test('PACE-MRZ and BAC-MRZ validate only the 3 MRZ fields independently without requiring a CAN', () async {
      final fakeNfc = _FakeNfcService(NfcHardwareStatus.enabled);
      final controller = NfcLabController(nfcService: fakeNfc);

      // Missing/invalid MRZ fields -> invalidMrz (never invalidCan)
      await controller.startMrzAuthenticationFlow(
        method: CnieAuthMethod.paceMrz,
        documentNumber: '',
        birthDateIso: '1995-05-14',
        expiryDateIso: '2031-05-14',
        ownerAuthorizationConfirmed: true,
      );
      expect(controller.canAuthStatus, CnieCanAuthStatus.invalidMrz);

      // Valid 3 MRZ fields in PACE-MRZ -> waitingForCard without CAN
      await controller.startMrzAuthenticationFlow(
        method: CnieAuthMethod.paceMrz,
        documentNumber: 'AB123456',
        birthDateIso: '1995-05-14',
        expiryDateIso: '2031-05-14',
        ownerAuthorizationConfirmed: true,
      );
      expect(controller.canAuthStatus, CnieCanAuthStatus.waitingForCard);
      expect(controller.lastAttemptedMethod, CnieAuthMethod.paceMrz);
      await controller.cancelCanAuthenticationFlow();

      // Valid 3 MRZ fields in BAC-MRZ -> waitingForCard without CAN
      await controller.startMrzAuthenticationFlow(
        method: CnieAuthMethod.bacMrz,
        documentNumber: 'AB123456',
        birthDateIso: '1995-05-14',
        expiryDateIso: '2031-05-14',
        ownerAuthorizationConfirmed: true,
      );
      expect(controller.canAuthStatus, CnieCanAuthStatus.waitingForCard);
      expect(controller.lastAttemptedMethod, CnieAuthMethod.bacMrz);

      // Simulate a PACE-only card rejecting BAC GET CHALLENGE with 6982
      final paceOnlyCard = _ProtocolTestLink((cmd) {
        final hex = formatHex(cmd);
        if (hex == '00 A4 04 0C 07 A0 00 00 02 47 10 01') {
          return Uint8List.fromList([0x90, 0x00]);
        }
        if (hex.startsWith('00 84')) {
          return Uint8List.fromList([0x69, 0x82]);
        }
        return Uint8List.fromList([0x6A, 0x82]);
      });
      await fakeNfc.simulateCardTap(paceOnlyCard);

      expect(controller.canAuthStatus, CnieCanAuthStatus.unsupportedProtocol);
      expect(controller.shouldOfferPaceSwitch, isTrue);

      controller.dispose();
    });
  });

  group('JMRTD 0.8.8 PACE-IM support, TAG_LOST classification & payload mapping', () {
    test('parses Moroccan CNIE PACE-ECDH-IM-AES-CBC-CMAC-256 + BrainpoolP256r1 from EF.CardAccess as supported', () {
      // DER EF.CardAccess:
      // SET (31) -> SEQ (30) ->
      //   OID 0.4.0.127.0.7.2.2.4.4.4 (id-PACE-ECDH-IM-AES-CBC-CMAC-256)
      //   INTEGER 2 (version)
      //   INTEGER 13 (BrainpoolP256r1)
      final moroccanCardAccessDer = parseHex(
        '31 14 '
        '30 12 '
        '06 0A 04 00 7F 00 07 02 02 04 04 04 '
        '02 01 02 '
        '02 01 0D',
      );
      final caps = CnieService.parseCardAccessPaceCapabilities(
        moroccanCardAccessDer,
      );
      expect(caps.length, 1);
      expect(caps.first.oid, '0.4.0.127.0.7.2.2.4.4.4');
      expect(caps.first.parameterId, 13);
      expect(caps.first.isSupportedByClient, isTrue);
      expect(caps.first.displayName, contains('PACE-ECDH-IM-AES-CBC-CMAC-256'));
      expect(caps.first.displayName, contains('Brainpool P256r1'));
    });

    test('distinguishes NFC transport TAG_LOST from cryptographic UNSUPPORTED_PROTOCOL and WRONG_KEY', () {
      final lost = CnieJmrtdBridgeSupport.classifyNativeNfcError(
        code: 'TAG_LOST',
        message: 'Tag was lost',
        method: CnieAuthMethod.paceCan,
      );
      expect(lost.status, CnieCanAuthStatus.cardNotDetected);
      expect(lost.isConnectionLoss, isTrue);

      final unsupported = CnieJmrtdBridgeSupport.classifyNativeNfcError(
        code: 'UNSUPPORTED_PROTOCOL',
        message: 'PACE profile unsupported',
        method: CnieAuthMethod.paceCan,
      );
      expect(unsupported.status, CnieCanAuthStatus.unsupportedProtocol);
      expect(unsupported.isConnectionLoss, isFalse);

      final wrongKey = CnieJmrtdBridgeSupport.classifyNativeNfcError(
        code: 'WRONG_KEY',
        message: 'Card rejected 6-digit CAN',
        method: CnieAuthMethod.paceCan,
      );
      expect(wrongKey.status, CnieCanAuthStatus.authenticationFailure);
      expect(wrongKey.isConnectionLoss, isFalse);
    });

    test('detaches IsoDep link and marks isConnectionLost on TAG_LOST PlatformException', () async {
      final droppingLink = _ProtocolTestLink(
        (_) => throw PlatformException(
          code: 'TAG_LOST',
          message: 'NFC connection lost',
        ),
      );
      final apdu = ApduService()..attachLink(droppingLink);
      expect(apdu.isConnected, isTrue);

      await expectLater(
        apdu.transceiveRaw(
          Uint8List.fromList([0x00, 0xA4, 0x00, 0x0C, 0x02, 0x3F, 0x00]),
          label: 'Test SELECT MF',
        ),
        throwsA(
          isA<ApduCommunicationException>().having(
            (e) => e.isConnectionLost,
            'isConnectionLost',
            isTrue,
          ),
        ),
      );
      expect(apdu.isConnected, isFalse);
    });

    test('maps JMRTD PACE-CAN payload into standardized NFC JSON schema', () {
      final result = CnieJmrtdBridgeSupport.mapJmrtdPayloadToResult({
        'protocolUsed': 'PACE-CAN',
        'paceOid': '0.4.0.127.0.7.2.2.4.4.4',
        'paceParameterId': 13,
        'dataGroupsRead': ['DG1', 'SOD', 'DG11', 'DG2'],
        'sodPresent': true,
        'documentNumber': '998877665',
        'optionalData1': 'AB123456<<<<<<<',
        'primaryIdentifier': 'BENALI',
        'secondaryIdentifier': 'YOUSSEF',
        'dateOfBirth': '950514',
        'dateOfExpiry': '310514',
        'gender': 'MALE',
        'nationality': 'MAR',
        'issuingState': 'MAR',
        'mrzText': 'I<MAR9988776650AB123456<<<<<<<\n9505140M3105140MAR<<<<<<<<<<<0\nBENALI<<YOUSSEF<<<<<<<<<<<<<<<<',
        'dg11OtherNames': ['يوسف بنعلي'],
        'dg11PlaceOfBirth': ['SETTAT'],
        'dg11Address': ['14 RUE HASSAN II', 'SETTAT'],
        'faceImageBytes': Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xE0]),
        'faceMimeType': 'image/jpeg',
      });

      expect(result.canAuthStatus, CnieCanAuthStatus.dataSuccessfullyRetrieved);
      expect(result.secureMessagingEstablished, isTrue);
      expect(result.documentNumber.value, '998877665');
      expect(result.identityCardNumber.value, 'AB123456');
      expect(result.firstName.value, 'YOUSSEF');
      expect(result.lastName.value, 'BENALI');
      expect(result.firstNameAr.value, 'يوسف');
      expect(result.lastNameAr.value, 'بنعلي');
      expect(result.birthPlace.value, 'SETTAT');
      expect(result.address.value, '14 RUE HASSAN II, SETTAT');
      expect(result.photoBytes, isNotNull);

      final json = result.toStandardNfcRecord().toStandardJson();
      expect(json['source'], 'NFC');
      expect(json['cin_number'], 'AB123456');
      expect(json['birth_date'], '1995-05-14');
      expect(json['expiry_date'], '2031-05-14');
    });

    test('never maps documentNumber to cin_number when optional data lacks CIN, and preserves OCR cin_number on merge', () {
      final nfcOnlySerial = CnieJmrtdBridgeSupport.mapJmrtdPayloadToResult({
        'protocolUsed': 'PACE-CAN',
        'dataGroupsRead': ['COM', 'DG1'],
        'comAdvertisedGroups': ['DG1', 'DG2', 'DG11', 'DG12'],
        'dataGroupReports': [
          {
            'dg': 'DG1',
            'status': 'read',
            'statusWord': '9000',
            'byteLength': 95,
            'detail': 'MRZ decoded',
          },
          {
            'dg': 'DG2',
            'status': 'protected',
            'statusWord': '6982',
            'detail': 'DG2 protected by EAC (SW 6982)',
          },
          {
            'dg': 'DG11',
            'status': 'unavailable',
            'statusWord': '6A82',
            'detail': 'DG11 not present (SW 6A82)',
          },
          {
            'dg': 'DG12',
            'status': 'decodingError',
            'detail': 'DG12 TLV parse error',
          },
        ],
        'documentNumber': '998877665',
        'primaryIdentifier': 'BENALI',
        'secondaryIdentifier': 'YOUSSEF',
        'dateOfBirth': '950514',
        'dateOfExpiry': '310514',
        'gender': 'MALE',
        'nationality': 'MAR',
        'issuingState': 'MAR',
      });

      // 1. documentNumber is separated and cin_number is NOT fabricated from it
      expect(nfcOnlySerial.documentNumber.value, '998877665');
      expect(nfcOnlySerial.identityCardNumber.value, isNull);
      expect(
        nfcOnlySerial.identityCardNumber.status,
        IdentityFieldStatus.unsupported,
      );

      // 2. DG2/DG11/DG12 statuses are accurately distinguished
      expect(nfcOnlySerial.photoStatus, IdentityFieldStatus.protected);
      expect(nfcOnlySerial.address.status, IdentityFieldStatus.unsupported);
      expect(nfcOnlySerial.dataGroupReports.length, 4);
      expect(
        nfcOnlySerial.comAdvertisedGroups,
        containsAll(['DG1', 'DG2', 'DG11', 'DG12']),
      );

      // 3. Cross-check with Camera OCR preserves OCR cin_number and keeps NFC documentNumber
      final ocrBundle = CnieExtractionBundle(
        record: const CnieDocumentRecord(
          cinNumber: 'WA543210',
          firstNameFr: 'YOUSSEF',
          lastNameFr: 'BENALI',
          source: 'OCR',
        ),
        generation: CnieCardGeneration.v2,
        provenance: const {
          'cin_number': FieldProvenance(origin: FieldOrigin.ocr),
        },
        validationIssues: const [],
      );
      final merged = CnieRecordMerger.mergeAll(
        ocrBundleOverride: ocrBundle,
        nfcResult: nfcOnlySerial,
      )!;
      expect(merged.record.cinNumber, 'WA543210');
      expect(merged.record.documentNumber, '998877665');
      expect(merged.provenance['cin_number']?.origin, FieldOrigin.ocr);
      expect(merged.provenance['document_number']?.origin, FieldOrigin.nfcChip);
    });

    test('decodes UTF-8 Arabic DG11 5F0E/raw TLV tags, never transliterates French names, and complements missing Arabic fields from OCR', () {
      // 1. When DG11 exposes UTF-8 Arabic in 5F0E / raw TLV tags ("LAST<<FIRST")
      final withArabicDg11 = CnieJmrtdBridgeSupport.mapJmrtdPayloadToResult({
        'protocolUsed': 'PACE-CAN',
        'dataGroupsRead': ['COM', 'DG1', 'DG11'],
        'documentNumber': '998877665',
        'optionalData1': 'AB123456',
        'primaryIdentifier': 'BENALI',
        'secondaryIdentifier': 'YOUSSEF',
        'dateOfBirth': '950514',
        'dateOfExpiry': '310514',
        'gender': 'MALE',
        'nationality': 'MAR',
        'issuingState': 'MAR',
        'dg11NameOfHolder': 'بنعلي<<يوسف',
        'dg11RawTags': {
          '5F0E': 'بنعلي<<يوسف',
          '5F11': 'سطات',
          '5F42': 'الحي المحمدي<سطات',
        },
      });
      expect(withArabicDg11.firstNameAr.value, 'يوسف');
      expect(withArabicDg11.lastNameAr.value, 'بنعلي');
      expect(withArabicDg11.birthPlaceAr.value, 'سطات');
      expect(withArabicDg11.address.value, 'الحي المحمدي, سطات');

      // 2. When DG11 is protected (6982), Arabic fields stay null (never transliterated)
      //    and Camera OCR complements them with clear NFC vs OCR provenance
      final protectedDg11 = CnieJmrtdBridgeSupport.mapJmrtdPayloadToResult({
        'protocolUsed': 'PACE-CAN',
        'dataGroupsRead': ['COM', 'DG1'],
        'dataGroupReports': [
          {'dg': 'DG1', 'status': 'read', 'statusWord': '9000'},
          {'dg': 'DG11', 'status': 'protected', 'statusWord': '6982'},
        ],
        'documentNumber': '998877665',
        'primaryIdentifier': 'BENALI',
        'secondaryIdentifier': 'YOUSSEF',
        'dateOfBirth': '950514',
        'dateOfExpiry': '310514',
        'gender': 'MALE',
        'nationality': 'MAR',
        'issuingState': 'MAR',
      });
      expect(protectedDg11.firstNameAr.value, isNull);
      expect(protectedDg11.firstNameAr.status, IdentityFieldStatus.protected);
      expect(protectedDg11.lastNameAr.value, isNull);

      final ocrArabic = CnieExtractionBundle(
        record: const CnieDocumentRecord(
          cinNumber: 'AB123456',
          firstNameAr: 'يوسف',
          lastNameAr: 'بنعلي',
          birthPlaceAr: 'سطات',
          address: '14 شارع الحسن الثاني سطات',
          source: 'OCR',
        ),
        generation: CnieCardGeneration.v2,
        provenance: const {
          'cin_number': FieldProvenance(origin: FieldOrigin.ocr),
          'first_name_ar': FieldProvenance(origin: FieldOrigin.ocr),
          'last_name_ar': FieldProvenance(origin: FieldOrigin.ocr),
          'birth_place_ar': FieldProvenance(origin: FieldOrigin.ocr),
          'address': FieldProvenance(origin: FieldOrigin.ocr),
        },
        validationIssues: const [],
      );

      final merged = CnieRecordMerger.mergeAll(
        ocrBundleOverride: ocrArabic,
        nfcResult: protectedDg11,
      )!;
      expect(merged.record.firstNameFr, 'YOUSSEF');
      expect(merged.record.firstNameAr, 'يوسف');
      expect(merged.record.lastNameAr, 'بنعلي');
      expect(merged.record.birthPlaceAr, 'سطات');
      expect(merged.provenance['first_name_fr']?.origin, FieldOrigin.nfcChip);
      expect(merged.provenance['first_name_ar']?.origin, FieldOrigin.ocr);
      expect(merged.provenance['birth_place_ar']?.origin, FieldOrigin.ocr);
    });

    test('decodes UTF-8 Arabic DG11 5F0E/raw TLV tags, never transliterates French names, and complements missing Arabic fields from OCR', () {
      // 1. When DG11 exposes UTF-8 Arabic in 5F0E / raw TLV tags ("LAST<<FIRST")
      final withArabicDg11 = CnieJmrtdBridgeSupport.mapJmrtdPayloadToResult({
        'protocolUsed': 'PACE-CAN',
        'dataGroupsRead': ['COM', 'DG1', 'DG11'],
        'documentNumber': '998877665',
        'optionalData1': 'AB123456',
        'primaryIdentifier': 'BENALI',
        'secondaryIdentifier': 'YOUSSEF',
        'dateOfBirth': '950514',
        'dateOfExpiry': '310514',
        'gender': 'MALE',
        'nationality': 'MAR',
        'issuingState': 'MAR',
        'dg11NameOfHolder': 'بنعلي<<يوسف',
        'dg11RawTags': {
          '5F0E': 'بنعلي<<يوسف',
          '5F11': 'سطات',
          '5F42': 'الحي المحمدي<سطات',
        },
      });
      expect(withArabicDg11.firstNameAr.value, 'يوسف');
      expect(withArabicDg11.lastNameAr.value, 'بنعلي');
      expect(withArabicDg11.birthPlaceAr.value, 'سطات');
      expect(withArabicDg11.address.value, 'الحي المحمدي, سطات');

      // 2. When DG11 is protected (6982), Arabic fields stay null (never transliterated)
      //    and Camera OCR complements them with clear NFC vs OCR provenance
      final protectedDg11 = CnieJmrtdBridgeSupport.mapJmrtdPayloadToResult({
        'protocolUsed': 'PACE-CAN',
        'dataGroupsRead': ['COM', 'DG1'],
        'dataGroupReports': [
          {'dg': 'DG1', 'status': 'read', 'statusWord': '9000'},
          {'dg': 'DG11', 'status': 'protected', 'statusWord': '6982'},
        ],
        'documentNumber': '998877665',
        'primaryIdentifier': 'BENALI',
        'secondaryIdentifier': 'YOUSSEF',
        'dateOfBirth': '950514',
        'dateOfExpiry': '310514',
        'gender': 'MALE',
        'nationality': 'MAR',
        'issuingState': 'MAR',
      });
      expect(protectedDg11.firstNameAr.value, isNull);
      expect(protectedDg11.firstNameAr.status, IdentityFieldStatus.protected);
      expect(protectedDg11.lastNameAr.value, isNull);

      final ocrArabic = CnieExtractionBundle(
        record: const CnieDocumentRecord(
          cinNumber: 'AB123456',
          firstNameAr: 'يوسف',
          lastNameAr: 'بنعلي',
          birthPlaceAr: 'سطات',
          address: '14 شارع الحسن الثاني سطات',
          source: 'OCR',
        ),
        generation: CnieCardGeneration.v2,
        provenance: const {
          'cin_number': FieldProvenance(origin: FieldOrigin.ocr),
          'first_name_ar': FieldProvenance(origin: FieldOrigin.ocr),
          'last_name_ar': FieldProvenance(origin: FieldOrigin.ocr),
          'birth_place_ar': FieldProvenance(origin: FieldOrigin.ocr),
          'address': FieldProvenance(origin: FieldOrigin.ocr),
        },
        validationIssues: const [],
      );

      final merged = CnieRecordMerger.mergeAll(
        ocrBundleOverride: ocrArabic,
        nfcResult: protectedDg11,
      )!;
      expect(merged.record.firstNameFr, 'YOUSSEF');
      expect(merged.record.firstNameAr, 'يوسف');
      expect(merged.record.lastNameAr, 'بنعلي');
      expect(merged.record.birthPlaceAr, 'سطات');
      expect(merged.provenance['first_name_fr']?.origin, FieldOrigin.nfcChip);
      expect(merged.provenance['first_name_ar']?.origin, FieldOrigin.ocr);
      expect(merged.provenance['birth_place_ar']?.origin, FieldOrigin.ocr);
    });

    test('exports EF.COM list, per-DG read/decode statuses, TLV tag metadata without PII, and decoding exceptions in redacted report', () {
      final result = CnieJmrtdBridgeSupport.mapJmrtdPayloadToResult({
        'protocolUsed': 'PACE-CAN',
        'dataGroupsRead': ['COM', 'DG1', 'DG11'],
        'comAdvertisedGroups': ['DG1', 'DG2', 'DG11', 'DG12'],
        'dataGroupReports': [
          {
            'dg': 'DG1',
            'advertisedInCom': true,
            'status': 'read',
            'readStatus': 'read',
            'decodingStatus': 'decoded',
            'statusWord': '9000',
            'byteLength': 95,
            'detail': 'MRZ decoded',
          },
          {
            'dg': 'DG11',
            'advertisedInCom': true,
            'status': 'read',
            'readStatus': 'read',
            'decodingStatus': 'partial',
            'decodingException': 'IllegalArgumentException: custom tag',
            'statusWord': '9000',
            'byteLength': 64,
            'tlvTags': [
              {
                'tag': '5F0E',
                'length': 20,
                'encoding': 'UTF-8',
                'hasArabicUnicode': true,
              },
              {
                'tag': '5F2B',
                'length': 8,
                'encoding': 'ASCII/UTF-8',
                'hasArabicUnicode': false,
              },
            ],
            'detail': 'DG11 (64 B, 2 TLV tags, ArabicUnicode=true)',
          },
          {
            'dg': 'DG2',
            'advertisedInCom': true,
            'status': 'decodingError',
            'readStatus': 'read',
            'decodingStatus': 'failed',
            'decodingException': 'JP2Decoder returned null bitmap',
            'statusWord': '9000',
            'byteLength': 14200,
            'detail': 'DG2 format image/jp2 decode failed',
          },
        ],
        'documentNumber': '998877665',
        'primaryIdentifier': 'BENALI',
        'secondaryIdentifier': 'YOUSSEF',
        'dateOfBirth': '950514',
        'dateOfExpiry': '310514',
        'gender': 'MALE',
        'nationality': 'MAR',
        'issuingState': 'MAR',
        'dg11RawTags': {'5F0E': 'بنعلي<<يوسف', '5F2B': '19950514'},
        'dg12RawTags': {'5F19': 'DGSN MAROC'},
      });

      expect(result.dateOfBirth.value, '1995-05-14');
      expect(result.dateOfBirth.source, 'EF.DG11 (5F2B)');
      expect(result.issuingState, 'DGSN MAROC');

      final report = result.toRedactedDiagnosticSummary();
      expect(report, contains('EF.COM Advertised DGs: DG1, DG2, DG11, DG12'));
      expect(report, contains('readStatus=read, decodingStatus=partial'));
      expect(
        report,
        contains('Tag 5F0E: length=20B, encoding=UTF-8, arabicUnicode=true'),
      );
      expect(report, contains('JP2Decoder returned null bitmap'));
      // Must NEVER contain personal values!
      expect(report, isNot(contains('BENALI')));
      expect(report, isNot(contains('YOUSSEF')));
      expect(report, isNot(contains('بنعلي')));
      expect(report, isNot(contains('998877665')));
    });

    test('exports EF.COM list, per-DG read/decode statuses, TLV tag metadata without PII, and decoding exceptions in redacted report', () {
      final result = CnieJmrtdBridgeSupport.mapJmrtdPayloadToResult({
        'protocolUsed': 'PACE-CAN',
        'dataGroupsRead': ['COM', 'DG1', 'DG11'],
        'comAdvertisedGroups': ['DG1', 'DG2', 'DG11', 'DG12'],
        'dataGroupReports': [
          {
            'dg': 'DG1',
            'advertisedInCom': true,
            'status': 'read',
            'readStatus': 'read',
            'decodingStatus': 'decoded',
            'statusWord': '9000',
            'byteLength': 95,
            'detail': 'MRZ decoded',
          },
          {
            'dg': 'DG11',
            'advertisedInCom': true,
            'status': 'read',
            'readStatus': 'read',
            'decodingStatus': 'partial',
            'decodingException': 'IllegalArgumentException: custom tag',
            'statusWord': '9000',
            'byteLength': 64,
            'tlvTags': [
              {
                'tag': '5F0E',
                'length': 20,
                'encoding': 'UTF-8',
                'hasArabicUnicode': true,
              },
              {
                'tag': '5F2B',
                'length': 8,
                'encoding': 'ASCII/UTF-8',
                'hasArabicUnicode': false,
              },
            ],
            'detail': 'DG11 (64 B, 2 TLV tags, ArabicUnicode=true)',
          },
          {
            'dg': 'DG2',
            'advertisedInCom': true,
            'status': 'decodingError',
            'readStatus': 'read',
            'decodingStatus': 'failed',
            'decodingException': 'JP2Decoder returned null bitmap',
            'statusWord': '9000',
            'byteLength': 14200,
            'detail': 'DG2 format image/jp2 decode failed',
          },
        ],
        'documentNumber': '998877665',
        'primaryIdentifier': 'BENALI',
        'secondaryIdentifier': 'YOUSSEF',
        'dateOfBirth': '950514',
        'dateOfExpiry': '310514',
        'gender': 'MALE',
        'nationality': 'MAR',
        'issuingState': 'MAR',
        'dg11RawTags': {'5F0E': 'بنعلي<<يوسف', '5F2B': '19950514'},
        'dg12RawTags': {'5F19': 'DGSN MAROC'},
      });

      expect(result.dateOfBirth.value, '1995-05-14');
      expect(result.dateOfBirth.source, 'EF.DG11 (5F2B)');
      expect(result.issuingState, 'DGSN MAROC');

      final report = result.toRedactedDiagnosticSummary();
      expect(report, contains('EF.COM Advertised DGs: DG1, DG2, DG11, DG12'));
      expect(report, contains('readStatus=read, decodingStatus=partial'));
      expect(
        report,
        contains('Tag 5F0E: length=20B, encoding=UTF-8, arabicUnicode=true'),
      );
      expect(report, contains('JP2Decoder returned null bitmap'));
      // Must NEVER contain personal values!
      expect(report, isNot(contains('BENALI')));
      expect(report, isNot(contains('YOUSSEF')));
      expect(report, isNot(contains('بنعلي')));
      expect(report, isNot(contains('998877665')));
    });

    test('records DG13 redacted TLV structure, EF.SOD hash verification, protected DG13 (6982), and valid DG2 JPEG bytes', () {
      final withDg13 = CnieJmrtdBridgeSupport.mapJmrtdPayloadToResult({
        'protocolUsed': 'PACE-CAN',
        'dataGroupsRead': ['COM', 'DG1', 'SOD', 'DG2', 'DG13'],
        'comAdvertisedGroups': ['DG1', 'DG2', 'DG11', 'DG12', 'DG13', 'DG14'],
        'dg13SodHashVerified': true,
        'dataGroupReports': [
          {
            'dg': 'DG13',
            'advertisedInCom': true,
            'status': 'read',
            'readStatus': 'read',
            'decodingStatus': 'decoded',
            'statusWord': '9000',
            'byteLength': 148,
            'tlvTags': [
              {
                'tag': 'DF01',
                'length': 32,
                'encoding': 'UTF-8',
                'hasArabicUnicode': true,
              },
            ],
            'detail':
                'DG13 (148 B, 1 TLV tags, ArabicUnicode=true, SOD=verified)',
          },
        ],
        'documentNumber': '998877665',
        'primaryIdentifier': 'BENALI',
        'secondaryIdentifier': 'YOUSSEF',
        'dateOfBirth': '950514',
        'dateOfExpiry': '310514',
        'gender': 'MALE',
        'nationality': 'MAR',
        'issuingState': 'MAR',
        'faceImageBytes': Uint8List.fromList([
          0xFF,
          0xD8,
          0xFF,
          0xE0,
          0x00,
          0x10,
        ]),
        'faceMimeType': 'image/jpeg (decoded from image/jp2)',
      });

      expect(withDg13.dg13SodHashVerified, isTrue);
      expect(withDg13.photoStatus, IdentityFieldStatus.retrieved);
      expect(withDg13.photoBytes, isNotNull);
      expect(withDg13.photoBytes!.sublist(0, 3), equals([0xFF, 0xD8, 0xFF]));

      final report = withDg13.toRedactedDiagnosticSummary();
      expect(report, contains('DG13 EF.SOD Integrity: VERIFIED'));
      expect(
        report,
        contains('Tag DF01: length=32B, encoding=UTF-8, arabicUnicode=true'),
      );

      // Protected DG13 (SW 6982) stops cleanly without fabricating fields
      final protectedDg13 = CnieJmrtdBridgeSupport.mapJmrtdPayloadToResult({
        'protocolUsed': 'PACE-CAN',
        'dataGroupsRead': ['COM', 'DG1'],
        'dataGroupReports': [
          {
            'dg': 'DG13',
            'advertisedInCom': true,
            'status': 'protected',
            'readStatus': 'protected',
            'decodingStatus': 'n/a',
            'statusWord': '6982',
            'detail': 'DG13 is protected by chip access control (SW 6982)',
          },
        ],
        'documentNumber': '998877665',
        'primaryIdentifier': 'BENALI',
        'secondaryIdentifier': 'YOUSSEF',
        'dateOfBirth': '950514',
        'dateOfExpiry': '310514',
      });
      expect(
        protectedDg13.dataGroupReports.first.status,
        DataGroupStatus.protected,
      );
      expect(protectedDg13.firstNameAr.value, isNull);
    });

    test('CnieDg13Parser detects JSON, XML, Key-Value, and Delimited formats without guessing or leaking into redacted logs', () {
      final kv = CnieDg13Parser.parse(
        'الاسم الشخصي: يوسف\n'
        'الاسم العائلي: بنعلي\n'
        'مكان الازدياد: سطات\n'
        'العنوان: 14 شارع الحسن الثاني سطات\n'
        'اسم الأب: محمد بن أحمد\n'
        'اسم الأم: فاطمة بنت علي\n'
        'رقم الحالة المدنية: 123/1995\n',
      );
      expect(kv.format, Dg13Format.keyValue);
      expect(kv.firstNameAr, 'يوسف');
      expect(kv.lastNameAr, 'بنعلي');
      expect(kv.birthPlaceAr, 'سطات');
      expect(kv.address, '14 شارع الحسن الثاني سطات');
      expect(kv.fatherName, 'محمد بن أحمد');
      expect(kv.motherName, 'فاطمة بنت علي');
      expect(kv.civilRegistrationNumber, '123/1995');

      final js = CnieDg13Parser.parse(
        '{"first_name_ar":"يوسف","last_name_ar":"بنعلي","address":"سطات"}',
      );
      expect(js.format, Dg13Format.json);
      expect(js.firstNameAr, 'يوسف');
      expect(js.address, 'سطات');

      final delim = CnieDg13Parser.parse('يوسف|بنعلي|AB123456|سطات');
      expect(delim.format, Dg13Format.delimited);
      expect(delim.delimiter, '|');
      expect(delim.segments.length, 4);
      expect(delim.cinNumber, 'AB123456');
      expect(delim.firstNameAr, isNull);
      final delimReport = delim.toRedactedStructureReport();
      expect(delimReport, contains('Format: delimited'));
      expect(delimReport, contains('unmapped=3'));
      expect(delimReport, isNot(contains('يوسف')));

      final bilingualSemi = CnieDg13Parser.parse(
        'Adresse: 14 Rue Hassan II; العنوان: 14 شارع الحسن الثاني; '
        'Nom du père: MOHAMED; Nom de la mère: FATIMA; '
        'N° d\'état civil: 456/1995; CustomTag: SECRET_VAL',
      );
      expect(bilingualSemi.format, Dg13Format.keyValue);
      expect(bilingualSemi.addressAr, '14 شارع الحسن الثاني');
      expect(bilingualSemi.addressFr, '14 Rue Hassan II');
      expect(bilingualSemi.fatherName, 'MOHAMED');
      expect(bilingualSemi.motherName, 'FATIMA');
      expect(bilingualSemi.civilRegistrationNumber, '456/1995');
      expect(bilingualSemi.unmappedSegments.length, 1);
      final semiReport = bilingualSemi.toRedactedStructureReport();
      expect(semiReport, contains('label="CustomTag"'));
      expect(semiReport, contains('mappedTo=unmapped'));
      expect(semiReport, isNot(contains('SECRET_VAL')));
      expect(semiReport, isNot(contains('MOHAMED')));

      // 5. All 13 confirmed Moroccan CNIE DG13 JSON keys (synthetic data)
      const dg13Json13Keys = '''
{
  "numeroEtatCivil": "0042/1995",
  "nomFr": "BENALI",
  "nomAr": "بنعلي",
  "prenomFr": "YOUSSEF",
  "prenomAr": "يوسف",
  "lieuNaissanceFr": "SETTAT",
  "lieuNaissanceAr": "سطات",
  "adresseFr": "14 RUE HASSAN II SETTAT",
  "adresseAr": "14 شارع الحسن الثاني سطات",
  "filiationPaternelleFr": "MOHAMED BEN AHMED",
  "filiationPaternelleAr": "محمد بن أحمد",
  "filiationMaternelleFr": "FATIMA BENT ALI",
  "filiationMaternelleAr": "فاطمة بنت علي"
}
''';
      final parsed13 = CnieDg13Parser.parse(dg13Json13Keys);
      expect(parsed13.format, Dg13Format.json);
      expect(parsed13.unmappedSegments, isEmpty);
      expect(parsed13.civilRegistrationNumber, '0042/1995');
      expect(parsed13.addressFr, '14 RUE HASSAN II SETTAT');
      expect(parsed13.addressAr, '14 شارع الحسن الثاني سطات');
      expect(parsed13.fatherNameFr, 'MOHAMED BEN AHMED');
      expect(parsed13.fatherNameAr, 'محمد بن أحمد');
      expect(parsed13.motherNameFr, 'FATIMA BENT ALI');
      expect(parsed13.motherNameAr, 'فاطمة بنت علي');

      final mapped13 = CnieJmrtdBridgeSupport.mapJmrtdPayloadToResult({
        'protocolUsed': 'PACE-CAN',
        'dataGroupsRead': ['COM', 'DG1', 'DG2', 'DG13', 'SOD'],
        'dg13SodHashVerified': true,
        'dg13Text': dg13Json13Keys,
        'documentNumber': '998877665',
        'primaryIdentifier': 'BENALI',
        'secondaryIdentifier': 'YOUSSEF',
        'dateOfBirth': '950514',
        'dateOfExpiry': '310514',
        'gender': 'MALE',
        'nationality': 'MAR',
        'issuingState': 'MAR',
      });
      expect(mapped13.civilRegistrationNumber.source, 'EF.DG13');
      expect(mapped13.fatherNameFr.source, 'EF.DG13');
      expect(mapped13.fatherNameAr.source, 'EF.DG13');
      expect(mapped13.motherNameFr.source, 'EF.DG13');
      expect(mapped13.motherNameAr.source, 'EF.DG13');
      expect(mapped13.addressFr.source, 'EF.DG13');
      expect(mapped13.addressAr.source, 'EF.DG13');

      final exportedJson = mapped13.toStandardNfcRecord().toStandardJson();
      expect(exportedJson['civil_registration_number'], '0042/1995');
      expect(exportedJson['address_fr'], '14 RUE HASSAN II SETTAT');
      expect(exportedJson['address_ar'], '14 شارع الحسن الثاني سطات');
      expect(exportedJson['father_name_fr'], 'MOHAMED BEN AHMED');
      expect(exportedJson['father_name_ar'], 'محمد بن أحمد');
      expect(exportedJson['mother_name_fr'], 'FATIMA BENT ALI');
      expect(exportedJson['mother_name_ar'], 'فاطمة بنت علي');
      expect(exportedJson['first_name_ar'], 'يوسف');
      expect(exportedJson['last_name_ar'], 'بنعلي');
      expect(exportedJson['birth_place_ar'], 'سطات');
      expect(exportedJson['source'], 'NFC');

      final merged13 = CnieRecordMerger.mergeAll(nfcResult: mapped13)!;
      expect(
        merged13.provenance['civil_registration_number']?.origin,
        FieldOrigin.nfcChip,
      );
      expect(
        merged13.provenance['father_name_ar']?.origin,
        FieldOrigin.nfcChip,
      );
      expect(
        merged13.provenance['mother_name_fr']?.origin,
        FieldOrigin.nfcChip,
      );

      final redacted13 = mapped13.toRedactedDiagnosticSummary();
      expect(redacted13, isNot(contains('0042/1995')));
      expect(redacted13, isNot(contains('MOHAMED BEN AHMED')));
      expect(redacted13, isNot(contains('فاطمة بنت علي')));

      final mapped = CnieJmrtdBridgeSupport.mapJmrtdPayloadToResult({
        'protocolUsed': 'PACE-CAN',
        'dataGroupsRead': ['COM', 'DG1', 'DG13', 'SOD'],
        'dg13SodHashVerified': true,
        'dg13Text': 'الاسم الشخصي: يوسف\nالاسم العائلي: بنعلي\nالعنوان: 14 شارع الحسن الثاني سطات',
        'documentNumber': '998877665',
        'primaryIdentifier': 'BENALI',
        'secondaryIdentifier': 'YOUSSEF',
        'dateOfBirth': '950514',
        'dateOfExpiry': '310514',
        'gender': 'MALE',
        'nationality': 'MAR',
        'issuingState': 'MAR',
      });
      expect(mapped.firstNameAr.value, 'يوسف');
      expect(mapped.firstNameAr.source, 'EF.DG13');
      expect(mapped.address.value, '14 شارع الحسن الثاني سطات');
      expect(mapped.address.source, 'EF.DG13');
      expect(mapped.dg13RawText, isNotNull);

      final redacted = mapped.toRedactedDiagnosticSummary();
      expect(redacted, isNot(contains('يوسف')));
      expect(redacted, isNot(contains('بنعلي')));
      expect(redacted, isNot(contains('شارع الحسن')));
    });

    test('CnieDg13Parser detects JSON, XML, Key-Value, and Delimited formats without guessing or leaking into redacted logs', () {
      final kv = CnieDg13Parser.parse(
        'الاسم الشخصي: يوسف\n'
        'الاسم العائلي: بنعلي\n'
        'مكان الازدياد: سطات\n'
        'العنوان: 14 شارع الحسن الثاني سطات\n'
        'اسم الأب: محمد بن أحمد\n'
        'اسم الأم: فاطمة بنت علي\n'
        'رقم الحالة المدنية: 123/1995\n',
      );
      expect(kv.format, Dg13Format.keyValue);
      expect(kv.firstNameAr, 'يوسف');
      expect(kv.lastNameAr, 'بنعلي');
      expect(kv.birthPlaceAr, 'سطات');
      expect(kv.address, '14 شارع الحسن الثاني سطات');
      expect(kv.fatherName, 'محمد بن أحمد');
      expect(kv.motherName, 'فاطمة بنت علي');
      expect(kv.civilRegistrationNumber, '123/1995');

      final js = CnieDg13Parser.parse(
        '{"first_name_ar":"يوسف","last_name_ar":"بنعلي","address":"سطات"}',
      );
      expect(js.format, Dg13Format.json);
      expect(js.firstNameAr, 'يوسف');
      expect(js.address, 'سطات');

      final delim = CnieDg13Parser.parse('يوسف|بنعلي|AB123456|سطات');
      expect(delim.format, Dg13Format.delimited);
      expect(delim.delimiter, '|');
      expect(delim.segments.length, 4);
      expect(delim.cinNumber, 'AB123456');
      expect(delim.firstNameAr, isNull);
      final delimReport = delim.toRedactedStructureReport();
      expect(delimReport, contains('Format: delimited'));
      expect(delimReport, contains('unmapped=3'));
      expect(delimReport, isNot(contains('يوسف')));

      final bilingualSemi = CnieDg13Parser.parse(
        'Adresse: 14 Rue Hassan II; العنوان: 14 شارع الحسن الثاني; '
        'Nom du père: MOHAMED; Nom de la mère: FATIMA; '
        'N° d\'état civil: 456/1995; CustomTag: SECRET_VAL',
      );
      expect(bilingualSemi.format, Dg13Format.keyValue);
      expect(bilingualSemi.addressAr, '14 شارع الحسن الثاني');
      expect(bilingualSemi.addressFr, '14 Rue Hassan II');
      expect(bilingualSemi.fatherName, 'MOHAMED');
      expect(bilingualSemi.motherName, 'FATIMA');
      expect(bilingualSemi.civilRegistrationNumber, '456/1995');
      expect(bilingualSemi.unmappedSegments.length, 1);
      final semiReport = bilingualSemi.toRedactedStructureReport();
      expect(semiReport, contains('label="CustomTag"'));
      expect(semiReport, contains('mappedTo=unmapped'));
      expect(semiReport, isNot(contains('SECRET_VAL')));
      expect(semiReport, isNot(contains('MOHAMED')));

      // 5. All 13 confirmed Moroccan CNIE DG13 JSON keys (synthetic data)
      const dg13Json13Keys = '''
{
  "numeroEtatCivil": "0042/1995",
  "nomFr": "BENALI",
  "nomAr": "بنعلي",
  "prenomFr": "YOUSSEF",
  "prenomAr": "يوسف",
  "lieuNaissanceFr": "SETTAT",
  "lieuNaissanceAr": "سطات",
  "adresseFr": "14 RUE HASSAN II SETTAT",
  "adresseAr": "14 شارع الحسن الثاني سطات",
  "filiationPaternelleFr": "MOHAMED BEN AHMED",
  "filiationPaternelleAr": "محمد بن أحمد",
  "filiationMaternelleFr": "FATIMA BENT ALI",
  "filiationMaternelleAr": "فاطمة بنت علي"
}
''';
      final parsed13 = CnieDg13Parser.parse(dg13Json13Keys);
      expect(parsed13.format, Dg13Format.json);
      expect(parsed13.unmappedSegments, isEmpty);
      expect(parsed13.civilRegistrationNumber, '0042/1995');
      expect(parsed13.addressFr, '14 RUE HASSAN II SETTAT');
      expect(parsed13.addressAr, '14 شارع الحسن الثاني سطات');
      expect(parsed13.fatherNameFr, 'MOHAMED BEN AHMED');
      expect(parsed13.fatherNameAr, 'محمد بن أحمد');
      expect(parsed13.motherNameFr, 'FATIMA BENT ALI');
      expect(parsed13.motherNameAr, 'فاطمة بنت علي');

      final mapped13 = CnieJmrtdBridgeSupport.mapJmrtdPayloadToResult({
        'protocolUsed': 'PACE-CAN',
        'dataGroupsRead': ['COM', 'DG1', 'DG2', 'DG13', 'SOD'],
        'dg13SodHashVerified': true,
        'dg13Text': dg13Json13Keys,
        'documentNumber': '998877665',
        'primaryIdentifier': 'BENALI',
        'secondaryIdentifier': 'YOUSSEF',
        'dateOfBirth': '950514',
        'dateOfExpiry': '310514',
        'gender': 'MALE',
        'nationality': 'MAR',
        'issuingState': 'MAR',
      });
      expect(mapped13.civilRegistrationNumber.source, 'EF.DG13');
      expect(mapped13.fatherNameFr.source, 'EF.DG13');
      expect(mapped13.fatherNameAr.source, 'EF.DG13');
      expect(mapped13.motherNameFr.source, 'EF.DG13');
      expect(mapped13.motherNameAr.source, 'EF.DG13');
      expect(mapped13.addressFr.source, 'EF.DG13');
      expect(mapped13.addressAr.source, 'EF.DG13');

      final exportedJson = mapped13.toStandardNfcRecord().toStandardJson();
      expect(exportedJson['civil_registration_number'], '0042/1995');
      expect(exportedJson['address_fr'], '14 RUE HASSAN II SETTAT');
      expect(exportedJson['address_ar'], '14 شارع الحسن الثاني سطات');
      expect(exportedJson['father_name_fr'], 'MOHAMED BEN AHMED');
      expect(exportedJson['father_name_ar'], 'محمد بن أحمد');
      expect(exportedJson['mother_name_fr'], 'FATIMA BENT ALI');
      expect(exportedJson['mother_name_ar'], 'فاطمة بنت علي');
      expect(exportedJson['first_name_ar'], 'يوسف');
      expect(exportedJson['last_name_ar'], 'بنعلي');
      expect(exportedJson['birth_place_ar'], 'سطات');
      expect(exportedJson['source'], 'NFC');

      final merged13 = CnieRecordMerger.mergeAll(nfcResult: mapped13)!;
      expect(
        merged13.provenance['civil_registration_number']?.origin,
        FieldOrigin.nfcChip,
      );
      expect(
        merged13.provenance['father_name_ar']?.origin,
        FieldOrigin.nfcChip,
      );
      expect(
        merged13.provenance['mother_name_fr']?.origin,
        FieldOrigin.nfcChip,
      );

      final redacted13 = mapped13.toRedactedDiagnosticSummary();
      expect(redacted13, isNot(contains('0042/1995')));
      expect(redacted13, isNot(contains('MOHAMED BEN AHMED')));
      expect(redacted13, isNot(contains('فاطمة بنت علي')));

      final mapped = CnieJmrtdBridgeSupport.mapJmrtdPayloadToResult({
        'protocolUsed': 'PACE-CAN',
        'dataGroupsRead': ['COM', 'DG1', 'DG13', 'SOD'],
        'dg13SodHashVerified': true,
        'dg13Text': 'الاسم الشخصي: يوسف\nالاسم العائلي: بنعلي\nالعنوان: 14 شارع الحسن الثاني سطات',
        'documentNumber': '998877665',
        'primaryIdentifier': 'BENALI',
        'secondaryIdentifier': 'YOUSSEF',
        'dateOfBirth': '950514',
        'dateOfExpiry': '310514',
        'gender': 'MALE',
        'nationality': 'MAR',
        'issuingState': 'MAR',
      });
      expect(mapped.firstNameAr.value, 'يوسف');
      expect(mapped.firstNameAr.source, 'EF.DG13');
      expect(mapped.address.value, '14 شارع الحسن الثاني سطات');
      expect(mapped.address.source, 'EF.DG13');
      expect(mapped.dg13RawText, isNotNull);

      final redacted = mapped.toRedactedDiagnosticSummary();
      expect(redacted, isNot(contains('يوسف')));
      expect(redacted, isNot(contains('بنعلي')));
      expect(redacted, isNot(contains('شارع الحسن')));
    });

    test('records DG13 redacted TLV structure, EF.SOD hash verification, protected DG13 (6982), and valid DG2 JPEG bytes', () {
      final withDg13 = CnieJmrtdBridgeSupport.mapJmrtdPayloadToResult({
        'protocolUsed': 'PACE-CAN',
        'dataGroupsRead': ['COM', 'DG1', 'SOD', 'DG2', 'DG13'],
        'comAdvertisedGroups': ['DG1', 'DG2', 'DG11', 'DG12', 'DG13', 'DG14'],
        'dg13SodHashVerified': true,
        'dataGroupReports': [
          {
            'dg': 'DG13',
            'advertisedInCom': true,
            'status': 'read',
            'readStatus': 'read',
            'decodingStatus': 'decoded',
            'statusWord': '9000',
            'byteLength': 148,
            'tlvTags': [
              {
                'tag': 'DF01',
                'length': 32,
                'encoding': 'UTF-8',
                'hasArabicUnicode': true,
              },
            ],
            'detail':
                'DG13 (148 B, 1 TLV tags, ArabicUnicode=true, SOD=verified)',
          },
        ],
        'documentNumber': '998877665',
        'primaryIdentifier': 'BENALI',
        'secondaryIdentifier': 'YOUSSEF',
        'dateOfBirth': '950514',
        'dateOfExpiry': '310514',
        'gender': 'MALE',
        'nationality': 'MAR',
        'issuingState': 'MAR',
        'faceImageBytes': Uint8List.fromList([
          0xFF,
          0xD8,
          0xFF,
          0xE0,
          0x00,
          0x10,
        ]),
        'faceMimeType': 'image/jpeg (decoded from image/jp2)',
      });

      expect(withDg13.dg13SodHashVerified, isTrue);
      expect(withDg13.photoStatus, IdentityFieldStatus.retrieved);
      expect(withDg13.photoBytes, isNotNull);
      expect(withDg13.photoBytes!.sublist(0, 3), equals([0xFF, 0xD8, 0xFF]));

      final report = withDg13.toRedactedDiagnosticSummary();
      expect(report, contains('DG13 EF.SOD Integrity: VERIFIED'));
      expect(
        report,
        contains('Tag DF01: length=32B, encoding=UTF-8, arabicUnicode=true'),
      );

      // Protected DG13 (SW 6982) stops cleanly without fabricating fields
      final protectedDg13 = CnieJmrtdBridgeSupport.mapJmrtdPayloadToResult({
        'protocolUsed': 'PACE-CAN',
        'dataGroupsRead': ['COM', 'DG1'],
        'dataGroupReports': [
          {
            'dg': 'DG13',
            'advertisedInCom': true,
            'status': 'protected',
            'readStatus': 'protected',
            'decodingStatus': 'n/a',
            'statusWord': '6982',
            'detail': 'DG13 is protected by chip access control (SW 6982)',
          },
        ],
        'documentNumber': '998877665',
        'primaryIdentifier': 'BENALI',
        'secondaryIdentifier': 'YOUSSEF',
        'dateOfBirth': '950514',
        'dateOfExpiry': '310514',
      });
      expect(
        protectedDg13.dataGroupReports.first.status,
        DataGroupStatus.protected,
      );
      expect(protectedDg13.firstNameAr.value, isNull);
    });

    test('CnieDg13Parser detects JSON, XML, Key-Value, and Delimited formats without guessing or leaking into redacted logs', () {
      final kv = CnieDg13Parser.parse(
        'الاسم الشخصي: يوسف\n'
        'الاسم العائلي: بنعلي\n'
        'مكان الازدياد: سطات\n'
        'العنوان: 14 شارع الحسن الثاني سطات\n'
        'اسم الأب: محمد بن أحمد\n'
        'اسم الأم: فاطمة بنت علي\n'
        'رقم الحالة المدنية: 123/1995\n',
      );
      expect(kv.format, Dg13Format.keyValue);
      expect(kv.firstNameAr, 'يوسف');
      expect(kv.lastNameAr, 'بنعلي');
      expect(kv.birthPlaceAr, 'سطات');
      expect(kv.address, '14 شارع الحسن الثاني سطات');
      expect(kv.fatherName, 'محمد بن أحمد');
      expect(kv.motherName, 'فاطمة بنت علي');
      expect(kv.civilRegistrationNumber, '123/1995');

      final js = CnieDg13Parser.parse(
        '{"first_name_ar":"يوسف","last_name_ar":"بنعلي","address":"سطات"}',
      );
      expect(js.format, Dg13Format.json);
      expect(js.firstNameAr, 'يوسف');
      expect(js.address, 'سطات');

      final delim = CnieDg13Parser.parse('يوسف|بنعلي|AB123456|سطات');
      expect(delim.format, Dg13Format.delimited);
      expect(delim.delimiter, '|');
      expect(delim.segments.length, 4);
      expect(delim.cinNumber, 'AB123456');
      expect(delim.firstNameAr, isNull);
      final delimReport = delim.toRedactedStructureReport();
      expect(delimReport, contains('Format: delimited'));
      expect(delimReport, contains('unmapped=3'));
      expect(delimReport, isNot(contains('يوسف')));

      final bilingualSemi = CnieDg13Parser.parse(
        'Adresse: 14 Rue Hassan II; العنوان: 14 شارع الحسن الثاني; '
        'Nom du père: MOHAMED; Nom de la mère: FATIMA; '
        'N° d\'état civil: 456/1995; CustomTag: SECRET_VAL',
      );
      expect(bilingualSemi.format, Dg13Format.keyValue);
      expect(bilingualSemi.addressAr, '14 شارع الحسن الثاني');
      expect(bilingualSemi.addressFr, '14 Rue Hassan II');
      expect(bilingualSemi.fatherName, 'MOHAMED');
      expect(bilingualSemi.motherName, 'FATIMA');
      expect(bilingualSemi.civilRegistrationNumber, '456/1995');
      expect(bilingualSemi.unmappedSegments.length, 1);
      final semiReport = bilingualSemi.toRedactedStructureReport();
      expect(semiReport, contains('label="CustomTag"'));
      expect(semiReport, contains('mappedTo=unmapped'));
      expect(semiReport, isNot(contains('SECRET_VAL')));
      expect(semiReport, isNot(contains('MOHAMED')));

      // 5. All 13 confirmed Moroccan CNIE DG13 JSON keys (synthetic data)
      const dg13Json13Keys = '''
{
  "numeroEtatCivil": "0042/1995",
  "nomFr": "BENALI",
  "nomAr": "بنعلي",
  "prenomFr": "YOUSSEF",
  "prenomAr": "يوسف",
  "lieuNaissanceFr": "SETTAT",
  "lieuNaissanceAr": "سطات",
  "adresseFr": "14 RUE HASSAN II SETTAT",
  "adresseAr": "14 شارع الحسن الثاني سطات",
  "filiationPaternelleFr": "MOHAMED BEN AHMED",
  "filiationPaternelleAr": "محمد بن أحمد",
  "filiationMaternelleFr": "FATIMA BENT ALI",
  "filiationMaternelleAr": "فاطمة بنت علي"
}
''';
      final parsed13 = CnieDg13Parser.parse(dg13Json13Keys);
      expect(parsed13.format, Dg13Format.json);
      expect(parsed13.unmappedSegments, isEmpty);
      expect(parsed13.civilRegistrationNumber, '0042/1995');
      expect(parsed13.addressFr, '14 RUE HASSAN II SETTAT');
      expect(parsed13.addressAr, '14 شارع الحسن الثاني سطات');
      expect(parsed13.fatherNameFr, 'MOHAMED BEN AHMED');
      expect(parsed13.fatherNameAr, 'محمد بن أحمد');
      expect(parsed13.motherNameFr, 'FATIMA BENT ALI');
      expect(parsed13.motherNameAr, 'فاطمة بنت علي');

      final mapped13 = CnieJmrtdBridgeSupport.mapJmrtdPayloadToResult({
        'protocolUsed': 'PACE-CAN',
        'dataGroupsRead': ['COM', 'DG1', 'DG2', 'DG13', 'SOD'],
        'dg13SodHashVerified': true,
        'dg13Text': dg13Json13Keys,
        'documentNumber': '998877665',
        'primaryIdentifier': 'BENALI',
        'secondaryIdentifier': 'YOUSSEF',
        'dateOfBirth': '950514',
        'dateOfExpiry': '310514',
        'gender': 'MALE',
        'nationality': 'MAR',
        'issuingState': 'MAR',
      });
      expect(mapped13.civilRegistrationNumber.source, 'EF.DG13');
      expect(mapped13.fatherNameFr.source, 'EF.DG13');
      expect(mapped13.fatherNameAr.source, 'EF.DG13');
      expect(mapped13.motherNameFr.source, 'EF.DG13');
      expect(mapped13.motherNameAr.source, 'EF.DG13');
      expect(mapped13.addressFr.source, 'EF.DG13');
      expect(mapped13.addressAr.source, 'EF.DG13');

      final exportedJson = mapped13.toStandardNfcRecord().toStandardJson();
      expect(exportedJson['civil_registration_number'], '0042/1995');
      expect(exportedJson['address_fr'], '14 RUE HASSAN II SETTAT');
      expect(exportedJson['address_ar'], '14 شارع الحسن الثاني سطات');
      expect(exportedJson['father_name_fr'], 'MOHAMED BEN AHMED');
      expect(exportedJson['father_name_ar'], 'محمد بن أحمد');
      expect(exportedJson['mother_name_fr'], 'FATIMA BENT ALI');
      expect(exportedJson['mother_name_ar'], 'فاطمة بنت علي');
      expect(exportedJson['first_name_ar'], 'يوسف');
      expect(exportedJson['last_name_ar'], 'بنعلي');
      expect(exportedJson['birth_place_ar'], 'سطات');
      expect(exportedJson['source'], 'NFC');

      final merged13 = CnieRecordMerger.mergeAll(nfcResult: mapped13)!;
      expect(
        merged13.provenance['civil_registration_number']?.origin,
        FieldOrigin.nfcChip,
      );
      expect(
        merged13.provenance['father_name_ar']?.origin,
        FieldOrigin.nfcChip,
      );
      expect(
        merged13.provenance['mother_name_fr']?.origin,
        FieldOrigin.nfcChip,
      );

      final redacted13 = mapped13.toRedactedDiagnosticSummary();
      expect(redacted13, isNot(contains('0042/1995')));
      expect(redacted13, isNot(contains('MOHAMED BEN AHMED')));
      expect(redacted13, isNot(contains('فاطمة بنت علي')));

      final mapped = CnieJmrtdBridgeSupport.mapJmrtdPayloadToResult({
        'protocolUsed': 'PACE-CAN',
        'dataGroupsRead': ['COM', 'DG1', 'DG13', 'SOD'],
        'dg13SodHashVerified': true,
        'dg13Text': 'الاسم الشخصي: يوسف\nالاسم العائلي: بنعلي\nالعنوان: 14 شارع الحسن الثاني سطات',
        'documentNumber': '998877665',
        'primaryIdentifier': 'BENALI',
        'secondaryIdentifier': 'YOUSSEF',
        'dateOfBirth': '950514',
        'dateOfExpiry': '310514',
        'gender': 'MALE',
        'nationality': 'MAR',
        'issuingState': 'MAR',
      });
      expect(mapped.firstNameAr.value, 'يوسف');
      expect(mapped.firstNameAr.source, 'EF.DG13');
      expect(mapped.address.value, '14 شارع الحسن الثاني سطات');
      expect(mapped.address.source, 'EF.DG13');
      expect(mapped.dg13RawText, isNotNull);

      final redacted = mapped.toRedactedDiagnosticSummary();
      expect(redacted, isNot(contains('يوسف')));
      expect(redacted, isNot(contains('بنعلي')));
      expect(redacted, isNot(contains('شارع الحسن')));
    });
  });

  group('Auto NFC / CNIE v1 inspection (credential-free)', () {
    test(
      'starts NFC wait without CAN, MRZ, camera, or barcode input',
      () async {
        final nfcService = _FakeNfcService(NfcHardwareStatus.enabled);
        final apduService = ApduService();
        final controller = NfcLabController(
          nfcService: nfcService,
          apduService: apduService,
        );

        await controller.startAutoNfcInspectionFlow(
          ownerAuthorizationConfirmed: true,
          cardTimeout: const Duration(seconds: 5),
        );

        expect(controller.canAuthStatus, CnieCanAuthStatus.waitingForCard);
        expect(controller.isWaitingForAutoInspectCard, isTrue);
        expect(nfcService.started, isTrue);

        await controller.cancelAutoNfcInspectionFlow();
        controller.dispose();
      },
    );

    test('classifies non-ISO-DEP tag cleanly', () async {
      final nfcService = _FakeNfcService(NfcHardwareStatus.enabled);
      final apduService = ApduService();
      final controller = NfcLabController(
        nfcService: nfcService,
        apduService: apduService,
      );

      await controller.startAutoNfcInspectionFlow(
        ownerAuthorizationConfirmed: true,
      );

      await nfcService.simulateDiscoveredCard(
        DiscoveredCard(
          technicalInfo: CardTechnicalInfo(
            detectedAt: DateTime.utc(2026, 12, 25),
            technologies: const [
              'android.nfc.tech.NfcA',
              'android.nfc.tech.MifareClassic',
            ],
            isIsoDepSupported: false,
            tagId: Uint8List.fromList([0x04, 0x11, 0x22, 0x33]),
          ),
          isoDepLink: null,
        ),
      );

      final report = controller.autoInspectionReport;
      expect(report, isNotNull);
      expect(report!.diagnosis, AutoNfcDiagnosis.notIsoDep);
      expect(report.supportsCredentialFreeAuth, isFalse);
      expect(
        report.toRedactedDiagnosticReport(),
        contains('ISO-DEP Supported: NO'),
      );
      controller.dispose();
    });

    test('classifies CNIE v1 / proprietary applet with EF.DIR AIDs and reports official SDK requirement', () async {
      final nfcService = _FakeNfcService(NfcHardwareStatus.enabled);
      final apduService = ApduService();
      final controller = NfcLabController(
        nfcService: nfcService,
        apduService: apduService,
      );

      // EF.DIR containing template 61 -> AID 4F (synthetic A0000000010203)
      final efDirBytes = Uint8List.fromList([
        0x61,
        0x09,
        0x4F,
        0x07,
        0xA0,
        0x00,
        0x00,
        0x00,
        0x01,
        0x02,
        0x03,
      ]);

      final fakeLink = _ProtocolTestLink((cmd) {
        // SELECT MF (3F00)
        if (cmd.length >= 7 &&
            cmd[1] == 0xA4 &&
            cmd[2] == 0x00 &&
            cmd[5] == 0x3F &&
            cmd[6] == 0x00) {
          return Uint8List.fromList([0x90, 0x00]);
        }
        // SELECT EF.CardAccess (011C) -> 6A82 not found
        if (cmd.length >= 7 &&
            cmd[1] == 0xA4 &&
            cmd[2] == 0x02 &&
            cmd[5] == 0x01 &&
            cmd[6] == 0x1C) {
          return Uint8List.fromList([0x6A, 0x82]);
        }
        // SELECT EF.DIR (2F00) -> 9000
        if (cmd.length >= 7 &&
            cmd[1] == 0xA4 &&
            cmd[2] == 0x02 &&
            cmd[5] == 0x2F &&
            cmd[6] == 0x00) {
          return Uint8List.fromList([0x90, 0x00]);
        }
        // READ BINARY for EF.DIR
        if (cmd.length >= 5 && cmd[1] == 0xB0) {
          final offset = ((cmd[2] & 0x7F) << 8) | cmd[3];
          final le = cmd[4];
          final end = (offset + le).clamp(0, efDirBytes.length);
          return Uint8List.fromList([
            ...efDirBytes.sublist(offset, end),
            0x90,
            0x00,
          ]);
        }
        // SELECT ICAO eMRTD Applet -> 6A82 not found (proprietary CNIE v1)
        if (cmd.length >= 5 && cmd[1] == 0xA4 && cmd[2] == 0x04) {
          return Uint8List.fromList([0x6A, 0x82]);
        }
        return Uint8List.fromList([0x6D, 0x00]);
      });

      await controller.startAutoNfcInspectionFlow(
        ownerAuthorizationConfirmed: true,
      );

      await nfcService.simulateDiscoveredCard(
        DiscoveredCard(
          technicalInfo: CardTechnicalInfo(
            detectedAt: DateTime.utc(2026, 12, 25),
            technologies: const [
              'android.nfc.tech.IsoDep',
              'android.nfc.tech.NfcA',
            ],
            isIsoDepSupported: true,
            tagId: Uint8List.fromList([0x04, 0xAA, 0xBB, 0xCC]),
            maxTransceiveLength: 65279,
          ),
          isoDepLink: fakeLink,
        ),
      );

      final report = controller.autoInspectionReport;
      expect(report, isNotNull);
      expect(report!.diagnosis, AutoNfcDiagnosis.proprietaryCnieV1OrOther);
      expect(report.supportsCredentialFreeAuth, isFalse);
      expect(report.supportsPaceCan, isFalse);
      expect(report.supportsBacMrz, isFalse);
      expect(report.probeResult?.efDirApplicationIds, ['A0000000010203']);
      expect(report.probeResult?.icaoAppletStatusWord, '6A82');
      expect(report.requiredCredentialOrSdkEn, contains('CNIE v1'));
      controller.dispose();
    });

    test('classifies BAC-MRZ and PACE cards accurately without guessing credentials', () {
      final info = CardTechnicalInfo(
        detectedAt: DateTime.utc(2026, 12, 25),
        technologies: const ['android.nfc.tech.IsoDep'],
        isIsoDepSupported: true,
      );

      final bacProbe = CnieProtocolProbeResult(
        probedAt: DateTime.utc(2026, 12, 25),
        masterFileStatusWord: '9000',
        cardAccessFound: false,
        cardAccessStatusWord: '6A82',
        paceCapabilities: const [],
        icaoAppletSelected: true,
        icaoAppletStatusWord: '9000',
        dg1UnauthenticatedStatusWord: '6982',
        summary: 'BAC required',
      );
      final bacReport = CnieService.buildAutoInspectionReport(
        cardInfo: info,
        probe: bacProbe,
      );
      expect(bacReport.diagnosis, AutoNfcDiagnosis.bacMrzRequired);
      expect(bacReport.supportsCredentialFreeAuth, isFalse);
      expect(bacReport.supportsBacMrz, isTrue);

      final paceProbe = CnieProtocolProbeResult(
        probedAt: DateTime.utc(2026, 12, 25),
        masterFileStatusWord: '9000',
        cardAccessFound: true,
        cardAccessStatusWord: '9000',
        cardAccessRawLength: 32,
        paceCapabilities: const [
          PaceCapabilityInfo(
            oid: '0.4.0.127.0.7.2.2.4.3.4',
            version: 2,
            parameterId: 13,
            displayName: 'PACE-ECDH-IM-AES-CBC-CMAC-256',
            isSupportedByClient: false,
          ),
        ],
        icaoAppletSelected: true,
        icaoAppletStatusWord: '9000',
        dg1UnauthenticatedStatusWord: '6982',
        summary: 'PACE required',
      );
      final paceReport = CnieService.buildAutoInspectionReport(
        cardInfo: info,
        probe: paceProbe,
      );
      expect(paceReport.diagnosis, AutoNfcDiagnosis.paceCanOrMrzRequired);
      expect(paceReport.supportsCredentialFreeAuth, isFalse);
      expect(paceReport.supportsPaceCan, isTrue);
      expect(paceReport.supportsPaceMrz, isTrue);
    });

    test(
      'maps native performance timings and batches APDU log entries cleanly',
      () {
        final mapped = CnieJmrtdBridgeSupport.mapJmrtdPayloadToResult({
          'protocolUsed': 'PACE-CAN',
          'dataGroupsRead': ['COM', 'DG1', 'SOD', 'DG13', 'DG2'],
          'documentNumber': '998877665',
          'primaryIdentifier': 'BENALI',
          'secondaryIdentifier': 'YOUSSEF',
          'dateOfBirth': '950514',
          'dateOfExpiry': '310514',
          'gender': 'MALE',
          'nationality': 'MAR',
          'issuingState': 'MAR',
          'timings': {
            'paceAuthMs': 420,
            'dataGroupReadMs': {
              'COM': 28,
              'DG1': 35,
              'SOD': 95,
              'DG13': 78,
              'DG2': 610,
            },
            'dg2DecodeMs': 45,
            'totalNativeReadMs': 1311,
          },
        });

        expect(mapped.performanceMetrics, isNotNull);
        expect(mapped.performanceMetrics!.paceAuthMs, 420);
        expect(mapped.performanceMetrics!.dataGroupReadMs['DG13'], 78);
        expect(mapped.performanceMetrics!.dg2DecodeMs, 45);
        expect(mapped.performanceMetrics!.totalScanMs, 1311);
        final redacted = mapped.toRedactedDiagnosticSummary();
        expect(redacted, contains('PACE Auth: 420ms'));
        expect(redacted, contains('DG2 Photo Decode: 45ms'));

        final apduService = ApduService();
        var notifyCount = 0;
        apduService.onLogsChanged = () => notifyCount++;
        apduService.recordExternalExchanges([
          {
            'commandBytes': Uint8List.fromList([0x00, 0xA4, 0x00, 0x00]),
            'responseBytes': Uint8List.fromList([0x90, 0x00]),
            'label': 'JMRTD (PACE-CAN)',
            'redactCommandData': false,
            'redactResponseData': false,
            'secureMessagingWrapped': false,
          },
          {
            'commandBytes': Uint8List.fromList([0x00, 0xB0, 0x00, 0x00, 0x04]),
            'responseBytes': Uint8List.fromList([0x01, 0x02, 0x90, 0x00]),
            'label': 'JMRTD (PACE-CAN)',
            'redactCommandData': false,
            'redactResponseData': true,
            'secureMessagingWrapped': false,
          },
        ]);
        expect(apduService.logs.length, 2);
        expect(notifyCount, 0); // Coalesced via 60ms timer
        apduService.dispose();
      },
    );

    test(
      'maps native performance timings and batches APDU log entries cleanly',
      () {
        final mapped = CnieJmrtdBridgeSupport.mapJmrtdPayloadToResult({
          'protocolUsed': 'PACE-CAN',
          'dataGroupsRead': ['COM', 'DG1', 'SOD', 'DG13', 'DG2'],
          'documentNumber': '998877665',
          'primaryIdentifier': 'BENALI',
          'secondaryIdentifier': 'YOUSSEF',
          'dateOfBirth': '950514',
          'dateOfExpiry': '310514',
          'gender': 'MALE',
          'nationality': 'MAR',
          'issuingState': 'MAR',
          'timings': {
            'paceAuthMs': 420,
            'dataGroupReadMs': {
              'COM': 28,
              'DG1': 35,
              'SOD': 95,
              'DG13': 78,
              'DG2': 610,
            },
            'dg2DecodeMs': 45,
            'totalNativeReadMs': 1311,
          },
        });

        expect(mapped.performanceMetrics, isNotNull);
        expect(mapped.performanceMetrics!.paceAuthMs, 420);
        expect(mapped.performanceMetrics!.dataGroupReadMs['DG13'], 78);
        expect(mapped.performanceMetrics!.dg2DecodeMs, 45);
        expect(mapped.performanceMetrics!.totalScanMs, 1311);
        final redacted = mapped.toRedactedDiagnosticSummary();
        expect(redacted, contains('PACE Auth: 420ms'));
        expect(redacted, contains('DG2 Photo Decode: 45ms'));

        final apduService = ApduService();
        var notifyCount = 0;
        apduService.onLogsChanged = () => notifyCount++;
        apduService.recordExternalExchanges([
          {
            'commandBytes': Uint8List.fromList([0x00, 0xA4, 0x00, 0x00]),
            'responseBytes': Uint8List.fromList([0x90, 0x00]),
            'label': 'JMRTD (PACE-CAN)',
            'redactCommandData': false,
            'redactResponseData': false,
            'secureMessagingWrapped': false,
          },
          {
            'commandBytes': Uint8List.fromList([0x00, 0xB0, 0x00, 0x00, 0x04]),
            'responseBytes': Uint8List.fromList([0x01, 0x02, 0x90, 0x00]),
            'label': 'JMRTD (PACE-CAN)',
            'redactCommandData': false,
            'redactResponseData': true,
            'secureMessagingWrapped': false,
          },
        ]);
        expect(apduService.logs.length, 2);
        expect(notifyCount, 0); // Coalesced via 60ms timer
        apduService.dispose();
      },
    );
  });
}
