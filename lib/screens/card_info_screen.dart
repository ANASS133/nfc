import 'package:annex/l10n/l10n_helpers.dart';
import 'package:annex/models/card_technical_info.dart';
import 'package:annex/models/cnie_models.dart';
import 'package:annex/models/cnie_ocr_models.dart';
import 'package:annex/services/cnie_scan_controller.dart';
import 'package:annex/services/nfc_lab_controller.dart';
import 'package:annex/widgets/info_row.dart';
import 'package:annex/widgets/section_card.dart';
import 'package:annex/widgets/status_badge.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// Card Information screen: raw Android NFC / ISO-DEP parameters, non-invasive CNIE protocol probe,
/// per-Data-Group read diagnostics, and field provenance.
class CardInfoScreen extends StatelessWidget {
  const CardInfoScreen({
    super.key,
    required this.controller,
    this.scanController,
  });

  final NfcLabController controller;
  final CnieScanController? scanController;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final card = controller.cardInfo;
    final probe = controller.probeResult;

    if (card == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.credit_card_off_outlined,
                size: 54,
                color: scheme.onSurfaceVariant.withValues(alpha: 0.6),
              ),
              const SizedBox(height: 12),
              Text(
                l10n.noCardDetectedTitle,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                l10n.noCardDetectedSubtitle,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
      children: [
        SectionCard(
          title: l10n.nfcTechProfileTitle,
          subtitle: l10n.nfcTechProfileSubtitle,
          icon: Icons.memory_outlined,
          trailing: StatusBadge(
            label: card.isIsoDepSupported
                ? l10n.isoDepCompatible
                : l10n.noIsoDep,
            tone: card.isIsoDepSupported ? BadgeTone.success : BadgeTone.error,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              InfoRow(
                label: l10n.tagUidLabel,
                value: card.tagIdHex ?? l10n.notExposedByCard,
                monospace: true,
                trailing: card.tagIdHex == null
                    ? null
                    : IconButton(
                        tooltip: l10n.copyUidTooltip,
                        visualDensity: VisualDensity.compact,
                        icon: const Icon(Icons.copy, size: 16),
                        onPressed: () {
                          Clipboard.setData(
                            ClipboardData(text: card.tagIdHex!),
                          );
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text(l10n.uidCopiedSnack)),
                          );
                        },
                      ),
              ),
              InfoRow(
                label: l10n.isoDepCompatible,
                value: card.isIsoDepSupported ? l10n.yesIso14443 : l10n.noLabel,
              ),
              InfoRow(label: l10n.rfModulationLabel, value: card.rfModulation),
              InfoRow(
                label: l10n.historicalBytesLabel,
                value: card.historicalBytesHex ?? l10n.notAvailableLabel,
                monospace: true,
              ),
              if (card.hiLayerResponseHex != null)
                InfoRow(
                  label: l10n.hiLayerResponseLabel,
                  value: card.hiLayerResponseHex!,
                  monospace: true,
                ),
              if (card.atqaHex != null)
                InfoRow(
                  label: 'NFC-A ATQA / SAK',
                  value: '${card.atqaHex} / ${card.sakHex ?? 'N/A'}',
                  monospace: true,
                ),
              if (card.nfcBProtocolInfoHex != null)
                InfoRow(
                  label: 'NFC-B Protocol Info',
                  value: card.nfcBProtocolInfoHex!,
                  monospace: true,
                ),
              if (card.nfcBApplicationDataHex != null)
                InfoRow(
                  label: 'NFC-B App Data',
                  value: card.nfcBApplicationDataHex!,
                  monospace: true,
                ),
              InfoRow(
                label: l10n.maxTransceiveLabel,
                value: card.maxTransceiveLength != null
                    ? '${card.maxTransceiveLength} B'
                    : l10n.notAvailableLabel,
                monospace: true,
              ),
              InfoRow(
                label: l10n.isoDepTimeoutLabel,
                value: card.timeoutMs != null
                    ? '${card.timeoutMs} ms'
                    : l10n.defaultLabel,
                monospace: true,
              ),
              InfoRow(
                label: l10n.extendedApduLabel,
                value: card.isExtendedLengthApduSupported == null
                    ? l10n.unknownLabel
                    : (card.isExtendedLengthApduSupported!
                          ? l10n.supportedLabel
                          : l10n.notSupportedLabel),
                showDivider: false,
              ),
              const SizedBox(height: 12),
              Text(
                l10n.nfcTechnologiesLabel,
                style: theme.textTheme.labelMedium?.copyWith(
                  color: scheme.onSurfaceVariant,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              if (card.technologies.isEmpty)
                Text(
                  l10n.noneReportedLabel,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                )
              else
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final tech in card.shortTechnologies)
                      Chip(
                        label: Text(
                          tech,
                          style: const TextStyle(
                            fontFamily: 'monospace',
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        visualDensity: VisualDensity.compact,
                      ),
                  ],
                ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        _ProtocolDiscoveryCard(
          card: card,
          probe: probe,
          isConnected: controller.isIsoDepConnected,
          isBusy: controller.isBusy,
          onRunProbe: controller.probeCardProtocols,
        ),
        if (controller.identityResult != null) ...[
          const SizedBox(height: 16),
          _DataGroupDiagnosticsCard(identity: controller.identityResult!),
          if (controller.identityResult!.dg13RawText != null &&
              controller.identityResult!.dg13RawText!.isNotEmpty) ...[
            const SizedBox(height: 16),
            _LocalDg13InspectorCard(identity: controller.identityResult!),
          ],
          const SizedBox(height: 16),
          _FieldProvenanceCard(
            identity: controller.identityResult!,
            bundle: scanController?.mergedBundle,
          ),
        ],
      ],
    );
  }
}

class _ProtocolDiscoveryCard extends StatelessWidget {
  const _ProtocolDiscoveryCard({
    required this.card,
    required this.probe,
    required this.isConnected,
    required this.isBusy,
    required this.onRunProbe,
  });

