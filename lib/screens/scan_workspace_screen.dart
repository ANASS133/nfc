import 'package:annex/l10n/l10n_helpers.dart';
import 'package:annex/models/cnie_models.dart';
import 'package:annex/models/cnie_ocr_models.dart';
import 'package:annex/screens/cnie_nfc_can_screen.dart';
import 'package:annex/services/cnie_scan_controller.dart';
import 'package:annex/services/nfc_lab_controller.dart';
import 'package:annex/widgets/digital_cnie_card.dart';
import 'package:annex/widgets/status_badge.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// Minimalist, counter-ready Moroccan CNIE NFC workspace:
/// - Compact consent strip + direct NFC panel (CNIE v2 CAN/MRZ & Auto NFC / CNIE v1)
/// - Visual Citizen ID Summary Card (tap any field to edit; secondary fields collapsible)
/// - Clean Copy / Export / View JSON modal
/// - Automatic 2-column side-by-side split-screen on landscape tablets (`width >= 820 px`)
class ScanWorkspaceScreen extends StatefulWidget {
  const ScanWorkspaceScreen({
    super.key,
    required this.scanController,
    required this.nfcController,
    required this.onOpenLabTab,
  });

  final CnieScanController scanController;
  final NfcLabController nfcController;
  final VoidCallback onOpenLabTab;

  @override
  State<ScanWorkspaceScreen> createState() => _ScanWorkspaceScreenState();
}

