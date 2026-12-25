import 'dart:async';

import 'package:annex/models/apdu_models.dart';
import 'package:annex/models/card_technical_info.dart';
import 'package:annex/models/cnie_models.dart';
import 'package:annex/models/nfc_status.dart';
import 'package:annex/services/apdu_service.dart';
import 'package:annex/services/cnie_service.dart';
import 'package:annex/services/nfc_service.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Focused controller for Android NFC hardware, ISO-DEP scanning, APDU Console,
/// non-invasive CNIE protocol probing, and authorized PACE/BAC chip reading.
class NfcLabController extends ChangeNotifier {
  NfcLabController({
    NfcService? nfcService,
    ApduService? apduService,
    CnieService? cnieService,
  }) : _nfcService = nfcService ?? NfcService(),
       _apduService = apduService ?? ApduService() {
    _cnieService = cnieService ?? CnieService(_apduService);
    _apduService.onLogsChanged = notifyListeners;
    _nfcService.onNativeApduLog =
        ({
          required Uint8List commandBytes,
          required Uint8List responseBytes,
          required String label,
          required bool redactCommandData,
          required bool redactResponseData,
          required bool secureMessagingWrapped,
        }) {
          _apduService.recordExternalExchange(
            commandBytes: commandBytes,
            responseBytes: responseBytes,
            label: label,
            redactCommandData: redactCommandData,
            redactResponseData: redactResponseData,
            secureMessagingWrapped: secureMessagingWrapped,
          );
        };
    _nfcService.onNativeApduLogBatch = _apduService.recordExternalExchanges;
    _nfcService.onNativeReadStatus = (status, message) {
      if (status == 'authenticating') {
        _setCanAuthState(CnieCanAuthStatus.authenticating, message);
        _statusMessage = message;
        notifyListeners();
      } else if (status == 'secureCommunicationEstablished') {
        _readProgress = 0.45;
        _setCanAuthState(
          CnieCanAuthStatus.secureCommunicationEstablished,
          message,
        );
        _statusMessage = message;
        notifyListeners();
      }
    };
  }

  final NfcService _nfcService;
  final ApduService _apduService;
  late final CnieService _cnieService;

  NfcHardwareStatus _hardwareStatus = NfcHardwareStatus.checking;
  NfcScanStatus _scanStatus = NfcScanStatus.idle;
  String? _statusMessage;
  String? _lastError;

  CardTechnicalInfo? _cardInfo;
  CnieProtocolProbeResult? _probeResult;
  AutoNfcInspectionReport? _autoInspectionReport;
  CnieIdentityResult? _identityResult;

  bool _isBusy = false;
  double? _readProgress;

  CnieCanAuthStatus _canAuthStatus = CnieCanAuthStatus.idle;
  String _canAuthMessage =
      'Enter the 6-digit CAN printed on the CNIE and tap "Read CNIE".';
  CnieCredentials? _pendingCredentials;
  bool _pendingAutoInspect = false;
  bool _pendingOwnerConfirmed = false;
  Timer? _cardDetectionTimer;
  CnieAuthMethod _lastAttemptedMethod = CnieAuthMethod.paceCan;
  int? _appStartupMs;
  DateTime? _nfcWaitStartedAt;
  int? _lastNfcDetectionMs;

  int? get appStartupMs => _appStartupMs;
  int? get lastNfcDetectionMs => _lastNfcDetectionMs;

  void recordAppStartupDurationMs(int ms) {
    _appStartupMs = ms;
  }