  final CardTechnicalInfo card;
  final CnieProtocolProbeResult? probe;
  final bool isConnected;
  final bool isBusy;
  final VoidCallback onRunProbe;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return SectionCard(
      title: l10n.protocolDiscoveryTitle,
      subtitle: l10n.protocolDiscoverySubtitle,
      icon: Icons.policy_outlined,
      trailing: FilledButton.tonalIcon(
        onPressed: isConnected && !isBusy ? onRunProbe : null,
        icon: const Icon(Icons.search, size: 16),
        label: Text(probe == null ? l10n.probeBtn : l10n.reProbeBtn),
      ),
      child: probe == null
          ? Text(
              card.isIsoDepSupported
                  ? l10n.probeHintIsoDep
                  : l10n.probeHintNoIsoDep,
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                InfoRow(
                  label: 'SELECT MF (3F00)',
                  value: probe!.masterFileStatusWord ?? 'N/A',
                  monospace: true,
                ),
                InfoRow(
                  label: 'EF.CardAccess (011C)',
                  value: probe!.cardAccessFound
                      ? 'Readable (${probe!.cardAccessRawLength} bytes)'
                      : 'Not readable (SW ${probe!.cardAccessStatusWord ?? 'N/A'})',
                ),
                InfoRow(
                  label: 'ICAO eMRTD Applet',
                  value: probe!.icaoAppletSelected
                      ? 'Selected (SW ${probe!.icaoAppletStatusWord})'
                      : 'Not found / rejected (SW ${probe!.icaoAppletStatusWord ?? 'N/A'})',
                ),
                if (probe!.dg1UnauthenticatedStatusWord != null)
                  InfoRow(
                    label: 'Unauthenticated EF.DG1',
                    value: probe!.dg1UnauthenticatedStatusWord == '6982'
                        ? 'SW 6982 (Protected — auth required)'
                        : 'SW ${probe!.dg1UnauthenticatedStatusWord}',
                    monospace: true,
                  ),
                const SizedBox(height: 10),
                Text(
                  'Advertised PACE Profiles',
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: scheme.onSurfaceVariant,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 6),
                if (probe!.paceCapabilities.isEmpty)
                  Text(
                    'No PACE SecurityInfo entries detected in EF.CardAccess.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  )
                else
                  for (final cap in probe!.paceCapabilities)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  cap.displayName,
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                Text(
                                  'OID ${cap.oid} • v${cap.version}',
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    fontFamily: 'monospace',
                                    color: scheme.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          StatusBadge(
                            label: cap.isSupportedByClient
                                ? 'Supported'
                                : 'Unsupported',
                            tone: cap.isSupportedByClient
                                ? BadgeTone.success
                                : BadgeTone.warning,
                          ),
                        ],
                      ),
                    ),
                const SizedBox(height: 10),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: scheme.surfaceContainerLow,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    probe!.summary,
                    style: theme.textTheme.bodySmall?.copyWith(height: 1.4),
                  ),
                ),
              ],
            ),
    );
  }
}

class _DataGroupDiagnosticsCard extends StatelessWidget {
  const _DataGroupDiagnosticsCard({required this.identity});

  final CnieIdentityResult identity;