class _ScanWorkspaceScreenState extends State<ScanWorkspaceScreen> {
  Future<void> _copyJson() async {
    if (!widget.scanController.extractedDataConfirmed) return;
    final jsonText = widget.scanController.activeDocumentRecord.toPrettyJson();
    await Clipboard.setData(ClipboardData(text: jsonText));
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(context.l10n.jsonCopiedSnackbar)));
  }

  Future<void> _exportJson() async {
    try {
      await widget.scanController.exportStandardizedJson();
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.exportBlockedSnackbar('$error'))),
      );
    }
  }

  void _showJsonPreviewModal() {
    final l10n = context.l10n;
    final record = widget.scanController.activeDocumentRecord;
    final canExport = widget.scanController.extractedDataConfirmed;

    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Row(
          children: [
            const Icon(Icons.data_object_rounded, size: 22),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                '${l10n.viewJsonBtn} (${record.source})',
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        content: SizedBox(
          width: 480,
          child: SingleChildScrollView(
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Theme.of(ctx).colorScheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(10),
              ),
              child: SelectableText(
                record.toPrettyJson(),
                textDirection: TextDirection.ltr,
                style: const TextStyle(
                  fontFamily: 'monospace',
                  fontSize: 11.5,
                  height: 1.4,
                ),
              ),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(l10n.closeBtn),
          ),
          FilledButton.tonalIcon(
            onPressed: canExport
                ? () {
                    Navigator.of(ctx).pop();
                    _copyJson();
                  }
                : null,
            icon: const Icon(Icons.copy_rounded, size: 17),
            label: Text(l10n.copyJson),
          ),
        ],
      ),
    );
  }

  Future<void> _editFieldDialog({
    required String fieldKey,
    required String label,
    required String hint,
    required bool rtl,
    required String? currentValue,
  }) async {
    final l10n = context.l10n;
    final textController = TextEditingController(text: currentValue ?? '');
    final result = await showDialog<String?>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.correctFieldTitle(label)),
        content: TextField(
          controller: textController,
          autofocus: true,
          maxLines: fieldKey == 'mrz' ? 3 : 1,
          textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
          style: TextStyle(fontFamily: fieldKey == 'mrz' ? 'monospace' : null),
          decoration: InputDecoration(
            hintText: hint,
            helperText: l10n.leaveBlankNullHelper,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(null),
            child: Text(l10n.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(''),
            child: Text(l10n.setNull),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(textController.text),
            child: Text(l10n.save),
          ),
        ],
      ),
    );
    textController.dispose();
    if (result != null) {
      widget.scanController.updateFieldManually(fieldKey, result);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isTabletLandscape = MediaQuery.of(context).size.width >= 820;

    final resultsListenable = Listenable.merge([
      widget.scanController,
      widget.nfcController,
    ]);

    if (isTabletLandscape) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              flex: 45,
              child: ListView(
                padding: const EdgeInsets.only(bottom: 16),
                children: _buildCaptureColumnChildren(context),
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              flex: 55,
              child: ListenableBuilder(
                listenable: resultsListenable,
                builder: (context, _) => ListView(
                  padding: const EdgeInsets.only(bottom: 16),
                  children: _buildResultsColumnChildren(context),
                ),
              ),
            ),
          ],
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
      children: [
        ..._buildCaptureColumnChildren(context),
        const SizedBox(height: 14),
        ListenableBuilder(
          listenable: resultsListenable,
          builder: (context, _) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: _buildResultsColumnChildren(context),
          ),
        ),
      ],
    );
  }

  List<Widget> _buildCaptureColumnChildren(BuildContext context) {
    final scan = widget.scanController;
    final nfc = widget.nfcController;

    return [
      if (scan.isBusy) ...[
        const LinearProgressIndicator(),
        const SizedBox(height: 8),
      ],

      CnieNfcCanPanel(nfcController: nfc, scanController: scan),
    ];
  }

  List<Widget> _buildResultsColumnChildren(BuildContext context) {
    final l10n = context.l10n;
    final scan = widget.scanController;
    final nfc = widget.nfcController;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final bundle = scan.mergedBundle;
    final record = scan.activeDocumentRecord;
    final identity = nfc.identityResult;
    final canExport = scan.extractedDataConfirmed;

    final hasSecondaryData =
        record.address != null ||
        record.addressFr != null ||
        record.addressAr != null ||
        record.fatherName != null ||
        record.fatherNameFr != null ||
        record.fatherNameAr != null ||
        record.motherName != null ||
        record.motherNameFr != null ||
        record.motherNameAr != null ||
        record.civilRegistrationNumber != null ||
        record.mrz != null;

    return [
      if (bundle != null && bundle.hasInconsistencies) ...[
        _InconsistencyCard(inconsistencies: bundle.inconsistencies),
        const SizedBox(height: 10),
      ],
      if (bundle != null && bundle.validationIssues.isNotEmpty) ...[
        _ValidationCard(issues: bundle.validationIssues),
        const SizedBox(height: 10),
      ],

      if (identity?.phase == CnieReadPhase.completed) ...[
        DigitalCnieCard(
          record: record,
          photoBytes: identity?.photoBytes,
          isVerified:
              identity?.dg13SodHashVerified == true ||
              (identity?.secureMessagingEstablished ?? false),
        ),
        const SizedBox(height: 10),
      ],

      // Visual Citizen Identity Summary Card (tap any field to edit inline)
      Card(
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: scheme.outlineVariant),
        ),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Card Header: Portrait + CIN + Source + Confidence
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Container(
                    width: 56,
                    height: 70,
                    clipBehavior: Clip.antiAlias,
                    decoration: BoxDecoration(
                      color: scheme.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: scheme.outlineVariant),
                    ),
                    child:
                        identity?.photoBytes != null &&
                            identity!.photoBytes!.isNotEmpty
                        ? Image.memory(
                            identity.photoBytes!,
                            fit: BoxFit.cover,
                            cacheWidth: 280,
                            gaplessPlayback: true,
                            filterQuality: FilterQuality.medium,
                            errorBuilder: (_, _, _) => Icon(
                              Icons.broken_image_outlined,
                              size: 28,
                              color: scheme.error,
                            ),
                          )
                        : Icon(
                            Icons.badge_outlined,
                            size: 28,
                            color: scheme.onSurfaceVariant,
                          ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(
                              l10n.identityFieldsTitle(record.source),
                              style: theme.textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            if (bundle?.nfcCryptographicallyVerified == true)
                              StatusBadge(
                                label: l10n.originNfcVerified,
                                tone: BadgeTone.success,
                              ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        InkWell(
                          borderRadius: BorderRadius.circular(8),
                          onTap: () => _editFieldDialog(
                            fieldKey: 'cin_number',
                            label: l10n.fieldCin,
                            hint: 'AB123456',
                            rtl: false,
                            currentValue: record.cinNumber,
                          ),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 2),
                            child: Wrap(
                              spacing: 4,
                              runSpacing: 2,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                Text(
                                  '${l10n.fieldCin}:',
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: scheme.onSurfaceVariant,
                                  ),
                                ),
                                Text(
                                  record.cinNumber ?? '—',
                                  textDirection: TextDirection.ltr,
                                  style: theme.textTheme.titleSmall?.copyWith(
                                    fontFamily: 'monospace',
                                    fontWeight: FontWeight.w800,
                                    color: record.cinNumber != null
                                        ? scheme.primary
                                        : scheme.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        Text(
                          l10n.tapFieldToEditHint,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const Divider(height: 20),

              // Clean 2-column primary field grid with per-field source provenance (NFC / OCR / Manual)
              _TwoColRow(
                left: _TappableIdField(
                  label: l10n.fieldFirstNameFr,
                  value: record.firstNameFr,
                  origin: bundle?.provenance['first_name_fr']?.origin,
                  rtl: false,
                  onTap: () => _editFieldDialog(
                    fieldKey: 'first_name_fr',
                    label: l10n.fieldFirstNameFr,
                    hint: 'YOUSSEF',
                    rtl: false,
                    currentValue: record.firstNameFr,
                  ),
                ),
                right: _TappableIdField(
                  label: l10n.fieldLastNameFr,
                  value: record.lastNameFr,
                  origin: bundle?.provenance['last_name_fr']?.origin,
                  rtl: false,
                  onTap: () => _editFieldDialog(
                    fieldKey: 'last_name_fr',
                    label: l10n.fieldLastNameFr,
                    hint: 'BENALI',
                    rtl: false,
                    currentValue: record.lastNameFr,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              _TwoColRow(
                left: _TappableIdField(
                  label: l10n.fieldFirstNameAr,
                  value: record.firstNameAr,
                  origin: bundle?.provenance['first_name_ar']?.origin,
                  rtl: true,
                  onTap: () => _editFieldDialog(
                    fieldKey: 'first_name_ar',
                    label: l10n.fieldFirstNameAr,
                    hint: 'يوسف',
                    rtl: true,
                    currentValue: record.firstNameAr,
                  ),
                ),
                right: _TappableIdField(
                  label: l10n.fieldLastNameAr,
                  value: record.lastNameAr,
                  origin: bundle?.provenance['last_name_ar']?.origin,
                  rtl: true,
                  onTap: () => _editFieldDialog(
                    fieldKey: 'last_name_ar',
                    label: l10n.fieldLastNameAr,
                    hint: 'بنعلي',
                    rtl: true,
                    currentValue: record.lastNameAr,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              _TwoColRow(
                left: _TappableIdField(
                  label: l10n.fieldBirthDate,
                  value: record.birthDate,
                  origin: bundle?.provenance['birth_date']?.origin,
                  rtl: false,
                  monospace: true,
                  onTap: () => _editFieldDialog(
                    fieldKey: 'birth_date',
                    label: l10n.fieldBirthDate,
                    hint: 'YYYY-MM-DD',
                    rtl: false,
                    currentValue: record.birthDate,
                  ),
                ),
                right: _TappableIdField(
                  label: l10n.fieldExpiryDate,
                  value: record.expiryDate,
                  origin: bundle?.provenance['expiry_date']?.origin,
                  rtl: false,
                  monospace: true,
                  onTap: () => _editFieldDialog(
                    fieldKey: 'expiry_date',
                    label: l10n.fieldExpiryDate,
                    hint: 'YYYY-MM-DD',
                    rtl: false,
                    currentValue: record.expiryDate,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              _TwoColRow(
                left: _TappableIdField(
                  label: l10n.fieldBirthPlaceFr,
                  value: record.birthPlaceFr,
                  origin: bundle?.provenance['birth_place_fr']?.origin,
                  rtl: false,
                  onTap: () => _editFieldDialog(
                    fieldKey: 'birth_place_fr',
                    label: l10n.fieldBirthPlaceFr,
                    hint: 'SETTAT',
                    rtl: false,
                    currentValue: record.birthPlaceFr,
                  ),
                ),
                right: _TappableIdField(
                  label: l10n.fieldBirthPlaceAr,
                  value: record.birthPlaceAr,
                  origin: bundle?.provenance['birth_place_ar']?.origin,
                  rtl: true,
                  onTap: () => _editFieldDialog(
                    fieldKey: 'birth_place_ar',
                    label: l10n.fieldBirthPlaceAr,
                    hint: 'سطات',
                    rtl: true,
                    currentValue: record.birthPlaceAr,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              _TwoColRow(
                left: _TappableIdField(
                  label: l10n.fieldNationality,
                  value: record.nationality,
                  origin: bundle?.provenance['nationality']?.origin,
                  rtl: false,
                  monospace: true,
                  onTap: () => _editFieldDialog(
                    fieldKey: 'nationality',
                    label: l10n.fieldNationality,
                    hint: 'MAR',
                    rtl: false,
                    currentValue: record.nationality,
                  ),
                ),
                right: _TappableIdField(
                  label: l10n.fieldGender,
                  value: record.gender,
                  origin: bundle?.provenance['gender']?.origin,
                  rtl: false,
                  monospace: true,
                  onTap: () => _editFieldDialog(
                    fieldKey: 'gender',
                    label: l10n.fieldGender,
                    hint: 'M / F',
                    rtl: false,
                    currentValue: record.gender,
                  ),
                ),
              ),

              // Secondary fields tucked cleanly in an accordion (auto-expanded when populated)
              const SizedBox(height: 6),
              Theme(
                data: theme.copyWith(dividerColor: Colors.transparent),
                child: ExpansionTile(
                  tilePadding: EdgeInsets.zero,
                  childrenPadding: const EdgeInsets.only(top: 6),
                  dense: true,
                  initiallyExpanded: hasSecondaryData,
                  title: Text(
                    l10n.moreDetailsLabel,
                    style: theme.textTheme.labelMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                  children: [
                    _TappableIdField(
                      label: l10n.fieldCivilRegNumber,
                      value: record.civilRegistrationNumber,
                      origin: bundle
                          ?.provenance['civil_registration_number']
                          ?.origin,
                      rtl: false,
                      monospace: true,
                      onTap: () => _editFieldDialog(
                        fieldKey: 'civil_registration_number',
                        label: l10n.fieldCivilRegNumber,
                        hint: '—',
                        rtl: false,
                        currentValue: record.civilRegistrationNumber,
                      ),
                    ),
                    const SizedBox(height: 8),
                    _TwoColRow(
                      left: _TappableIdField(
                        label: l10n.fieldAddressFr,
                        value: record.addressFr ?? record.address,
                        origin:
                            bundle?.provenance['address_fr']?.origin ??
                            bundle?.provenance['address']?.origin,
                        rtl: false,
                        onTap: () => _editFieldDialog(
                          fieldKey: 'address_fr',
                          label: l10n.fieldAddressFr,
                          hint: '—',
                          rtl: false,
                          currentValue: record.addressFr ?? record.address,
                        ),
                      ),
                      right: _TappableIdField(
                        label: l10n.fieldAddressAr,
                        value: record.addressAr,
                        origin: bundle?.provenance['address_ar']?.origin,
                        rtl: true,
                        onTap: () => _editFieldDialog(
                          fieldKey: 'address_ar',
                          label: l10n.fieldAddressAr,
                          hint: '—',
                          rtl: true,
                          currentValue: record.addressAr,
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    _TwoColRow(
                      left: _TappableIdField(
                        label: l10n.fieldFatherNameFr,
                        value: record.fatherNameFr,
                        origin: bundle?.provenance['father_name_fr']?.origin,
                        rtl: false,
                        onTap: () => _editFieldDialog(
                          fieldKey: 'father_name_fr',
                          label: l10n.fieldFatherNameFr,
                          hint: '—',
                          rtl: false,
                          currentValue: record.fatherNameFr,
                        ),
                      ),
                      right: _TappableIdField(
                        label: l10n.fieldFatherNameAr,
                        value: record.fatherNameAr ?? record.fatherName,
                        origin:
                            bundle?.provenance['father_name_ar']?.origin ??
                            bundle?.provenance['father_name']?.origin,
                        rtl: true,
                        onTap: () => _editFieldDialog(
                          fieldKey: 'father_name_ar',
                          label: l10n.fieldFatherNameAr,
                          hint: '—',
                          rtl: true,
                          currentValue:
                              record.fatherNameAr ?? record.fatherName,
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    _TwoColRow(
                      left: _TappableIdField(
                        label: l10n.fieldMotherNameFr,
                        value: record.motherNameFr,
                        origin: bundle?.provenance['mother_name_fr']?.origin,
                        rtl: false,
                        onTap: () => _editFieldDialog(
                          fieldKey: 'mother_name_fr',
                          label: l10n.fieldMotherNameFr,
                          hint: '—',
                          rtl: false,
                          currentValue: record.motherNameFr,
                        ),
                      ),
                      right: _TappableIdField(
                        label: l10n.fieldMotherNameAr,
                        value: record.motherNameAr ?? record.motherName,
                        origin:
                            bundle?.provenance['mother_name_ar']?.origin ??
                            bundle?.provenance['mother_name']?.origin,
                        rtl: true,
                        onTap: () => _editFieldDialog(
                          fieldKey: 'mother_name_ar',
                          label: l10n.fieldMotherNameAr,
                          hint: '—',
                          rtl: true,
                          currentValue:
                              record.motherNameAr ?? record.motherName,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
      const SizedBox(height: 12),

      // Compact Confirmation & JSON Actions Card (raw JSON opens in a clean modal)
      Card(
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: scheme.outlineVariant),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                dense: true,
                value: scan.extractedDataConfirmed,
                onChanged: (v) => scan.setExtractedDataConfirmed(v ?? false),
                title: Text(
                  l10n.confirmExtractedCheckbox,
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  FilledButton.icon(
                    onPressed: canExport ? _exportJson : null,
                    icon: const Icon(Icons.ios_share_rounded, size: 17),
                    label: Text(l10n.exportJson),
                  ),
                  OutlinedButton.icon(
                    onPressed: canExport ? _copyJson : null,
                    icon: const Icon(Icons.copy_rounded, size: 17),
                    label: Text(l10n.copyJson),
                  ),
                  OutlinedButton.icon(
                    onPressed: _showJsonPreviewModal,
                    icon: const Icon(Icons.data_object_rounded, size: 17),
                    label: Text(l10n.viewJsonBtn),
                  ),
                  IconButton(
                    tooltip: l10n.wipeSessionData,
                    onPressed: scan.wipeAllCardData,
                    icon: const Icon(
                      Icons.cleaning_services_outlined,
                      size: 19,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    ];
  }
}

class _TwoColRow extends StatelessWidget {
  const _TwoColRow({required this.left, required this.right});

  final Widget left;
  final Widget right;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: left),
        const SizedBox(width: 8),
        Expanded(child: right),
      ],
    );
  }
}

class _TappableIdField extends StatelessWidget {
  const _TappableIdField({
    required this.label,
    required this.value,
    required this.rtl,
    required this.onTap,
    this.origin,
    this.monospace = false,
  });

  final String label;
  final String? value;
  final bool rtl;
  final FieldOrigin? origin;
  final bool monospace;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final hasValue = value != null && value!.isNotEmpty;

    return Material(
      color: scheme.surfaceContainerLow,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  if (origin != null) ...[
                    const SizedBox(width: 4),
                    Icon(
                      switch (origin!) {
                        FieldOrigin.nfcChip ||
                        FieldOrigin.nfcCryptographicallyVerified ||
                        FieldOrigin.nfcAndOcrMatch => Icons.verified_outlined,
                        FieldOrigin.ocr => Icons.photo_camera_outlined,
                        FieldOrigin.manual => Icons.edit_outlined,
                      },
                      size: 13,
                      color: origin!.isCryptographicallyVerified
                          ? const Color(0xFF006847)
                          : scheme.onSurfaceVariant,
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 2),
              Text(
                hasValue ? value! : '—',
                textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontFamily: monospace || !hasValue ? 'monospace' : null,
                  fontSize: monospace ? 12 : 13.5,
                  fontWeight: hasValue ? FontWeight.w700 : FontWeight.w400,
                  color: hasValue ? scheme.onSurface : scheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _InconsistencyCard extends StatelessWidget {
  const _InconsistencyCard({required this.inconsistencies});
  final List<CnieInconsistency> inconsistencies;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: scheme.errorContainer,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            context.l10n.inconsistenciesTitle(inconsistencies.length),
            style: theme.textTheme.titleSmall?.copyWith(
              color: scheme.onErrorContainer,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 4),
          for (final item in inconsistencies)
            Text(
              '• ${item.fieldLabel}: ${item.ocrValue} vs ${item.nfcValue}',
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.onErrorContainer,
                fontWeight: FontWeight.w600,
              ),
            ),
        ],
      ),
    );
  }
}

class _ValidationCard extends StatelessWidget {
  const _ValidationCard({required this.issues});
  final List<ValidationIssue> issues;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF6E5),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE5C17A)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            context.l10n.validationWarningsTitle(issues.length),
            style: theme.textTheme.titleSmall?.copyWith(
              color: const Color(0xFF7A4900),
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 4),
          for (final issue in issues)
            Text(
              '• [${issue.fieldKey}] ${issue.message}',
              style: theme.textTheme.bodySmall?.copyWith(
                color: const Color(0xFF6B4000),
              ),
            ),
        ],
      ),
    );
  }
}