  NfcHardwareStatus get hardwareStatus => _hardwareStatus;
  NfcScanStatus get scanStatus => _scanStatus;
  String? get statusMessage => _statusMessage;
  String? get lastError => _lastError;
  CardTechnicalInfo? get cardInfo => _cardInfo;
  CnieProtocolProbeResult? get probeResult => _probeResult;
  AutoNfcInspectionReport? get autoInspectionReport => _autoInspectionReport;
  CnieIdentityResult? get identityResult => _identityResult;
  List<ApduLogEntry> get apduLogs => _apduService.logs;
  bool get isIsoDepConnected => _apduService.isConnected;
  bool get isScanning => _nfcService.isScanning;
  bool get isBusy => _isBusy;
  double? get readProgress => _readProgress;
  CnieCanAuthStatus get canAuthStatus => _canAuthStatus;
  String get canAuthMessage => _canAuthMessage;
  CnieAuthMethod get lastAttemptedMethod => _lastAttemptedMethod;
  bool get isWaitingForCanCard =>
      _pendingCredentials != null &&
      _canAuthStatus == CnieCanAuthStatus.waitingForCard;
  bool get isWaitingForAutoInspectCard =>
      _pendingAutoInspect && _canAuthStatus == CnieCanAuthStatus.waitingForCard;
  bool get hasPendingCanFlow => _pendingCredentials != null;
  bool get shouldOfferMrzSwitch =>
      _lastAttemptedMethod == CnieAuthMethod.paceCan &&
      _canAuthStatus == CnieCanAuthStatus.unsupportedProtocol;
  bool get shouldOfferBacSwitch =>
      _lastAttemptedMethod == CnieAuthMethod.paceMrz &&
      _canAuthStatus == CnieCanAuthStatus.unsupportedProtocol;
  bool get shouldOfferPaceSwitch =>
      _lastAttemptedMethod == CnieAuthMethod.bacMrz &&
      _canAuthStatus == CnieCanAuthStatus.unsupportedProtocol;

  Future<void> initialize() async {
    await refreshNfcStatus();
    _nfcService.listenToAdapterChanges((status) {
      _hardwareStatus = status;
      if (status == NfcHardwareStatus.disabled) {
        _setCanAuthState(
          CnieCanAuthStatus.nfcDisabled,
          'NFC is disabled on this device. Enable NFC in Android settings.',
        );
      } else if (status == NfcHardwareStatus.unsupported) {
        _setCanAuthState(
          CnieCanAuthStatus.nfcHardwareUnavailable,
          'NFC hardware is not available on this device.',
        );
      } else if (status == NfcHardwareStatus.enabled &&
          (_canAuthStatus == CnieCanAuthStatus.nfcDisabled ||
              _canAuthStatus == CnieCanAuthStatus.nfcHardwareUnavailable)) {
        _setCanAuthState(
          CnieCanAuthStatus.idle,
          'NFC enabled. Enter the 6-digit CAN and tap "Read CNIE".',
        );
      }
      if (status != NfcHardwareStatus.enabled && _nfcService.isScanning) {
        unawaited(stopScanning());
      }
      notifyListeners();
    });
  }

  void _setCanAuthState(CnieCanAuthStatus status, String message) {
    _canAuthStatus = status;
    _canAuthMessage = message;
  }

  /// Starts the strict **PACE-CAN** authentication workflow:
  /// - Validates ONLY cardholder authorization and the 6-digit CAN.
  /// - NEVER requires, reads, or validates MRZ fields (document number, birth date, expiry date).
  /// - NEVER silently falls back to MRZ or BAC.
  Future<void> startCanAuthenticationFlow({
    required String can,
    required bool ownerAuthorizationConfirmed,
    Duration cardTimeout = const Duration(seconds: 25),
  }) async {
    _cardDetectionTimer?.cancel();
    _lastError = null;
    _lastAttemptedMethod = CnieAuthMethod.paceCan;

    if (!ownerAuthorizationConfirmed) {
      const msg =
          'Cardholder authorization is required before reading CNIE chip data.';
      _lastError = msg;
      _statusMessage = msg;
      _setCanAuthState(CnieCanAuthStatus.authorizationRequired, msg);
      notifyListeners();
      return;
    }

    final cleanedCan = can.trim();
    final validationError = CnieService.validateSixDigitCan(cleanedCan);
    if (validationError != null) {
      _lastError = validationError;
      _statusMessage = validationError;
      _setCanAuthState(CnieCanAuthStatus.invalidCan, validationError);
      notifyListeners();
      return;
    }

    await _startNfcWaitForCredentials(
      credentials: CnieCredentials.can(cleanedCan),
      ownerAuthorizationConfirmed: ownerAuthorizationConfirmed,
      cardTimeout: cardTimeout,
    );
  }

