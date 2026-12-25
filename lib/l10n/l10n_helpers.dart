import 'package:annex/l10n/app_localizations.dart';
import 'package:annex/models/cnie_models.dart';
import 'package:annex/models/cnie_ocr_models.dart';
import 'package:annex/models/nfc_status.dart';
import 'package:flutter/widgets.dart';

extension BuildContextL10n on BuildContext {
  AppLocalizations get l10n => AppLocalizations.of(this);
  bool get isArabicLocale => Localizations.localeOf(this).languageCode == 'ar';
}

extension NfcHardwareStatusL10n on NfcHardwareStatus {
  String localizedLabel(AppLocalizations l10n) => switch (this) {
    NfcHardwareStatus.checking => l10n.nfcHwChecking,
    NfcHardwareStatus.enabled => l10n.nfcHwEnabled,
    NfcHardwareStatus.disabled => l10n.nfcHwDisabled,
    NfcHardwareStatus.unsupported => l10n.nfcHwUnsupported,
    NfcHardwareStatus.error => l10n.nfcHwError,
  };
}

extension NfcScanStatusL10n on NfcScanStatus {
  String localizedLabel(AppLocalizations l10n) => switch (this) {
    NfcScanStatus.idle => l10n.nfcLinkIdle,
    NfcScanStatus.scanning => l10n.nfcLinkScanning,
    NfcScanStatus.detected => l10n.nfcLinkDetected,
    NfcScanStatus.connected => l10n.nfcLinkConnected,
    NfcScanStatus.error => l10n.nfcLinkError,
  };
}

extension CnieCanAuthStatusL10n on CnieCanAuthStatus {
  String localizedLabel(AppLocalizations l10n) => switch (this) {
    CnieCanAuthStatus.idle => l10n.canStatusReady,
    CnieCanAuthStatus.nfcHardwareUnavailable => l10n.canStatusHwUnavailable,
    CnieCanAuthStatus.nfcDisabled => l10n.canStatusDisabled,
    CnieCanAuthStatus.waitingForCard => l10n.canStatusWaitingCard,
    CnieCanAuthStatus.cardNotDetected => l10n.canStatusCardNotDetected,
    CnieCanAuthStatus.invalidCan => l10n.canStatusInvalidCan,
    CnieCanAuthStatus.invalidMrz => l10n.canStatusInvalidMrz,
    CnieCanAuthStatus.probingProtocol => l10n.canStatusProbing,
    CnieCanAuthStatus.unsupportedProtocol => l10n.canStatusUnsupported,
    CnieCanAuthStatus.authorizationRequired => l10n.canStatusAuthRequired,
    CnieCanAuthStatus.authenticating => l10n.canStatusAuthenticating,
    CnieCanAuthStatus.authenticationFailure => l10n.canStatusAuthFailed,
    CnieCanAuthStatus.secureCommunicationEstablished =>
      l10n.canStatusSecureChannel,
    CnieCanAuthStatus.dataSuccessfullyRetrieved => l10n.canStatusRetrieved,
  };
}

extension IdentityFieldStatusL10n on IdentityFieldStatus {
  String localizedLabel(AppLocalizations l10n) => switch (this) {
    IdentityFieldStatus.retrieved => l10n.fieldStatusRetrieved,
    IdentityFieldStatus.protected => l10n.fieldStatusProtected,
    IdentityFieldStatus.unsupported => l10n.fieldStatusUnsupported,
    IdentityFieldStatus.error => l10n.fieldStatusError,
  };
}

extension FieldOriginL10n on FieldOrigin {
  String localizedLabel(AppLocalizations l10n) => switch (this) {
    FieldOrigin.nfcCryptographicallyVerified => l10n.originNfcVerified,
    FieldOrigin.nfcChip => l10n.originNfcChip,
    FieldOrigin.nfcAndOcrMatch => l10n.originNfcOcrMatch,
    FieldOrigin.ocr => l10n.originOcr,
    FieldOrigin.manual => l10n.originManual,
  };
}

extension CnieCardGenerationL10n on CnieCardGeneration {
  String localizedLabel(AppLocalizations l10n) => switch (this) {
    CnieCardGeneration.v1 => l10n.genV1,
    CnieCardGeneration.v2 => l10n.genV2,
    CnieCardGeneration.unknown => l10n.genUnknown,
  };
}
