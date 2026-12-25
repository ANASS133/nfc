import 'dart:async';

import 'package:annex/l10n/app_localizations.dart';
import 'package:annex/l10n/l10n_helpers.dart';
import 'package:annex/models/cnie_models.dart';
import 'package:annex/models/nfc_status.dart';
import 'package:annex/services/cnie_scan_controller.dart';
import 'package:annex/services/cnie_service.dart';
import 'package:annex/services/nfc_lab_controller.dart';
import 'package:annex/widgets/status_badge.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// Streamlined, strictly separated NFC authentication panel supporting:
/// - **PACE-CAN**: ONLY 6-digit CAN input & validation (zero MRZ inputs or MRZ validation)
/// - **PACE-MRZ**: ONLY the 3 MRZ fields (Document Number, Birth Date, Expiry Date), PACE only
/// - **BAC-MRZ**: ONLY the 3 MRZ fields (Document Number, Birth Date, Expiry Date), BAC only
///
/// Never falls back silently between modes; if a protocol is unsupported, displays the
/// precise hardware error and offers an explicit button to switch mode.
class CnieNfcCanPanel extends StatefulWidget {
  const CnieNfcCanPanel({
    super.key,
    required this.nfcController,
    required this.scanController,
  });

  final NfcLabController nfcController;
  final CnieScanController scanController;

  @override
  State<CnieNfcCanPanel> createState() => _CnieNfcCanPanelState();
}

class _CnieNfcCanPanelState extends State<CnieNfcCanPanel> {
  bool _autoNfcMode = false;
  CnieAuthMethod _authMethod = CnieAuthMethod.paceCan;

  // Strictly for PACE-CAN
  final TextEditingController _canController = TextEditingController();
  final FocusNode _canFocusNode = FocusNode();
  bool _obscureCan = false;
  String? _canValidationError;

  // Strictly for PACE-MRZ & BAC-MRZ (never rendered or validated in PACE-CAN!)
  final TextEditingController _docNumberController = TextEditingController();
  final TextEditingController _birthDateController = TextEditingController();
  final TextEditingController _expiryDateController = TextEditingController();
  String? _mrzValidationError;

  @override
  void initState() {
    super.initState();
    _canFocusNode.addListener(_onFocusChanged);
  }