  /// Starts a strict **PACE-MRZ** or **BAC-MRZ** authentication workflow using ONLY
  /// the 3 MRZ fields (Document Number, Date of Birth, Expiration Date).
  /// - Never requires or validates a CAN.
  /// - Never silently falls back between PACE-MRZ and BAC-MRZ.
  Future<void> startMrzAuthenticationFlow({
    required CnieAuthMethod method,
    required String documentNumber,
    required String birthDateIso,
    required String expiryDateIso,
    required bool ownerAuthorizationConfirmed,
    Duration cardTimeout = const Duration(seconds: 25),
  }) async {
    assert(
      method == CnieAuthMethod.paceMrz || method == CnieAuthMethod.bacMrz,
      'startMrzAuthenticationFlow requires paceMrz or bacMrz',
    );
    _cardDetectionTimer?.cancel();
    _lastError = null;
    _lastAttemptedMethod = method;

    if (!ownerAuthorizationConfirmed) {
      const msg =
          'Cardholder authorization is required before reading CNIE chip data.';
      _lastError = msg;
      _statusMessage = msg;
      _setCanAuthState(CnieCanAuthStatus.authorizationRequired, msg);
      notifyListeners();
      return;
    }

    final checked = CnieService.validateMrzFields(
      documentNumber: documentNumber,
      birthDateIso: birthDateIso,
      expiryDateIso: expiryDateIso,
    );
    if (checked.error != null) {
      _lastError = checked.error;
      _statusMessage = checked.error;
      _setCanAuthState(CnieCanAuthStatus.invalidMrz, checked.error!);
      notifyListeners();
      return;
    }

    final creds = method == CnieAuthMethod.paceMrz
        ? CnieCredentials.paceMrzFields(
            documentNumber: checked.documentNumber!,
            dateOfBirth: checked.birthDate!,
            expirationDate: checked.expiryDate!,
          )
        : CnieCredentials.bacMrzFields(
            documentNumber: checked.documentNumber!,
            dateOfBirth: checked.birthDate!,
            expirationDate: checked.expiryDate!,
          );

    await _startNfcWaitForCredentials(
      credentials: creds,
      ownerAuthorizationConfirmed: ownerAuthorizationConfirmed,
      cardTimeout: cardTimeout,
    );
  }

  Future<void> _startNfcWaitForCredentials({
    required CnieCredentials credentials,
    required bool ownerAuthorizationConfirmed,
    required Duration cardTimeout,
  }) async {
    await refreshNfcStatus();
    if (_hardwareStatus == NfcHardwareStatus.unsupported ||
        _hardwareStatus == NfcHardwareStatus.error) {
      const msg =
          'NFC hardware is unavailable on this device. Use the camera OCR scanner instead.';
      _lastError = msg;
      _statusMessage = msg;
      _setCanAuthState(CnieCanAuthStatus.nfcHardwareUnavailable, msg);
      notifyListeners();
      return;
    }
    if (_hardwareStatus == NfcHardwareStatus.disabled) {
      const msg =
          'NFC is disabled. Enable NFC in Android settings, then tap "Read CNIE".';
      _lastError = msg;
      _statusMessage = msg;
      _setCanAuthState(CnieCanAuthStatus.nfcDisabled, msg);
      notifyListeners();
      return;
    }

    // Detach any stale link from an earlier tap and clear logs for a clean session
    // so Android Reader Mode acquires a fresh live ISO-DEP handle at MF (3F00).
    _apduService.detachLink();
    _apduService.clearLogs();
    _probeResult = null;
    _autoInspectionReport = null;
    _pendingAutoInspect = false;
    _pendingCredentials = credentials;
    _pendingOwnerConfirmed = ownerAuthorizationConfirmed;
    _nfcWaitStartedAt = DateTime.now();
    _lastNfcDetectionMs = null;

    await startScanning();
    if (_scanStatus == NfcScanStatus.error) {
      _pendingCredentials = null;
      _setCanAuthState(
        CnieCanAuthStatus.authenticationFailure,
        _lastError ?? 'Failed to start NFC scanning.',
      );
      notifyListeners();
      return;
    }

    final modeLabel = switch (credentials.method) {
      CnieAuthMethod.paceCan => 'PACE-CAN',
      CnieAuthMethod.paceMrz => 'PACE-MRZ',
      CnieAuthMethod.bacMrz => 'BAC-MRZ',
    };
    final waitMsg =
        'NFC active ($modeLabel) — hold your Moroccan CNIE flat against the back of the device...';
    _statusMessage = waitMsg;
    _setCanAuthState(CnieCanAuthStatus.waitingForCard, waitMsg);
    notifyListeners();

    _cardDetectionTimer = Timer(cardTimeout, () {
      if (_pendingCredentials == null) return;
      _pendingCredentials = null;
      _pendingOwnerConfirmed = false;
      const timeoutMsg =
          'Card not detected. Hold the CNIE flat against the NFC antenna and tap "Read CNIE" again.';
      _lastError = timeoutMsg;
      _statusMessage = timeoutMsg;
      _setCanAuthState(CnieCanAuthStatus.cardNotDetected, timeoutMsg);
      unawaited(_nfcService.stopScanning());
      _scanStatus = NfcScanStatus.idle;
      notifyListeners();
    });
  }

