import 'dart:async';

import 'package:annex/models/card_technical_info.dart';
import 'package:annex/models/nfc_status.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:nfc_manager/nfc_manager_android.dart';

/// Abstraction over an ISO-DEP smart card link so APDU logic is testable and decoupled.
abstract interface class IsoDepLink {
  Future<Uint8List> transceive(Uint8List command);
  Future<void> setTimeout(int timeoutMs);
  Future<int> getTimeout();
  Future<int> getMaxTransceiveLength();
}

/// Real Android `IsoDep` link backed by our native Kotlin JMRTD/IsoDep bridge.
final class NativeIsoDepLink implements IsoDepLink {
  NativeIsoDepLink(this._channel);

  final MethodChannel _channel;

  @override
  Future<Uint8List> transceive(Uint8List command) async {
    final result = await _channel.invokeMethod<Uint8List>(
      'transceive',
      <String, Object?>{'command': command},
    );
    if (result == null) {
      throw PlatformException(
        code: 'TAG_LOST',
        message: 'Empty ISO-DEP response.',
      );
    }
    return result;
  }

  @override
  Future<void> setTimeout(int timeoutMs) async {
    await _channel.invokeMethod<void>('setTimeout', <String, Object?>{
      'timeoutMs': timeoutMs,
    });
  }

  @override
  Future<int> getTimeout() async {
    return await _channel.invokeMethod<int>('getTimeout') ??
        NfcService.defaultIsoDepTimeoutMs;
  }

  @override
  Future<int> getMaxTransceiveLength() async {
    return await _channel.invokeMethod<int>('getMaxTransceiveLength') ?? 261;
  }
}

/// Real Android `IsoDepAndroid` link backed by `nfc_manager`.
final class AndroidIsoDepLink implements IsoDepLink {
  AndroidIsoDepLink(this._isoDep);

  final IsoDepAndroid _isoDep;

  @override
  Future<Uint8List> transceive(Uint8List command) =>
      _isoDep.transceive(command);

  @override
  Future<void> setTimeout(int timeoutMs) => _isoDep.setTimeout(timeoutMs);

  @override
  Future<int> getTimeout() => _isoDep.getTimeout();

  @override
  Future<int> getMaxTransceiveLength() => _isoDep.getMaxTransceiveLength();
}

/// Result emitted when a contactless card/tag is discovered.
final class DiscoveredCard {
  const DiscoveredCard({required this.technicalInfo, this.isoDepLink});

  final CardTechnicalInfo technicalInfo;
  final IsoDepLink? isoDepLink;
}

/// Manages Android NFC hardware detection, adapter state monitoring, and ISO 14443 scanning.
class NfcService {
  static const MethodChannel _systemChannel = MethodChannel(
    'com.example.annex/system',
  );
  static const MethodChannel _jmrtdChannel = MethodChannel(
    'com.example.annex/nfc_jmrtd',
  );

  /// Default ISO-DEP transceive timeout (8 seconds) suited for PACE EC math and DG2 reads.
  static const int defaultIsoDepTimeoutMs = 8000;

  bool _isScanning = false;
  StreamSubscription<NfcAdapterStateAndroid>? _adapterSubscription;
  void Function({
    required Uint8List commandBytes,
    required Uint8List responseBytes,
    required String label,
    required bool redactCommandData,
    required bool redactResponseData,
    required bool secureMessagingWrapped,
  })?
  onNativeApduLog;
  void Function(List<Map<String, Object?>> batch)? onNativeApduLogBatch;
  void Function(String status, String message)? onNativeReadStatus;

  bool get isScanning => _isScanning;

