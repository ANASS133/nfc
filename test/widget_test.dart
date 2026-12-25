import 'package:annex/main.dart';
import 'package:annex/models/cnie_models.dart';
import 'package:annex/models/cnie_ocr_models.dart';
import 'package:annex/models/nfc_status.dart';
import 'package:annex/screens/cnie_nfc_can_screen.dart';
import 'package:annex/screens/scan_workspace_screen.dart';
import 'package:annex/services/annexe_controller.dart';
import 'package:annex/services/annexe_token_store.dart';
import 'package:annex/services/cnie_scan_controller.dart';
import 'package:annex/services/locale_controller.dart';
import 'package:annex/services/nfc_lab_controller.dart';
import 'package:annex/services/nfc_service.dart';
import 'package:annex/widgets/digital_cnie_card.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

final class _TestNfcService extends NfcService {
  @override
  Future<NfcHardwareStatus> checkAvailability() async =>
      NfcHardwareStatus.enabled;

  @override
  void listenToAdapterChanges(
    void Function(NfcHardwareStatus status) onChange,
  ) {}

  @override
  Future<void> startScanning({
    required Future<void> Function(DiscoveredCard card) onCardDiscovered,
    required void Function(String message) onError,
  }) async {}

  @override
  Future<void> stopScanning() async {}
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets(
    'Simplified 2-tab app defaults to Arabic RTL, switches live to French LTR preserving CAN & CIN, and opens Lab from AppBar',
    (WidgetTester tester) async {
      final nfcController = NfcLabController(nfcService: _TestNfcService());
      final scanController = CnieScanController(nfcController: nfcController);
      final annexeController = AnnexeController(
        tokenStore: MemoryAnnexeTokenStore(),
      );
      final localeController = LocaleController();

      // Pre-populate a scanned CIN to verify language switch preserves scan data & keeps CIN unchanged.
      scanController.updateFieldManually('cin_number', 'AB123456');

      await tester.pumpWidget(
        CnieNfcLabApp(
          nfcController: nfcController,
          scanController: scanController,
          annexeController: annexeController,
          localeController: localeController,
          requireAuthentication: false,
        ),
      );
      await tester.pumpAndSettle();

      // 1. Default locale is Arabic (RTL) with permanent switcher visible in AppBar.
      expect(localeController.locale.languageCode, 'ar');
      expect(find.text('العربية'), findsOneWidget);
      expect(find.text('Français'), findsOneWidget);
      expect(
        Directionality.of(tester.element(find.byType(ScanWorkspaceScreen))),
        TextDirection.rtl,
      );
      expect(find.byType(CnieNfcCanPanel), findsOneWidget);

      // 2. Type 6-digit code in OTP field, then switch live to French.
      final canInput = find.descendant(
        of: find.byType(CnieNfcCanPanel),
        matching: find.byType(TextField),
      );
      await tester.enterText(canInput, '482910');
      await tester.pumpAndSettle();

      // Switch to French via AppBar segmented switcher — instant, preserves mode, CAN, & CIN!
      await tester.tap(find.text('Français'));
      await tester.pumpAndSettle();

      expect(localeController.locale.languageCode, 'fr');
      expect(
        Directionality.of(tester.element(find.byType(CnieNfcCanPanel))),
        TextDirection.ltr,
      );
      expect(find.text('Lecture sans contact'), findsOneWidget);
      final fieldWidget = tester.widget<TextField>(canInput);
      expect(fieldWidget.controller?.text, '482910');

      // Tapping Lire la carte starts NFC wait directly without citizen consent gate
      await tester.ensureVisible(find.text('Lire la carte'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Lire la carte'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.text('Consentement requis'), findsNothing);
      expect(nfcController.canAuthStatus, CnieCanAuthStatus.waitingForCard);
      await nfcController.cancelCanAuthenticationFlow();
      await tester.pumpAndSettle();

      // 3. Verify Aperçu modal opens cleanly and preserves extracted CIN
      final scanScrollable = find
          .descendant(
            of: find.byType(ScanWorkspaceScreen),
            matching: find.byType(Scrollable),
          )
          .first;
      await tester.scrollUntilVisible(
        find.text('Aperçu'),
        250,
        scrollable: scanScrollable,
      );
      await tester.ensureVisible(find.text('Aperçu'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Aperçu'));
      await tester.pumpAndSettle();
      expect(find.textContaining('"cin_number": "AB123456"'), findsOneWidget);
      await tester.tap(find.text('Fermer'));
      await tester.pumpAndSettle();

      // 4. Verify Annexe Backend tab (Tab 2) shows clean Annexe Digitalisee sign-in card
      await tester.tap(find.text('Annexe'));
      await tester.pumpAndSettle();
      expect(find.text('Annexe Digitalisee'), findsOneWidget);

      // 5. Open Lab Diagnostics from the AppBar wrench/tune icon
      await tester.tap(find.byIcon(Icons.tune_outlined));
      await tester.pumpAndSettle();
      expect(find.text('Aucune carte détectée'), findsOneWidget);

      await tester.tap(find.text('APDU (0)'));
      await tester.pumpAndSettle();
      expect(find.text('Commandes lecture seule documentées'), findsOneWidget);
      expect(find.text('Debug ROI'), findsNothing);

      // 6. Verify SharedPreferences persisted 'fr' for next app launch
      final reloadedLocale = LocaleController();
      await reloadedLocale.loadSavedLocale();
      expect(reloadedLocale.locale.languageCode, 'fr');

      reloadedLocale.dispose();
      localeController.dispose();
      scanController.dispose();
      nfcController.dispose();
      annexeController.dispose();
    },
  );

  testWidgets(
    'Renders without overflow on tablet landscape split-screen & phone portrait in Arabic RTL and French LTR',
    (WidgetTester tester) async {
      final nfcController = NfcLabController(nfcService: _TestNfcService());
      final scanController = CnieScanController(nfcController: nfcController);
      final annexeController = AnnexeController(
        tokenStore: MemoryAnnexeTokenStore(),
      );
      final localeController = LocaleController();

      for (final size in const [Size(412, 915), Size(1200, 750)]) {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;

        await tester.pumpWidget(
          CnieNfcLabApp(
            nfcController: nfcController,
            scanController: scanController,
            annexeController: annexeController,
            localeController: localeController,
          ),
        );
        await tester.pumpAndSettle();

        // Arabic RTL check
        await localeController.setLocale(const Locale('ar'));
        await tester.pumpAndSettle();
        final arErr = tester.takeException();
        expect(
          arErr,
          isNull,
          reason:
              'AR $size: ${arErr is FlutterError ? arErr.toStringDeep() : arErr}',
        );

        // French LTR check
        await localeController.setLocale(const Locale('fr'));
        await tester.pumpAndSettle();
        final frErr = tester.takeException();
        expect(
          frErr,
          isNull,
          reason:
              'FR $size: ${frErr is FlutterError ? frErr.toStringDeep() : frErr}',
        );
      }

      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      localeController.dispose();
      scanController.dispose();
      nfcController.dispose();
      annexeController.dispose();
    },
  );

  testWidgets(
    'PACE-CAN UI displays ONLY 6-digit CAN (never MRZ fields), starts NFC wait without MRZ, and isolates PACE-MRZ & BAC-MRZ',
    (WidgetTester tester) async {
      final nfcController = NfcLabController(nfcService: _TestNfcService());
      final scanController = CnieScanController(nfcController: nfcController);
      final annexeController = AnnexeController(
        tokenStore: MemoryAnnexeTokenStore(),
      );
      final localeController = LocaleController();

      // Confirm cardholder authorization upfront so Read CNIE proceeds directly to validation & NFC wait
      scanController.setOwnerAuthorizationConfirmed(true);

      await tester.pumpWidget(
        CnieNfcLabApp(
          nfcController: nfcController,
          scanController: scanController,
          annexeController: annexeController,
          localeController: localeController,
          requireAuthentication: false,
        ),
      );
      await tester.pumpAndSettle();

      // Switch to French for clear label assertions
      await tester.tap(find.text('Français'));
      await tester.pumpAndSettle();

      // 1. Default 6-digit code mode hides technical protocol jargon
      expect(find.text('Utiliser les infos de la carte'), findsOneWidget);

      // 2. In 6-digit mode, ONLY the 1 CAN TextField exists — ZERO MRZ fields are rendered!
      final panelFields = find.descendant(
        of: find.byType(CnieNfcCanPanel),
        matching: find.byType(TextField),
      );
      expect(panelFields, findsOneWidget);
      expect(find.text('N° de carte'), findsNothing);
      expect(find.text('Date de naissance (AAAA-MM-JJ)'), findsNothing);
      expect(find.text("Date d'expiration (AAAA-MM-JJ)"), findsNothing);

      // 3. Enter valid 6-digit CAN and tap "Lire la carte" -> enters waitingForCard with ZERO MRZ validation
      await tester.enterText(panelFields, '482910');
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Lire la carte'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Lire la carte'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(nfcController.canAuthStatus, CnieCanAuthStatus.waitingForCard);
      expect(nfcController.lastAttemptedMethod, CnieAuthMethod.paceCan);
      expect(find.text('N° de carte'), findsNothing);

      // Cancel wait before switching modes
      await nfcController.cancelCanAuthenticationFlow();
      await tester.pumpAndSettle();

      // 4. Switch explicitly to 3-field mode -> ONLY the 3 card fields are rendered (no 6-digit box)
      await tester.ensureVisible(find.text('Utiliser les infos de la carte'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Utiliser les infos de la carte'));
      await tester.pumpAndSettle();

      expect(panelFields, findsNWidgets(3));
      expect(find.text('N° de carte'), findsOneWidget);
      expect(find.text('Date de naissance (AAAA-MM-JJ)'), findsOneWidget);
      expect(find.text("Date d'expiration (AAAA-MM-JJ)"), findsOneWidget);

      // Submitting empty fields triggers invalidMrz (never invalidCan)
      await tester.ensureVisible(find.text('Lire la carte'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Lire la carte'));
      await tester.pumpAndSettle();
      expect(nfcController.canAuthStatus, CnieCanAuthStatus.invalidMrz);

      // 5. Switch explicitly to legacy mode, fill the 3 fields, and start without needing 6-digit code
      await tester.ensureVisible(find.text('Mode carte ancienne'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Mode carte ancienne'));
      await tester.pumpAndSettle();

      await tester.enterText(panelFields.at(0), 'AB123456');
      await tester.enterText(panelFields.at(1), '1995-05-14');
      await tester.enterText(panelFields.at(2), '2031-05-14');
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('Lire la carte'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Lire la carte'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(nfcController.canAuthStatus, CnieCanAuthStatus.waitingForCard);
      expect(nfcController.lastAttemptedMethod, CnieAuthMethod.bacMrz);

      await nfcController.cancelCanAuthenticationFlow();
      await tester.pumpAndSettle();
      localeController.dispose();
      scanController.dispose();
      nfcController.dispose();
      annexeController.dispose();
    },
  );

  testWidgets(
    'Auto NFC / CNIE v1 mode starts NFC detection without CAN, MRZ, or camera input in Arabic and French',
    (WidgetTester tester) async {
      final nfcController = NfcLabController(nfcService: _TestNfcService());
      final scanController = CnieScanController(nfcController: nfcController);
      final annexeController = AnnexeController(
        tokenStore: MemoryAnnexeTokenStore(),
      );
      final localeController = LocaleController();

      scanController.setOwnerAuthorizationConfirmed(true);

      await tester.pumpWidget(
        CnieNfcLabApp(
          nfcController: nfcController,
          scanController: scanController,
          annexeController: annexeController,
          localeController: localeController,
          requireAuthentication: false,
        ),
      );
      await tester.pumpAndSettle();

      // Switch to French
      await tester.tap(find.text('Français'));
      await tester.pumpAndSettle();

      // Switch to Auto NFC / CNIE v1 mode
      await tester.tap(find.text('Auto NFC / CNIE v1'));
      await tester.pumpAndSettle();

      // Zero TextFields (no CAN, no MRZ)
      final panelFields = find.descendant(
        of: find.byType(CnieNfcCanPanel),
        matching: find.byType(TextField),
      );
      expect(panelFields, findsNothing);

      // Start Auto NFC without any credentials
      await tester.ensureVisible(find.text('Démarrer Auto NFC'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Démarrer Auto NFC'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(nfcController.canAuthStatus, CnieCanAuthStatus.waitingForCard);
      expect(nfcController.isWaitingForAutoInspectCard, isTrue);

      // Switch live to Arabic RTL while preserving screen
      await tester.tap(find.text('العربية'));
      await tester.pumpAndSettle();
      expect(find.text('NFC تلقائي / الجيل 1'), findsOneWidget);

      await nfcController.cancelAutoNfcInspectionFlow();
      await tester.pumpAndSettle();
      localeController.dispose();
      scanController.dispose();
      nfcController.dispose();
      annexeController.dispose();
    },
  );

  testWidgets(
    'App-launch AuthScreen displays Annexe Digitalisee sign-in, supports Arabic/French, and enters offline NFC mode',
    (WidgetTester tester) async {
      final nfcController = NfcLabController(nfcService: _TestNfcService());
      final scanController = CnieScanController(nfcController: nfcController);
      final annexeController = AnnexeController(
        tokenStore: MemoryAnnexeTokenStore(),
      );
      final localeController = LocaleController();

      await tester.pumpWidget(
        CnieNfcLabApp(
          nfcController: nfcController,
          scanController: scanController,
          annexeController: annexeController,
          localeController: localeController,
          requireAuthentication: true,
        ),
      );
      await tester.pumpAndSettle();

      // Starts on AuthScreen in Arabic RTL by default
      expect(find.text('Annexe Digitalisee'), findsOneWidget);
      expect(find.text('وضع NFC بدون اتصال'), findsOneWidget);
      expect(find.byType(CnieNfcCanPanel), findsNothing);

      // Switch to French LTR on AuthScreen
      await tester.ensureVisible(find.text('Français'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Français'));
      await tester.pumpAndSettle();
      expect(find.text('Mode NFC hors ligne'), findsOneWidget);

      // Enter Offline NFC Mode -> enters CnieMainShell with sign-in icon in AppBar
      await tester.ensureVisible(find.text('Mode NFC hors ligne'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Mode NFC hors ligne'));
      await tester.pumpAndSettle();

      expect(find.byType(CnieNfcCanPanel), findsOneWidget);
      expect(find.byIcon(Icons.login_rounded), findsOneWidget);

      // Tapping sign-in icon returns to AuthScreen
      await tester.tap(find.byIcon(Icons.login_rounded));
      await tester.pumpAndSettle();
      expect(find.text('Annexe Digitalisee'), findsOneWidget);

      localeController.dispose();
      scanController.dispose();
      nfcController.dispose();
      annexeController.dispose();
    },
  );

  testWidgets(
    'DigitalCnieCard renders bilingual Recto fields, flips smoothly to Verso, and fits phone & tablet sizes',
    (WidgetTester tester) async {
      const syntheticRecord = CnieDocumentRecord(
        cinNumber: 'AB123456',
        firstNameFr: 'Youssef',
        lastNameFr: 'Benali',
        firstNameAr: 'يوسف',
        lastNameAr: 'بنعلي',
        birthDate: '1995-05-14',
        birthPlaceFr: 'Settat',
        birthPlaceAr: 'سطات',
        expiryDate: '2031-05-14',
        gender: 'M',
        addressFr: '14 Av Hassan II Settat',
        addressAr: '14 شارع الحسن الثاني سطات',
        fatherNameFr: 'Mohammed',
        fatherNameAr: 'محمد',
        motherNameFr: 'Fatima',
        motherNameAr: 'فاطمة',
        civilRegistrationNumber: '123/1995',
        source: 'NFC',
      );

      for (final size in [const Size(360, 780), const Size(1100, 760)]) {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: DigitalCnieCard(
                  key: ValueKey(size),
                  record: syntheticRecord,
                  isVerified: true,
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('APERÇU NUMÉRIQUE — معاينة رقمية'), findsOneWidget);
        expect(find.text('RECTO'), findsOneWidget);
        expect(find.text('YOUSSEF'), findsOneWidget);
        expect(find.text('BENALI'), findsOneWidget);
        expect(find.text('يوسف'), findsOneWidget);
        expect(find.text('بنعلي'), findsOneWidget);
        expect(find.text('14/05/1995'), findsOneWidget);
        expect(find.text('à SETTAT'), findsOneWidget);
        expect(find.text('ب سطات'), findsOneWidget);
        expect(find.text('AB123456'), findsOneWidget);
        expect(find.text('14/05/2031'), findsOneWidget);

        // Flip to Verso
        await tester.tap(find.text('Verso • الوجه الخلفي'));
        await tester.pumpAndSettle();

        expect(find.text('VERSO'), findsOneWidget);
        expect(find.text('14 Av Hassan II Settat'), findsOneWidget);
        expect(find.text('14 شارع الحسن الثاني سطات'), findsOneWidget);
        expect(find.text('MOHAMMED'), findsOneWidget);
        expect(find.text('محمد'), findsOneWidget);
        expect(find.text('FATIMA'), findsOneWidget);
        expect(find.text('فاطمة'), findsOneWidget);
        expect(find.text('123/1995'), findsOneWidget);

        expect(tester.takeException(), isNull);
      }

      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    },
  );
}