  /// Starts **Auto NFC / CNIE v1** detection without requiring CAN, MRZ,
  /// camera scanning, or barcode input.
  Future<void> startAutoNfcInspectionFlow({
    required bool ownerAuthorizationConfirmed,
    Duration cardTimeout = const Duration(seconds: 30),
  }) async {
    _cardDetectionTimer?.cancel();
    _lastError = null;
    _readProgress = null;

    if (!ownerAuthorizationConfirmed) {
      const msg =
          'Confirm cardholder authorization before starting NFC inspection.';
      _lastError = msg;
      _statusMessage = msg;
      _setCanAuthState(CnieCanAuthStatus.authorizationRequired, msg);
      notifyListeners();
      return;
    }

    await refreshNfcStatus();
    if (_hardwareStatus == NfcHardwareStatus.unsupported ||
        _hardwareStatus == NfcHardwareStatus.error) {
      const msg =
          'NFC hardware is unavailable on this device. Use the camera OCR scanner instead.';
      _lastError = msg;
      _statusMessage = msg;
      _setCanAuthState(CnieCanAuthStatus.nfcHardwareUnavailable, msg);
      notifyListeners();
      return;
    }
    if (_hardwareStatus == NfcHardwareStatus.disabled) {
      const msg =
          'NFC is disabled. Enable NFC in Android settings, then try again.';
      _lastError = msg;
      _statusMessage = msg;
      _setCanAuthState(CnieCanAuthStatus.nfcDisabled, msg);
      notifyListeners();
      return;
    }

    _apduService.detachLink();
    _apduService.clearLogs();
    _probeResult = null;
    _autoInspectionReport = null;
    _pendingCredentials = null;
    _pendingOwnerConfirmed = true;
    _pendingAutoInspect = true;
    _nfcWaitStartedAt = DateTime.now();
    _lastNfcDetectionMs = null;

    await startScanning();
    if (_scanStatus == NfcScanStatus.error) {
      _pendingAutoInspect = false;
      _pendingOwnerConfirmed = false;
      _setCanAuthState(
        CnieCanAuthStatus.authenticationFailure,
        _lastError ?? 'Failed to start NFC scanning.',
      );
      notifyListeners();
      return;
    }

    const waitMsg =
        'Auto NFC / CNIE v1 active — hold the card flat against the back of the device (no CAN or MRZ required)...';
    _statusMessage = waitMsg;
    _setCanAuthState(CnieCanAuthStatus.waitingForCard, waitMsg);
    notifyListeners();

    _cardDetectionTimer = Timer(cardTimeout, () {
      if (!_pendingAutoInspect) return;
      _pendingAutoInspect = false;
      _pendingOwnerConfirmed = false;
      const timeoutMsg =
          'Card not detected. Hold the card flat against the NFC antenna and try again.';
      _lastError = timeoutMsg;
      _statusMessage = timeoutMsg;
      _setCanAuthState(CnieCanAuthStatus.cardNotDetected, timeoutMsg);
      unawaited(_nfcService.stopScanning());
      _scanStatus = NfcScanStatus.idle;
      notifyListeners();
    });
  }

  /// Cancels any waiting NFC inspection/auth scan and wipes volatile credentials from memory.
  Future<void> cancelCanAuthenticationFlow() async {
    _cardDetectionTimer?.cancel();
    _pendingCredentials = null;
    _pendingAutoInspect = false;
    _pendingOwnerConfirmed = false;
    await stopScanning();
    _setCanAuthState(CnieCanAuthStatus.idle, 'NFC scan canceled.');
    notifyListeners();
  }

  Future<void> cancelAutoNfcInspectionFlow() => cancelCanAuthenticationFlow();