  void _onFocusChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _canFocusNode.removeListener(_onFocusChanged);
    _canFocusNode.dispose();
    _canController.clear();
    _canController.dispose();
    _docNumberController.clear();
    _docNumberController.dispose();
    _birthDateController.clear();
    _birthDateController.dispose();
    _expiryDateController.clear();
    _expiryDateController.dispose();
    super.dispose();
  }

  bool get _isCanValid =>
      CnieService.validateSixDigitCan(_canController.text) == null;

  void _switchAuthMode(CnieAuthMethod nextMode) {
    setState(() {
      _autoNfcMode = false;
      _authMethod = nextMode;
      _canValidationError = null;
      _mrzValidationError = null;
    });
  }

  Future<void> _onStartAutoNfcPressed() async {
    FocusScope.of(context).unfocus();
    await widget.nfcController.startAutoNfcInspectionFlow(
      ownerAuthorizationConfirmed: true,
    );
  }

  Future<void> _onReadCniePressed() async {
    FocusScope.of(context).unfocus();

    if (_authMethod == CnieAuthMethod.paceCan) {
      // Strictly PACE-CAN: validate ONLY the 6-digit CAN; NEVER touch or validate MRZ fields.
      final canError = CnieService.validateSixDigitCan(_canController.text);
      setState(() {
        _canValidationError = canError;
        _mrzValidationError = null;
      });
      await widget.nfcController.startCanAuthenticationFlow(
        can: _canController.text,
        ownerAuthorizationConfirmed: true,
      );
      return;
    }

    // Strictly PACE-MRZ or BAC-MRZ: validate ONLY the 3 MRZ fields; NEVER validate CAN.
    final mrzCheck = CnieService.validateMrzFields(
      documentNumber: _docNumberController.text,
      birthDateIso: _birthDateController.text,
      expiryDateIso: _expiryDateController.text,
    );
    setState(() {
      _mrzValidationError = mrzCheck.error;
      _canValidationError = null;
    });
    await widget.nfcController.startMrzAuthenticationFlow(
      method: _authMethod,
      documentNumber: _docNumberController.text,
      birthDateIso: _birthDateController.text,
      expiryDateIso: _expiryDateController.text,
      ownerAuthorizationConfirmed: true,
    );
  }

  String _workerFriendlyStatusHint(
    AppLocalizations l10n,
    CnieCanAuthStatus status,
    bool isArabic,
  ) {
    return switch (status) {
      CnieCanAuthStatus.idle =>
        isArabic
            ? 'أدخل الأرقام الستة ثم اضغط على قراءة البطاقة.'
            : 'Saisissez les 6 chiffres puis touchez Lire la carte.',
      CnieCanAuthStatus.waitingForCard => l10n.holdCardSteadyHint,
      CnieCanAuthStatus.cardNotDetected =>
        isArabic
            ? 'لم يتم التقاط البطاقة. ضعها بثبات خلف الهاتف وأعد المحاولة.'
            : 'Carte non détectée. Posez-la à plat au dos du téléphone et réessayez.',
      CnieCanAuthStatus.authenticationFailure =>
        isArabic
            ? 'الرمز غير صحيح. تأكد من الأرقام الستة أسفل البطاقة وأعد المحاولة.'
            : 'Code incorrect. Vérifiez les 6 chiffres en bas de la carte et réessayez.',
      CnieCanAuthStatus.unsupportedProtocol =>
        isArabic
            ? 'جرب إدخال معلومات البطاقة أو النمط القديم أدناه.'
            : 'Essayez avec les informations de la carte ci-dessous.',
      CnieCanAuthStatus.authorizationRequired => l10n.consentRequiredShort,
      CnieCanAuthStatus.nfcDisabled => l10n.openNfcSettings,
      CnieCanAuthStatus.nfcHardwareUnavailable => l10n.canStatusHwUnavailable,
      CnieCanAuthStatus.invalidCan => l10n.canStatusInvalidCan,
      CnieCanAuthStatus.invalidMrz => l10n.canStatusInvalidMrz,
      CnieCanAuthStatus.probingProtocol ||
      CnieCanAuthStatus.authenticating ||
      CnieCanAuthStatus.secureCommunicationEstablished =>
        l10n.canStatusAuthenticating,
      CnieCanAuthStatus.dataSuccessfullyRetrieved => l10n.canStatusRetrieved,
    };
  }

  BadgeTone _toneForCanAuthStatus(CnieCanAuthStatus status) {
    if (status.isError) return BadgeTone.error;
    if (status.isWarning) return BadgeTone.warning;
    if (status.isSuccess) return BadgeTone.success;
    if (status.isInProgress) return BadgeTone.info;
    return BadgeTone.neutral;
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([
        widget.nfcController,
        widget.scanController,
      ]),
      builder: (context, _) {
        final l10n = context.l10n;
        final theme = Theme.of(context);
        final scheme = theme.colorScheme;
        final nfc = widget.nfcController;
        final hw = nfc.hardwareStatus;
        final authStatus = nfc.canAuthStatus;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Card(
              elevation: 0,
              margin: EdgeInsets.zero,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: BorderSide(color: scheme.outlineVariant),
              ),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Header row + live NFC status badge
                    Row(
                      children: [
                        Icon(
                          Icons.contactless_rounded,
                          color: scheme.primary,
                          size: 22,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            l10n.nfcCanCardTitle,
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        StatusBadge(
                          label: hw == NfcHardwareStatus.enabled
                              ? l10n.nfcActiveBadge
                              : hw == NfcHardwareStatus.disabled
                              ? l10n.nfcDisabledBadge
                              : hw.localizedLabel(l10n),
                          tone: hw == NfcHardwareStatus.enabled
                              ? BadgeTone.success
                              : hw == NfcHardwareStatus.disabled
                              ? BadgeTone.warning
                              : BadgeTone.error,
                        ),
                      ],
                    ),
                    if (hw == NfcHardwareStatus.disabled) ...[
                      const SizedBox(height: 10),
                      OutlinedButton.icon(
                        onPressed: nfc.openNfcSettings,
                        icon: const Icon(Icons.settings_outlined, size: 18),
                        label: Text(l10n.openNfcSettings),
                      ),
                    ],
                    const SizedBox(height: 10),

                    // Mode switcher: CNIE v2 (CAN / MRZ) vs Auto NFC / CNIE v1 (credential-free)
                    SizedBox(
                      width: double.infinity,
                      child: SegmentedButton<bool>(
                        segments: [
                          ButtonSegment<bool>(
                            value: false,
                            label: Text(l10n.nfcModeCnieV2),
                          ),
                          ButtonSegment<bool>(
                            value: true,
                            label: Text(l10n.nfcModeAutoV1),
                          ),
                        ],
                        selected: {_autoNfcMode},
                        onSelectionChanged: nfc.isBusy
                            ? null
                            : (sel) => setState(() {
                                _autoNfcMode = sel.first;
                                _canValidationError = null;
                                _mrzValidationError = null;
                              }),
                      ),
                    ),
                    const SizedBox(height: 12),

                    if (_autoNfcMode) ...[
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: scheme.surfaceContainerLow,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: scheme.outlineVariant),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              l10n.autoNfcTitle,
                              style: theme.textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              l10n.autoNfcSubtitle,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      nfc.isWaitingForAutoInspectCard
                          ? OutlinedButton.icon(
                              onPressed: nfc.cancelAutoNfcInspectionFlow,
                              icon: const Icon(Icons.stop_circle_outlined),
                              label: Text(l10n.cancelNfcScanBtn),
                              style: OutlinedButton.styleFrom(
                                minimumSize: const Size.fromHeight(48),
                              ),
                            )
                          : FilledButton.icon(
                              onPressed: nfc.isBusy
                                  ? null
                                  : _onStartAutoNfcPressed,
                              icon: const Icon(Icons.radar_rounded),
                              label: Text(l10n.startAutoNfcBtn),
                              style: FilledButton.styleFrom(
                                minimumSize: const Size.fromHeight(48),
                              ),
                            ),
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: scheme.surfaceContainerLow,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: scheme.outlineVariant),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                StatusBadge(
                                  label: authStatus.localizedLabel(l10n),
                                  tone: _toneForCanAuthStatus(authStatus),
                                ),
                                const Spacer(),
                                IconButton(
                                  tooltip: l10n.refreshNfcTooltip,
                                  visualDensity: VisualDensity.compact,
                                  padding: EdgeInsets.zero,
                                  constraints: const BoxConstraints(
                                    minWidth: 28,
                                    minHeight: 28,
                                  ),
                                  onPressed: nfc.isBusy
                                      ? null
                                      : nfc.refreshNfcStatus,
                                  icon: const Icon(Icons.refresh, size: 17),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Text(
                              nfc.isWaitingForAutoInspectCard
                                  ? l10n.autoNfcWaitingHint
                                  : _workerFriendlyStatusHint(
                                      l10n,
                                      authStatus,
                                      context.isArabicLocale,
                                    ),
                              style: theme.textTheme.bodySmall?.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            if (nfc.isWaitingForAutoInspectCard ||
                                nfc.isBusy) ...[
                              const SizedBox(height: 8),
                              const LinearProgressIndicator(),
                            ],
                          ],
                        ),
                      ),
                      if (nfc.autoInspectionReport != null) ...[
                        const SizedBox(height: 12),
                        _AutoNfcDiagnosticReportCard(
                          report: nfc.autoInspectionReport!,
                          onSwitchMode: _switchAuthMode,
                        ),
                      ],
                    ] else ...[
                      // Strictly isolated form inputs per selected authentication mode
                      if (_authMethod == CnieAuthMethod.paceCan) ...[
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                l10n.canFieldLabel,
                                style: theme.textTheme.labelMedium?.copyWith(
                                  color: scheme.onSurfaceVariant,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            IconButton(
                              tooltip: _obscureCan
                                  ? l10n.showCanTooltip
                                  : l10n.hideCanTooltip,
                              visualDensity: VisualDensity.compact,
                              padding: EdgeInsets.zero,
                              constraints: const BoxConstraints(
                                minWidth: 32,
                                minHeight: 32,
                              ),
                              onPressed: () =>
                                  setState(() => _obscureCan = !_obscureCan),
                              icon: Icon(
                                _obscureCan
                                    ? Icons.visibility_outlined
                                    : Icons.visibility_off_outlined,
                                size: 18,
                              ),
                            ),
                            if (_canController.text.isNotEmpty)
                              IconButton(
                                tooltip: l10n.clearCanTooltip,
                                visualDensity: VisualDensity.compact,
                                padding: EdgeInsets.zero,
                                constraints: const BoxConstraints(
                                  minWidth: 32,
                                  minHeight: 32,
                                ),
                                onPressed: () => setState(() {
                                  _canController.clear();
                                  _canValidationError = null;
                                }),
                                icon: const Icon(Icons.clear, size: 18),
                              ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        _SixDigitOtpCanField(
                          controller: _canController,
                          focusNode: _canFocusNode,
                          obscure: _obscureCan,
                          hasError: _canValidationError != null,
                          isValid: _isCanValid,
                          onChanged: (value) {
                            setState(() {
                              if (_canValidationError != null) {
                                _canValidationError =
                                    CnieService.validateSixDigitCan(value);
                              }
                            });
                          },
                        ),
                        if (_canValidationError != null) ...[
                          const SizedBox(height: 6),
                          Text(
                            l10n.canStatusInvalidCan,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: scheme.error,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ] else ...[
                        // PACE-MRZ & BAC-MRZ ONLY: 3 MRZ fields (Document Number, Birth Date, Expiry Date)
                        TextField(
                          controller: _docNumberController,
                          textDirection: TextDirection.ltr,
                          textCapitalization: TextCapitalization.characters,
                          decoration: InputDecoration(
                            labelText: l10n.mrzDocNumberLabel,
                            hintText: 'AB123456',
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            isDense: true,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: _birthDateController,
                                textDirection: TextDirection.ltr,
                                keyboardType: TextInputType.datetime,
                                decoration: InputDecoration(
                                  labelText: l10n.mrzBirthDateLabel,
                                  hintText: '1995-05-14',
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  isDense: true,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: TextField(
                                controller: _expiryDateController,
                                textDirection: TextDirection.ltr,
                                keyboardType: TextInputType.datetime,
                                decoration: InputDecoration(
                                  labelText: l10n.mrzExpiryDateLabel,
                                  hintText: '2031-05-14',
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  isDense: true,
                                ),
                              ),
                            ),
                          ],
                        ),
                        if (_mrzValidationError != null) ...[
                          const SizedBox(height: 6),
                          Text(
                            _mrzValidationError!,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: scheme.error,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ],

                      const SizedBox(height: 14),

                      // Primary Read CNIE button
                      nfc.isWaitingForCanCard
                          ? OutlinedButton.icon(
                              onPressed: nfc.cancelCanAuthenticationFlow,
                              icon: const Icon(Icons.stop_circle_outlined),
                              label: Text(l10n.cancelNfcScanBtn),
                              style: OutlinedButton.styleFrom(
                                minimumSize: const Size.fromHeight(48),
                              ),
                            )
                          : FilledButton.icon(
                              onPressed: nfc.isBusy ? null : _onReadCniePressed,
                              icon: const Icon(Icons.contactless_rounded),
                              label: Text(
                                nfc.isBusy
                                    ? l10n.authenticatingCnieBtn
                                    : l10n.readCnieBtn,
                              ),
                              style: FilledButton.styleFrom(
                                minimumSize: const Size.fromHeight(48),
                              ),
                            ),

                      const SizedBox(height: 12),

                      // Dynamic status strip + explicit mode-switch buttons when unsupported
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: scheme.surfaceContainerLow,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: scheme.outlineVariant),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                StatusBadge(
                                  label: authStatus.localizedLabel(l10n),
                                  tone: _toneForCanAuthStatus(authStatus),
                                ),
                                const Spacer(),
                                IconButton(
                                  tooltip: l10n.refreshNfcTooltip,
                                  visualDensity: VisualDensity.compact,
                                  padding: EdgeInsets.zero,
                                  constraints: const BoxConstraints(
                                    minWidth: 28,
                                    minHeight: 28,
                                  ),
                                  onPressed: nfc.isBusy
                                      ? null
                                      : nfc.refreshNfcStatus,
                                  icon: const Icon(Icons.refresh, size: 17),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Text(
                              _workerFriendlyStatusHint(
                                l10n,
                                authStatus,
                                context.isArabicLocale,
                              ),
                              style: theme.textTheme.bodySmall?.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            if (nfc.cardInfo != null &&
                                nfc.cardInfo!.technologies.isNotEmpty) ...[
                              const SizedBox(height: 4),
                              Text(
                                '${l10n.autoNfcTechnologiesLabel}: ${nfc.cardInfo!.technologies.map((t) => t.split('.').last).join(', ')}',
                                textDirection: TextDirection.ltr,
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: scheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                            if (nfc.isWaitingForCanCard) ...[
                              const SizedBox(height: 8),
                              const LinearProgressIndicator(),
                            ] else if (nfc.isBusy) ...[
                              const SizedBox(height: 8),
                              LinearProgressIndicator(value: nfc.readProgress),
                            ],
                            const SizedBox(height: 6),
                            Align(
                              alignment: AlignmentDirectional.centerStart,
                              child: Wrap(
                                spacing: 8,
                                children: [
                                  if (_authMethod == CnieAuthMethod.paceCan)
                                    TextButton(
                                      onPressed: nfc.isBusy
                                          ? null
                                          : () => _switchAuthMode(
                                              CnieAuthMethod.paceMrz,
                                            ),
                                      child: Text(l10n.switchToPaceMrz),
                                    )
                                  else ...[
                                    TextButton(
                                      onPressed: nfc.isBusy
                                          ? null
                                          : () => _switchAuthMode(
                                              CnieAuthMethod.paceCan,
                                            ),
                                      child: Text(l10n.switchToPaceCan),
                                    ),
                                    TextButton(
                                      onPressed: nfc.isBusy
                                          ? null
                                          : () => _switchAuthMode(
                                              _authMethod ==
                                                      CnieAuthMethod.paceMrz
                                                  ? CnieAuthMethod.bacMrz
                                                  : CnieAuthMethod.paceMrz,
                                            ),
                                      child: Text(
                                        _authMethod == CnieAuthMethod.paceMrz
                                            ? l10n.switchToBacMrz
                                            : l10n.switchToPaceMrz,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _AutoNfcDiagnosticReportCard extends StatelessWidget {
  const _AutoNfcDiagnosticReportCard({
    required this.report,
    required this.onSwitchMode,
  });

  final AutoNfcInspectionReport report;
  final ValueChanged<CnieAuthMethod> onSwitchMode;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isAr = context.isArabicLocale;
    final probe = report.probeResult;

    final (diagLabel, diagTone) = switch (report.diagnosis) {
      AutoNfcDiagnosis.notIsoDep => (
        l10n.autoNfcDiagNotIsoDep,
        BadgeTone.error,
      ),
      AutoNfcDiagnosis.paceCanOrMrzRequired => (
        l10n.autoNfcDiagPaceRequired,
        BadgeTone.info,
      ),
      AutoNfcDiagnosis.bacMrzRequired => (
        l10n.autoNfcDiagBacRequired,
        BadgeTone.warning,
      ),
      AutoNfcDiagnosis.proprietaryCnieV1OrOther => (
        l10n.autoNfcDiagProprietaryV1,
        BadgeTone.warning,
      ),
      AutoNfcDiagnosis.publicDg1Readable => (
        l10n.autoNfcDiagPublicDg1,
        BadgeTone.success,
      ),
    };

    final requiredNote = isAr
        ? report.requiredCredentialOrSdkAr
        : report.requiredCredentialOrSdkFr;

    final publicParts = <String>[
      if (report.cardInfo.tagIdHex != null) 'UID: ${report.cardInfo.tagIdHex}',
      if (report.cardInfo.historicalBytesHex != null)
        'ATS: ${report.cardInfo.historicalBytesHex}',
      if (report.cardInfo.hiLayerResponseHex != null)
        'HiLayer: ${report.cardInfo.hiLayerResponseHex}',
      if (report.cardInfo.atqaHex != null) 'ATQA: ${report.cardInfo.atqaHex}',
      if (report.cardInfo.sakHex != null) 'SAK: ${report.cardInfo.sakHex}',
      if (report.cardInfo.maxTransceiveLength != null)
        'MaxLen: ${report.cardInfo.maxTransceiveLength} B',
    ];

    final statusWords = probe == null
        ? '—'
        : [
            'MF:${probe.masterFileStatusWord ?? 'N/A'}',
            'CardAccess:${probe.cardAccessStatusWord ?? 'N/A'}',
            'EF.DIR:${probe.efDirStatusWord ?? 'N/A'}',
            'ICAO:${probe.icaoAppletStatusWord ?? 'N/A'}',
            if (probe.dg1UnauthenticatedStatusWord != null)
              'DG1:${probe.dg1UnauthenticatedStatusWord}',
          ].join(' · ');

    final protocols = <String>[
      if (probe != null && probe.paceCapabilities.isNotEmpty)
        ...probe.paceCapabilities.map((e) => e.displayName),
      if (probe != null && probe.efDirApplicationIds.isNotEmpty)
        'EF.DIR AIDs: ${probe.efDirApplicationIds.join(', ')}',
    ];

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  l10n.autoNfcReportTitle,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              StatusBadge(label: diagLabel, tone: diagTone),
            ],
          ),
          const SizedBox(height: 8),
          _DiagLine(
            label: l10n.autoNfcCredentialFreeLabel,
            value: report.supportsCredentialFreeAuth
                ? l10n.autoNfcYes
                : l10n.autoNfcNo,
          ),
          _DiagLine(label: l10n.autoNfcRequiredLabel, value: requiredNote),
          _DiagLine(
            label: l10n.autoNfcTechnologiesLabel,
            value: report.cardInfo.technologies.isEmpty
                ? '—'
                : report.cardInfo.technologies.join(', '),
          ),
          _DiagLine(
            label: l10n.autoNfcIsoDepLabel,
            value: report.cardInfo.isIsoDepSupported
                ? l10n.autoNfcYes
                : l10n.autoNfcNo,
          ),
          _DiagLine(
            label: l10n.autoNfcPublicInfoLabel,
            value: publicParts.isEmpty ? '—' : publicParts.join(' · '),
            ltrValue: true,
          ),
          _DiagLine(
            label: l10n.autoNfcCardAccessLabel,
            value: probe == null
                ? '—'
                : probe.cardAccessFound
                ? '${l10n.autoNfcYes} (${probe.cardAccessRawLength ?? 0} B)'
                : '${l10n.autoNfcNo} (${probe.cardAccessStatusWord ?? 'N/A'})',
          ),
          _DiagLine(
            label: l10n.autoNfcProtocolsLabel,
            value: protocols.isEmpty ? '—' : protocols.join(' | '),
            ltrValue: true,
          ),
          _DiagLine(
            label: l10n.autoNfcStatusWordsLabel,
            value: statusWords,
            ltrValue: true,
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              OutlinedButton.icon(
                onPressed: () async {
                  await Clipboard.setData(
                    ClipboardData(text: report.toRedactedDiagnosticReport()),
                  );
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text(l10n.autoNfcReportCopied)),
                    );
                  }
                },
                icon: const Icon(Icons.copy_all_outlined, size: 16),
                label: Text(l10n.autoNfcCopyReportBtn),
              ),
              if (report.supportsPaceCan)
                TextButton(
                  onPressed: () => onSwitchMode(CnieAuthMethod.paceCan),
                  child: Text(l10n.switchToPaceCan),
                ),
              if (report.supportsPaceMrz)
                TextButton(
                  onPressed: () => onSwitchMode(CnieAuthMethod.paceMrz),
                  child: Text(l10n.switchToPaceMrz),
                ),
              if (report.supportsBacMrz)
                TextButton(
                  onPressed: () => onSwitchMode(CnieAuthMethod.bacMrz),
                  child: Text(l10n.switchToBacMrz),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _DiagLine extends StatelessWidget {
  const _DiagLine({
    required this.label,
    required this.value,
    this.ltrValue = false,
  });

  final String label;
  final String value;
  final bool ltrValue;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: theme.textTheme.labelSmall?.copyWith(
              color: scheme.onSurfaceVariant,
              fontWeight: FontWeight.w700,
            ),
          ),
          Text(
            value,
            textDirection: ltrValue ? TextDirection.ltr : null,
            style: theme.textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}

/// 6 crisp OTP-style numeric boxes powered by a single hidden accessible `TextField`
/// so typing, paste, backspace, and screen readers work effortlessly in both RTL & LTR.
class _SixDigitOtpCanField extends StatelessWidget {
  const _SixDigitOtpCanField({
    required this.controller,
    required this.focusNode,
    required this.obscure,
    required this.hasError,
    required this.isValid,
    required this.onChanged,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final bool obscure;
  final bool hasError;
  final bool isValid;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = controller.text;
    final isFocused = focusNode.hasFocus;

    return Directionality(
      textDirection: TextDirection.ltr,
      child: GestureDetector(
        onTap: () => focusNode.requestFocus(),
        child: Stack(
          alignment: Alignment.center,
          children: [
            Row(
              children: [
                for (var i = 0; i < 6; i++) ...[
                  if (i > 0) const SizedBox(width: 6),
                  Expanded(
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 140),
                      height: 52,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: i < text.length
                            ? scheme.primaryContainer.withValues(alpha: 0.35)
                            : scheme.surfaceContainerLowest,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          width: (isFocused && i == text.length.clamp(0, 5))
                              ? 2.0
                              : 1.3,
                          color: hasError
                              ? scheme.error
                              : isValid
                              ? const Color(0xFF0B6E4F)
                              : (isFocused && i == text.length.clamp(0, 5))
                              ? scheme.primary
                              : scheme.outlineVariant,
                        ),
                      ),
                      child: Text(
                        i < text.length ? (obscure ? '•' : text[i]) : '',
                        style: TextStyle(
                          fontFamily: 'monospace',
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                          color: scheme.onSurface,
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
            Opacity(
              opacity: 0.0,
              child: TextField(
                controller: controller,
                focusNode: focusNode,
                keyboardType: TextInputType.number,
                maxLength: 6,
                enableSuggestions: false,
                autocorrect: false,
                autofillHints: const [],
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(6),
                ],
                onChanged: onChanged,
                decoration: const InputDecoration(
                  counterText: '',
                  border: InputBorder.none,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Optional standalone wrapper preserving `CnieNfcCanScreen` for direct navigation.
class CnieNfcCanScreen extends StatelessWidget {
  const CnieNfcCanScreen({
    super.key,
    required this.nfcController,
    required this.scanController,
    this.onOpenIdentityResults,
  });

  final NfcLabController nfcController;
  final CnieScanController scanController;
  final VoidCallback? onOpenIdentityResults;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
      children: [
        CnieNfcCanPanel(
          nfcController: nfcController,
          scanController: scanController,
        ),
      ],
    );
  }
}
