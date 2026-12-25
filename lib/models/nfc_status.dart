/// High-level NFC hardware and adapter state on the smartphone.
enum NfcHardwareStatus {
  /// Initial state before availability check finishes.
  checking,

  /// Device has NFC hardware and NFC is enabled.
  enabled,

  /// Device has NFC hardware, but NFC is disabled in Android settings.
  disabled,

  /// Device does not have NFC hardware (or platform is unsupported).
  unsupported,

  /// Availability check failed unexpectedly.
  error,
}

/// Lifecycle state of the active NFC scanning session.
enum NfcScanStatus {
  /// Reader mode is stopped.
  idle,

  /// Reader mode is active and waiting for a contactless smart card.
  scanning,

  /// A tag has been detected and technical details are being inspected.
  detected,

  /// An ISO-DEP smart card link is ready for APDU communication.
  connected,

  /// A scanning or link error occurred (for example, tag moved away).
  error,
}

extension NfcHardwareStatusLabel on NfcHardwareStatus {
  String get label => switch (this) {
    NfcHardwareStatus.checking => 'Checking NFC...',
    NfcHardwareStatus.enabled => 'NFC Supported & Enabled',
    NfcHardwareStatus.disabled => 'NFC Supported (Disabled)',
    NfcHardwareStatus.unsupported => 'NFC Not Supported',
    NfcHardwareStatus.error => 'NFC Check Error',
  };

  bool get isSupported =>
      this == NfcHardwareStatus.enabled || this == NfcHardwareStatus.disabled;

  bool get isEnabled => this == NfcHardwareStatus.enabled;
}

extension NfcScanStatusLabel on NfcScanStatus {
  String get label => switch (this) {
    NfcScanStatus.idle => 'Idle',
    NfcScanStatus.scanning => 'Scanning for CNIE...',
    NfcScanStatus.detected => 'Card Detected',
    NfcScanStatus.connected => 'ISO-DEP Connected',
    NfcScanStatus.error => 'Connection Error',
  };
}