  Future<void> _runPendingAuthentication() async {
    final creds = _pendingCredentials;
    final confirmed = _pendingOwnerConfirmed;
    _pendingCredentials = null;
    _pendingOwnerConfirmed = false;
    _cardDetectionTimer?.cancel();

    if (creds == null) return;
    _lastAttemptedMethod = creds.method;

    // For PACE-CAN and PACE-MRZ, probe ONLY EF.CardAccess (011C) at MF before PACE
    // (never selecting A0000002471001 first, and never silently falling back to BAC).
    if (creds.method == CnieAuthMethod.paceCan ||
        creds.method == CnieAuthMethod.paceMrz) {
      _setCanAuthState(
        CnieCanAuthStatus.probingProtocol,
        'CNIE detected — verifying EF.CardAccess (011C) for PACE...',
      );
      notifyListeners();

      try {
        final paceProbe = await _cnieService.probeCardAccessForPace();
        _probeResult = paceProbe;
        notifyListeners();

        final hasPaceProfile = _apduService.isNativeJmrtdLink
            ? paceProbe.cardAccessFound && paceProbe.paceCapabilities.isNotEmpty
            : paceProbe.cardAccessFound && paceProbe.supportsCanAccess;

        if (!hasPaceProfile) {
          await probeCardProtocols();
          final fullProbe = _probeResult ?? paceProbe;
          final advertised = fullProbe.paceCapabilities.isEmpty
              ? 'none'
              : fullProbe.paceCapabilities.map((p) => p.displayName).join(', ');
          final modeName = creds.method == CnieAuthMethod.paceCan
              ? 'PACE-CAN'
              : 'PACE-MRZ';
          final switchHint = creds.method == CnieAuthMethod.paceCan
              ? 'Switch explicitly to PACE-MRZ or BAC-MRZ mode.'
              : 'Switch explicitly to BAC-MRZ mode.';
          final msg = fullProbe.paceCapabilities.isNotEmpty
              ? '$modeName unsupported: EF.CardAccess advertises ($advertised), which this client cannot run. '
                    '$switchHint'
              : fullProbe.icaoAppletSelected
              ? '$modeName unsupported: card exposes ICAO applet (9000) without EF.CardAccess PACE '
                    '(011C SW ${fullProbe.cardAccessStatusWord ?? 'ERR'}). '
                    '$switchHint'
              : '$modeName unsupported: EF.CardAccess SW ${fullProbe.cardAccessStatusWord ?? 'ERR'}, '
                    'ICAO AID SW ${fullProbe.icaoAppletStatusWord ?? 'ERR'}. $switchHint';
          _lastError = msg;
          _statusMessage = msg;
          _identityResult = CnieIdentityResult.unsupported(
            message: msg,
            canAuthStatus: CnieCanAuthStatus.unsupportedProtocol,
          );
          _setCanAuthState(CnieCanAuthStatus.unsupportedProtocol, msg);
          notifyListeners();
          return;
        }
      } on ApduCommunicationException catch (error) {
        if (error.isConnectionLost) {
          _apduService.detachLink();
        }
        _lastError = error.message;
        _statusMessage = error.message;
        _setCanAuthState(CnieCanAuthStatus.cardNotDetected, error.message);
        notifyListeners();
        return;
      }
    }

    await readAuthorizedIdentity(
      credentials: creds,
      ownerAuthorizationConfirmed: confirmed,
    );
  }

  Future<void> refreshNfcStatus() async {
    _hardwareStatus = NfcHardwareStatus.checking;
    notifyListeners();
    _hardwareStatus = await _nfcService.checkAvailability();
    _statusMessage = switch (_hardwareStatus) {
      NfcHardwareStatus.enabled =>
        'NFC ready. Tap Start NFC to detect a Moroccan CNIE.',
      NfcHardwareStatus.disabled =>
        'NFC is disabled on this device. Enable it in Android settings.',
      NfcHardwareStatus.unsupported => 'No NFC hardware detected on this device (Camera OCR remains available).',
      _ => 'NFC availability check failed.',
    };
    notifyListeners();
  }

  Future<void> openNfcSettings() => _nfcService.openNfcSettings();