  /// Checks whether NFC hardware exists on the device and whether it is currently enabled.
  Future<NfcHardwareStatus> checkAvailability() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return NfcHardwareStatus.unsupported;
    }
    try {
      final status = await _jmrtdChannel.invokeMethod<String>(
        'checkAvailability',
      );
      return switch (status) {
        'enabled' => NfcHardwareStatus.enabled,
        'disabled' => NfcHardwareStatus.disabled,
        'unsupported' => NfcHardwareStatus.unsupported,
        _ => NfcHardwareStatus.error,
      };
    } on UnsupportedError {
      return NfcHardwareStatus.unsupported;
    } on PlatformException {
      return NfcHardwareStatus.error;
    } catch (_) {
      return NfcHardwareStatus.error;
    }
  }

  /// Subscribes to live Android NFC adapter on/off state changes.
  void listenToAdapterChanges(
    void Function(NfcHardwareStatus status) onChange,
  ) {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    _adapterSubscription?.cancel();
    _adapterSubscription = NfcManagerAndroid.instance.onStateChanged.listen((
      state,
    ) {
      switch (state) {
        case NfcAdapterStateAndroid.on:
          onChange(NfcHardwareStatus.enabled);
        case NfcAdapterStateAndroid.off:
          onChange(NfcHardwareStatus.disabled);
        case NfcAdapterStateAndroid.turningOn:
        case NfcAdapterStateAndroid.turningOff:
          onChange(NfcHardwareStatus.checking);
      }
    });
  }

  /// Opens Android's NFC settings screen so the user can enable NFC.
  Future<bool> openNfcSettings() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return false;
    try {
      final opened = await _systemChannel.invokeMethod<bool>('openNfcSettings');
      return opened ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Starts Android Reader Mode targeting ISO 14443-A and ISO 14443-B smart cards
  /// via our native Kotlin `JmrtdNfcBridge` (so JMRTD 0.8.8 has direct `IsoDep` access).
  Future<void> startScanning({
    required Future<void> Function(DiscoveredCard card) onCardDiscovered,
    required void Function(String message) onError,
  }) async {
    final availability = await checkAvailability();
    if (availability == NfcHardwareStatus.unsupported) {
      throw StateError('This device does not support NFC hardware.');
    }
    if (availability == NfcHardwareStatus.disabled) {
      throw StateError(
        'NFC is disabled. Enable NFC in Android settings first.',
      );
    }

    if (_isScanning) {
      await stopScanning();
    }

    _jmrtdChannel.setMethodCallHandler((call) async {
      switch (call.method) {
        case 'onTagDiscovered':
          final raw = Map<Object?, Object?>.from(call.arguments as Map);
          await _handleNativeDiscoveredTag(raw, onCardDiscovered, onError);
        case 'onTagError':
          final raw = Map<Object?, Object?>.from(call.arguments as Map);
          final msg = raw['message']?.toString() ?? 'NFC tag connection lost.';
          onError(msg);
        case 'onApduLog':
          if (kReleaseMode) break;
          final raw = Map<Object?, Object?>.from(call.arguments as Map);
          final cmd = raw['commandBytes'];
          final rsp = raw['responseBytes'];
          if (cmd is Uint8List && rsp is Uint8List) {
            onNativeApduLog?.call(
              commandBytes: cmd,
              responseBytes: rsp,
              label: raw['label']?.toString() ?? 'JMRTD',
              redactCommandData: raw['redactCommandData'] == true,
              redactResponseData: raw['redactResponseData'] == true,
              secureMessagingWrapped: raw['secureMessagingWrapped'] == true,
            );
          }
        case 'onApduLogBatch':
          if (kReleaseMode) break;
          final rawList = call.arguments as List<Object?>? ?? const [];
          final batch = <Map<String, Object?>>[];
          for (final item in rawList) {
            if (item is Map) {
              batch.add(item.map((k, v) => MapEntry(k.toString(), v)));
            }
          }
          if (batch.isNotEmpty) {
            onNativeApduLogBatch?.call(batch);
          }
        case 'onReadStatus':
          final raw = Map<Object?, Object?>.from(call.arguments as Map);
          onNativeReadStatus?.call(
            raw['status']?.toString() ?? '',
            raw['message']?.toString() ?? '',
          );
      }
    });

    _isScanning = true;
    try {
      await _jmrtdChannel.invokeMethod<bool>('startReaderMode');
    } catch (error) {
      _isScanning = false;
      rethrow;
    }
  }

  /// Executes native JMRTD 0.8.8 authentication + DG1/DG2/DG11/DG12 extraction
  /// on the active Android `IsoDep` link.
  Future<Map<String, dynamic>> readCnieWithJmrtd({
    required String method,
    String? can,
    String? documentNumber,
    String? birthDateYyMmDd,
    String? expiryDateYyMmDd,
  }) async {
    final raw = await _jmrtdChannel.invokeMethod<Map<Object?, Object?>>(
      'readCnieWithJmrtd',
      <String, Object?>{
        'method': method,
        'can': ?can,
        'documentNumber': ?documentNumber,
        'birthDate': ?birthDateYyMmDd,
        'expiryDate': ?expiryDateYyMmDd,
        'enableVerboseLogs': !kReleaseMode,
      },
    );
    if (raw == null) {
      throw PlatformException(
        code: 'AUTH_FAILURE',
        message: 'Native JMRTD returned no payload.',
      );
    }
    return raw.map((k, v) => MapEntry(k.toString(), v));
  }

  Future<void> _handleNativeDiscoveredTag(
    Map<Object?, Object?> raw,
    Future<void> Function(DiscoveredCard card) onCardDiscovered,
    void Function(String message) onError,
  ) async {
    try {
      final isIsoDep = raw['isIsoDepSupported'] == true;
      final techs = (raw['technologies'] as List<Object?>? ?? const [])
          .map((e) => e.toString())
          .toList(growable: false);
      final sakInt = raw['sak'] as int?;
      final info = CardTechnicalInfo(
        detectedAt: DateTime.now(),
        tagId: raw['tagId'] as Uint8List?,
        technologies: List.unmodifiable(techs),
        isIsoDepSupported: isIsoDep,
        historicalBytes: raw['historicalBytes'] as Uint8List?,
        hiLayerResponse: raw['hiLayerResponse'] as Uint8List?,
        maxTransceiveLength: raw['maxTransceiveLength'] as int?,
        timeoutMs: raw['timeoutMs'] as int?,
        isExtendedLengthApduSupported:
            raw['isExtendedLengthApduSupported'] as bool?,
        atqa: raw['atqa'] as Uint8List?,
        sak: sakInt == null ? null : (sakInt & 0xFF),
        nfcBApplicationData: raw['nfcBApplicationData'] as Uint8List?,
        nfcBProtocolInfo: raw['nfcBProtocolInfo'] as Uint8List?,
      );
      await onCardDiscovered(
        DiscoveredCard(
          technicalInfo: info,
          isoDepLink: isIsoDep ? NativeIsoDepLink(_jmrtdChannel) : null,
        ),
      );
    } catch (error) {
      onError('Failed to process discovered NFC tag: $error');
    }
  }

  /// Stops Android Reader Mode and releases cached tag handles.
  Future<void> stopScanning() async {
    _isScanning = false;
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    try {
      await _jmrtdChannel.invokeMethod<bool>('stopReaderMode');
    } catch (_) {
      // Safe to ignore if reader mode was not active.
    }
  }

  Future<void> dispose() async {
    await _adapterSubscription?.cancel();
    _adapterSubscription = null;
    await stopScanning();
  }
}