  BadgeTone _toneForDg(DataGroupStatus status) => switch (status) {
    DataGroupStatus.read => BadgeTone.success,
    DataGroupStatus.protected => BadgeTone.warning,
    DataGroupStatus.unavailable => BadgeTone.neutral,
    DataGroupStatus.decodingError ||
    DataGroupStatus.transportError => BadgeTone.error,
  };

  String _labelForDg(DataGroupStatus status) => switch (status) {
    DataGroupStatus.read => 'Read',
    DataGroupStatus.protected => 'Protected',
    DataGroupStatus.unavailable => 'Unavailable',
    DataGroupStatus.decodingError => 'Decode Error',
    DataGroupStatus.transportError => 'Transport Err',
  };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final reports = identity.dataGroupReports;

    return SectionCard(
      title: 'Data Group Read Status',
      subtitle: identity.comAdvertisedGroups.isNotEmpty
          ? 'EF.COM advertises: ${identity.comAdvertisedGroups.join(', ')}'
          : 'Per-DG access control & decoding report',
      icon: Icons.folder_shared_outlined,
      trailing: StatusBadge(
        label: '${identity.dataGroupsRead.length} read',
        tone: identity.dataGroupsRead.isNotEmpty
            ? BadgeTone.success
            : BadgeTone.neutral,
      ),
      child: reports.isEmpty
          ? Text(
              identity.dataGroupsRead.isEmpty
                  ? 'No Data Group report recorded yet.'
                  : 'Read: ${identity.dataGroupsRead.join(', ')}',
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final r in reports)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SizedBox(
                          width: 54,
                          child: Text(
                            r.dg,
                            style: const TextStyle(
                              fontFamily: 'monospace',
                              fontWeight: FontWeight.w800,
                              fontSize: 12,
                            ),
                          ),
                        ),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                r.detail ??
                                    'SW ${r.statusWord ?? 'N/A'}${r.byteLength != null ? ' • ${r.byteLength} B' : ''}',
                                style: theme.textTheme.bodySmall,
                              ),
                              Text(
                                'COM: ${r.advertisedInCom == null ? 'n/a' : (r.advertisedInCom! ? 'yes' : 'no')} • '
                                'Read: ${r.readStatus ?? r.status.name} • '
                                'Decode: ${r.decodingStatus ?? 'n/a'}'
                                '${r.statusWord != null ? ' • SW ${r.statusWord}' : ''}'
                                '${r.byteLength != null ? ' • ${r.byteLength} B' : ''}',
                                style: theme.textTheme.labelSmall?.copyWith(
                                  fontFamily: 'monospace',
                                  color: scheme.onSurfaceVariant,
                                ),
                              ),
                              if (r.decodingException != null &&
                                  r.decodingException!.isNotEmpty)
                                Text(
                                  'Exception: ${r.decodingException}',
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    color: scheme.error,
                                    fontFamily: 'monospace',
                                  ),
                                ),
                              if (r.tlvTags.isNotEmpty) ...[
                                const SizedBox(height: 4),
                                Wrap(
                                  spacing: 4,
                                  runSpacing: 4,
                                  children: [
                                    for (final t in r.tlvTags)
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 6,
                                          vertical: 2,
                                        ),
                                        decoration: BoxDecoration(
                                          color: t.hasArabicUnicode
                                              ? const Color(0xFF0A5C3F)
                                                    .withValues(alpha: 0.12)
                                              : scheme.surfaceContainerHighest,
                                          borderRadius: BorderRadius.circular(
                                            4,
                                          ),
                                        ),
                                        child: Text(
                                          '${t.tag} (${t.length}B ${t.encoding}${t.hasArabicUnicode ? ' AR' : ''})',
                                          style: const TextStyle(
                                            fontFamily: 'monospace',
                                            fontSize: 10,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        StatusBadge(
                          label: _labelForDg(r.status),
                          tone: _toneForDg(r.status),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
    );
  }
}

class _FieldProvenanceCard extends StatelessWidget {
  const _FieldProvenanceCard({required this.identity, this.bundle});

  final CnieIdentityResult identity;
  final CnieExtractionBundle? bundle;

  BadgeTone _toneForField(IdentityFieldStatus status) => switch (status) {
    IdentityFieldStatus.retrieved => BadgeTone.success,
    IdentityFieldStatus.protected => BadgeTone.warning,
    IdentityFieldStatus.unsupported => BadgeTone.neutral,
    IdentityFieldStatus.error => BadgeTone.error,
  };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final fields = identity.allFields;

    return SectionCard(
      title: 'Field Provenance & Separation',
      subtitle: 'Distinguishes CIN vs MRZ Document Number, NFC vs OCR, and protected vs unavailable fields',
      icon: Icons.verified_user_outlined,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final f in fields)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          f.label,
                          style: theme.textTheme.labelMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          f.value ?? f.detail ?? f.status.label,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: f.value != null
                                ? scheme.onSurface
                                : scheme.onSurfaceVariant,
                          ),
                        ),
                        Text(
                          f.source ?? 'N/A',
                          style: theme.textTheme.labelSmall?.copyWith(
                            fontFamily: 'monospace',
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  StatusBadge(
                    label: f.status.label,
                    tone: _toneForField(f.status),
                  ),
                ],
              ),
            ),
          if (bundle != null && bundle!.provenance.isNotEmpty) ...[
            const Divider(height: 16),
            Text(
              'Merged Record Provenance (NFC + OCR)',
              style: theme.textTheme.labelMedium?.copyWith(
                fontWeight: FontWeight.w700,
                color: scheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 6),
            for (final entry in bundle!.provenance.entries)
              InfoRow(
                label: entry.key,
                value:
                    '${entry.value.origin.label}${entry.value.detail != null ? ' (${entry.value.detail})' : ''}',
                monospace: true,
              ),
          ],
          const Divider(height: 16),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'DG2 Portrait',
                      style: theme.textTheme.labelMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      identity.photoDetail ?? identity.photoStatus.label,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              StatusBadge(
                label: identity.photoStatus.label,
                tone: _toneForField(identity.photoStatus),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Temporary local-only cardholder viewer for `EF.DG13` tag `0C` UTF-8 text.
/// Held strictly in volatile RAM; never logged or exported to redacted reports.
class _LocalDg13InspectorCard extends StatefulWidget {
  const _LocalDg13InspectorCard({required this.identity});

  final CnieIdentityResult identity;

  @override
  State<_LocalDg13InspectorCard> createState() =>
      _LocalDg13InspectorCardState();
}

class _LocalDg13InspectorCardState extends State<_LocalDg13InspectorCard> {
  bool _revealed = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final parsed = widget.identity.dg13Parsed;
    final rawText = widget.identity.dg13RawText ?? '';

    return SectionCard(
      title: 'Local-Only DG13 Viewer (Tag 0C)',
      subtitle:
          'Volatile RAM only — never logged or sent externally • Format: ${parsed?.format.name ?? 'plainText'}',
      icon: Icons.visibility_outlined,
      trailing: TextButton.icon(
        onPressed: () => setState(() => _revealed = !_revealed),
        icon: Icon(
          _revealed ? Icons.visibility_off_outlined : Icons.visibility_outlined,
          size: 16,
        ),
        label: Text(_revealed ? 'Hide' : 'Inspect'),
      ),
      child: !_revealed
          ? Text(
              'Tap "Inspect" for local cardholder review of decoded DG13 UTF-8 content '
              '(${rawText.length} chars, EF.SOD ${widget.identity.dg13SodHashVerified == true ? 'VERIFIED' : 'unverified'}).',
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (parsed?.delimiter != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Text(
                      'Detected delimiter: "${parsed!.delimiter}" • ${parsed.segments.length} segments',
                      style: theme.textTheme.labelSmall?.copyWith(
                        fontFamily: 'monospace',
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: scheme.surfaceContainerLow,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: scheme.outlineVariant),
                  ),
                  child: SelectableText(
                    rawText,
                    style: const TextStyle(fontSize: 13, height: 1.45),
                  ),
                ),
                if (parsed != null) ...[
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Redacted Structure (${parsed.segmentMetadata.length} segments, ${parsed.unmappedSegments.length} unmapped)',
                          style: theme.textTheme.labelSmall?.copyWith(
                            fontFamily: 'monospace',
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                      TextButton.icon(
                        onPressed: () {
                          Clipboard.setData(
                            ClipboardData(
                              text: parsed.toRedactedStructureReport(),
                            ),
                          );
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text(
                                'Redacted DG13 structure copied (no personal values).',
                              ),
                            ),
                          );
                        },
                        icon: const Icon(Icons.copy, size: 15),
                        label: const Text('Copy Structure'),
                      ),
                    ],
                  ),
                  for (final seg in parsed.segmentMetadata)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 2),
                      child: Text(
                        '[${seg.index}] ${seg.label != null ? '${seg.label} • ' : ''}'
                        '${seg.length}c/${seg.byteLength}B • ${seg.script} -> ${seg.mappedField ?? 'unmapped'}',
                        style: const TextStyle(
                          fontFamily: 'monospace',
                          fontSize: 11,
                        ),
                      ),
                    ),
                ],
              ],
            ),
    );
  }
}