  Future<void> startScanning() async {
    _lastError = null;
    try {
      await _nfcService.startScanning(
        onCardDiscovered: _onCardDiscovered,
        onError: (message) {
          _lastError = message;
          _scanStatus = NfcScanStatus.error;
          _statusMessage = message;
          notifyListeners();
        },
      );
      _scanStatus = NfcScanStatus.scanning;
      _statusMessage = 'Listening for contactless CNIE — hold card flat against the NFC antenna.';
      notifyListeners();
    } catch (error) {
      _lastError = error.toString();
      _scanStatus = NfcScanStatus.error;
      _statusMessage = _lastError;
      notifyListeners();
    }
  }

  Future<void> stopScanning() async {
    await _nfcService.stopScanning();
    _apduService.detachLink();
    _scanStatus = NfcScanStatus.idle;
    _statusMessage = 'NFC scanning stopped.';
    notifyListeners();
  }

  Future<void> _onCardDiscovered(DiscoveredCard discovered) async {
    _cardDetectionTimer?.cancel();
    if (_nfcWaitStartedAt != null) {
      _lastNfcDetectionMs = DateTime.now()
          .difference(_nfcWaitStartedAt!)
          .inMilliseconds;
      _nfcWaitStartedAt = null;
    }
    _cardInfo = discovered.technicalInfo;
    _probeResult = null;
    _lastError = null;
    _scanStatus = NfcScanStatus.detected;

    if (_pendingAutoInspect) {
      _pendingAutoInspect = false;
      _pendingOwnerConfirmed = false;
      if (discovered.isoDepLink != null) {
        _apduService.attachLink(discovered.isoDepLink);
        _scanStatus = NfcScanStatus.connected;
      } else {
        _apduService.detachLink();
      }
      await _runAutoInspection(discovered.technicalInfo);
      return;
    }

    if (discovered.isoDepLink != null) {
      _apduService.attachLink(discovered.isoDepLink);
      _scanStatus = NfcScanStatus.connected;
      _statusMessage =
          'ISO-DEP connected. Probing documented CNIE protocols...';
      _identityResult = CnieIdentityResult.protected();
      notifyListeners();
      if (_pendingCredentials != null) {
        await _runPendingAuthentication();
      } else {
        await probeCardProtocols();
      }
    } else {
      _apduService.detachLink();
      _pendingCredentials = null;
      _pendingOwnerConfirmed = false;
      const msg =
          'Tag detected, but it does not support ISO-DEP (ISO 14443-4).';
      _statusMessage = msg;
      _setCanAuthState(CnieCanAuthStatus.unsupportedProtocol, msg);
      _identityResult = CnieIdentityResult.unsupported(
        message: 'Detected tag is not an ISO-DEP smart card.',
      );
      notifyListeners();
    }
  }

  Future<void> _runAutoInspection(CardTechnicalInfo cardInfo) async {
    _isBusy = true;
    _setCanAuthState(
      CnieCanAuthStatus.probingProtocol,
      'Inspecting NFC technologies, ISO-DEP, EF.CardAccess, and supported protocols...',
    );
    notifyListeners();

    try {
      final report = await _cnieService.inspectCardAuto(cardInfo);
      _autoInspectionReport = report;
      _probeResult = report.probeResult;
      _statusMessage = report.requiredCredentialOrSdkEn;

      if (report.supportsCredentialFreeAuth) {
        _setCanAuthState(
          CnieCanAuthStatus.dataSuccessfullyRetrieved,
          report.requiredCredentialOrSdkEn,
        );
      } else {
        _setCanAuthState(
          CnieCanAuthStatus.unsupportedProtocol,
          report.requiredCredentialOrSdkEn,
        );
        _identityResult = report.supportsPaceCan || report.supportsBacMrz
            ? CnieIdentityResult.protected(
                message: report.requiredCredentialOrSdkEn,
              )
            : CnieIdentityResult.unsupported(
                message: report.requiredCredentialOrSdkEn,
              );
      }
    } on ApduCommunicationException catch (error) {
      _lastError = error.message;
      _statusMessage = error.message;
      _setCanAuthState(CnieCanAuthStatus.authenticationFailure, error.message);
    } finally {
      _isBusy = false;
      await _nfcService.stopScanning();
      _apduService.detachLink();
      _scanStatus = NfcScanStatus.idle;
      notifyListeners();
    }
  }

  Future<void> probeCardProtocols() async {
    if (!_apduService.isConnected) {
      _lastError = 'No ISO-DEP card connected.';
      notifyListeners();
      return;
    }
    _isBusy = true;
    _lastError = null;
    notifyListeners();

    try {
      final result = await _cnieService.probeCardProtocols();
      _probeResult = result;
      _statusMessage = result.summary;

      if (result.icaoAppletSelected || result.supportsPace) {
        if (_identityResult?.phase != CnieReadPhase.completed) {
          _identityResult = CnieIdentityResult.protected(
            message: result.supportsCanAccess
                ? 'PACE detected via EF.CardAccess. Provide 6-digit CAN or MRZ to read.'
                : 'ICAO eMRTD applet detected. Provide MRZ to read.',
          );
        }
      } else {
        _identityResult = CnieIdentityResult.unsupported(
          message: result.summary,
        );
      }
    } on ApduCommunicationException catch (error) {
      _lastError = error.message;
      _statusMessage = error.message;
      if (!_apduService.isConnected) {
        _scanStatus = NfcScanStatus.error;
      }
    } finally {
      _isBusy = false;
      notifyListeners();
    }
  }

  Future<void> sendDocumentedCommand(DocumentedApduCommand command) =>
      sendManualReadOnlyApdu(command.commandHex, label: command.title);

  Future<void> sendManualReadOnlyApdu(String hexInput, {String? label}) async {
    _isBusy = true;
    _lastError = null;
    notifyListeners();

    try {
      final response = await _apduService.sendManualReadOnlyHex(
        hexInput,
        label: label,
      );
      _statusMessage =
          'APDU SW ${response.statusWordHex}: ${response.statusDescription}';
    } on FormatException catch (error) {
      _lastError = error.message;
      _statusMessage = error.message;
    } on ApduCommunicationException catch (error) {
      _lastError = error.message;
      _statusMessage = error.message;
      if (!_apduService.isConnected) {
        _scanStatus = NfcScanStatus.error;
      }
    } finally {
      _isBusy = false;
      notifyListeners();
    }
  }

  Future<void> readAuthorizedIdentity({
    required CnieCredentials credentials,
    required bool ownerAuthorizationConfirmed,
  }) async {
    if (!ownerAuthorizationConfirmed) {
      const msg =
          'Confirm explicit cardholder authorization before reading identity data.';
      _lastError = msg;
      _setCanAuthState(CnieCanAuthStatus.authorizationRequired, msg);
      notifyListeners();
      return;
    }
    if (!_apduService.isConnected) {
      const msg =
          'No ISO-DEP card connected. Start NFC and hold the CNIE steady.';
      _lastError = msg;
      _setCanAuthState(CnieCanAuthStatus.cardNotDetected, msg);
      notifyListeners();
      return;
    }

    _lastAttemptedMethod = credentials.method;
    _isBusy = true;
    _lastError = null;
    _readProgress = 0.02;
    _statusMessage = switch (credentials.method) {
      CnieAuthMethod.paceCan => 'Authenticating with PACE-CAN (6-digit CAN only) and reading Data Groups...',
      CnieAuthMethod.paceMrz => 'Authenticating with PACE-MRZ (3 MRZ fields) and reading Data Groups...',
      CnieAuthMethod.bacMrz =>
        'Authenticating with BAC-MRZ (3 MRZ fields) and reading Data Groups...',
    };
    _setCanAuthState(CnieCanAuthStatus.authenticating, _statusMessage!);
    notifyListeners();

    final scanWatch = Stopwatch()..start();
    try {
      CnieIdentityResult result;
      if (_apduService.isNativeJmrtdLink) {
        result = await _readViaNativeJmrtd(credentials);
      } else {
        result = await _cnieService.readAuthorizedIdentity(
          credentials: credentials,
          onProgress: (fraction) {
            _readProgress = fraction;
            notifyListeners();
          },
          onStatusChange: (status, message) {
            _setCanAuthState(status, message);
            _statusMessage = message;
            notifyListeners();
          },
        );
      }
      scanWatch.stop();
      final mergedMetrics =
          (result.performanceMetrics ?? const NfcPerformanceMetrics()).copyWith(
            appStartupMs: _appStartupMs,
            nfcDetectionMs: _lastNfcDetectionMs,
            totalScanMs: scanWatch.elapsedMilliseconds,
          );
      result = result.copyWithPerformanceMetrics(mergedMetrics);
      _identityResult = result;
      _statusMessage = result.statusMessage;
      _setCanAuthState(result.canAuthStatus, result.statusMessage);
      if (result.phase == CnieReadPhase.error ||
          result.phase == CnieReadPhase.unsupported) {
        _lastError = result.statusMessage;
      }
      if (!_apduService.isConnected) {
        _scanStatus = NfcScanStatus.error;
      }
    } finally {
      _isBusy = false;
      _readProgress = null;
      notifyListeners();
    }
  }

  Future<CnieIdentityResult> _readViaNativeJmrtd(
    CnieCredentials credentials,
  ) async {
    try {
      final methodStr = switch (credentials.method) {
        CnieAuthMethod.paceCan => 'paceCan',
        CnieAuthMethod.paceMrz => 'paceMrz',
        CnieAuthMethod.bacMrz => 'bacMrz',
      };
      String? docNum;
      String? birthYyMmDd;
      String? expYyMmDd;
      if (credentials.method != CnieAuthMethod.paceCan) {
        docNum = (credentials.documentNumber ?? '').trim().toUpperCase();
        if (credentials.dateOfBirth != null) {
          final d = credentials.dateOfBirth!;
          birthYyMmDd =
              '${(d.year % 100).toString().padLeft(2, '0')}${d.month.toString().padLeft(2, '0')}${d.day.toString().padLeft(2, '0')}';
        }
        if (credentials.expirationDate != null) {
          final e = credentials.expirationDate!;
          expYyMmDd =
              '${(e.year % 100).toString().padLeft(2, '0')}${e.month.toString().padLeft(2, '0')}${e.day.toString().padLeft(2, '0')}';
        }
      }
      final payload = await _nfcService.readCnieWithJmrtd(
        method: methodStr,
        can: credentials.method == CnieAuthMethod.paceCan
            ? credentials.can?.trim()
            : null,
        documentNumber: docNum,
        birthDateYyMmDd: birthYyMmDd,
        expiryDateYyMmDd: expYyMmDd,
      );
      return CnieJmrtdBridgeSupport.mapJmrtdPayloadToResult(payload);
    } on PlatformException catch (error) {
      final classified = CnieJmrtdBridgeSupport.classifyNativeNfcError(
        code: error.code,
        message: error.message ?? error.toString(),
        method: credentials.method,
      );
      if (classified.isConnectionLoss) {
        _apduService.detachLink();
      }
      if (classified.status == CnieCanAuthStatus.unsupportedProtocol) {
        return CnieIdentityResult.unsupported(
          message: classified.message,
          canAuthStatus: classified.status,
        );
      }
      return CnieIdentityResult.error(
        message: classified.message,
        canAuthStatus: classified.status,
      );
    } catch (error) {
      return CnieIdentityResult.error(
        message: 'Native JMRTD NFC error: $error',
        canAuthStatus: CnieCanAuthStatus.authenticationFailure,
      );
    }
  }

  void clearApduLogs() {
    _apduService.clearLogs();
    notifyListeners();
  }

  String exportRedactedDiagnostics() {
    final header = StringBuffer();
    if (_cardInfo != null) {
      header.writeln(_cardInfo!.toRedactedDiagnosticSummary());
    }
    if (_probeResult != null) {
      header.writeln(_probeResult!.toRedactedDiagnosticSummary());
    }
    if (_identityResult != null) {
      header.writeln(_identityResult!.toRedactedDiagnosticSummary());
    }
    return _apduService.exportRedactedLogs(headerSummary: header.toString());
  }

  void wipeIdentitySession() {
    _cardDetectionTimer?.cancel();
    _pendingCredentials = null;
    _pendingOwnerConfirmed = false;
    _identityResult = _apduService.isConnected
        ? CnieIdentityResult.protected()
        : null;
    _probeResult = null;
    _cardInfo = null;
    _lastError = null;
    _setCanAuthState(
      CnieCanAuthStatus.idle,
      'Session wiped. Enter the 6-digit CAN and tap "Read CNIE".',
    );
    _apduService.clearLogs();
    notifyListeners();
  }

  @override
  void dispose() {
    _cardDetectionTimer?.cancel();
    _pendingCredentials = null;
    _apduService.dispose();
    unawaited(_nfcService.dispose());
    super.dispose();
  }
}
