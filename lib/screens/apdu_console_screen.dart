import 'package:annex/l10n/l10n_helpers.dart';
import 'package:annex/services/apdu_service.dart';
import 'package:annex/services/nfc_lab_controller.dart';
import 'package:annex/widgets/apdu_log_tile.dart';
import 'package:annex/widgets/section_card.dart';
import 'package:annex/widgets/status_badge.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// APDU Console screen: documented read-only ISO 7816-4 commands and hex transcript viewer.
class ApduConsoleScreen extends StatefulWidget {
  const ApduConsoleScreen({super.key, required this.controller});

  final NfcLabController controller;

  @override
  State<ApduConsoleScreen> createState() => _ApduConsoleScreenState();
}

class _ApduConsoleScreenState extends State<ApduConsoleScreen> {
  final TextEditingController _hexController = TextEditingController(
    text: '00 A4 04 0C 07 A0 00 00 02 47 10 01',
  );
  bool _newestFirst = true;

  @override
  void dispose() {
    _hexController.dispose();
    super.dispose();
  }

  void _exportRedactedLog() {
    final text = widget.controller.exportRedactedDiagnostics();
    Clipboard.setData(ClipboardData(text: text));
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(context.l10n.apduLogCopiedSnack)));
  }

  Future<void> _sendCustomApdu() async {
    FocusScope.of(context).unfocus();
    await widget.controller.sendManualReadOnlyApdu(_hexController.text);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final controller = widget.controller;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final logs = _newestFirst
        ? controller.apduLogs.reversed.toList(growable: false)
        : controller.apduLogs;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          alignment: WrapAlignment.spaceBetween,
          children: [
            StatusBadge(
              label: controller.isIsoDepConnected
                  ? l10n.isoDepLinkActive
                  : l10n.noCardConnected,
              tone: controller.isIsoDepConnected
                  ? BadgeTone.success
                  : BadgeTone.neutral,
              icon: controller.isIsoDepConnected ? Icons.link : Icons.link_off,
            ),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                OutlinedButton.icon(
                  onPressed: controller.apduLogs.isEmpty
                      ? null
                      : _exportRedactedLog,
                  icon: const Icon(Icons.copy_all_outlined, size: 16),
                  label: Text(l10n.exportRedacted),
                ),
                const SizedBox(width: 6),
                IconButton(
                  tooltip: l10n.clearApduLogTooltip,
                  onPressed: controller.apduLogs.isEmpty
                      ? null
                      : controller.clearApduLogs,
                  icon: const Icon(Icons.delete_sweep_outlined),
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (controller.lastError != null) ...[
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: scheme.errorContainer,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              controller.lastError!,
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.onErrorContainer,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          const SizedBox(height: 12),
        ],
        SectionCard(
          title: l10n.documentedCmdsTitle,
          subtitle: l10n.documentedCmdsSubtitle,
          icon: Icons.playlist_play_rounded,
          child: Column(
            children: [
              for (final cmd in ApduService.documentedCommands)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Material(
                    color: scheme.surfaceContainerLow,
                    borderRadius: BorderRadius.circular(12),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: controller.isIsoDepConnected && !controller.isBusy
                          ? () => controller.sendDocumentedCommand(cmd)
                          : null,
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          cmd.title,
                                          style: theme.textTheme.titleSmall
                                              ?.copyWith(
                                                fontWeight: FontWeight.w700,
                                              ),
                                        ),
                                      ),
                                      Text(
                                        cmd.specificationRef,
                                        style: theme.textTheme.labelSmall
                                            ?.copyWith(
                                              color: scheme.primary,
                                              fontWeight: FontWeight.w600,
                                            ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    cmd.commandHex,
                                    textDirection: TextDirection.ltr,
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      fontFamily: 'monospace',
                                      fontWeight: FontWeight.w700,
                                      color: scheme.onSurface,
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    cmd.description,
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      color: scheme.onSurfaceVariant,
                                      fontSize: 12,
                                    ),
                                  ),
                                  if (cmd.requiresAuthNote != null) ...[
                                    const SizedBox(height: 4),
                                    StatusBadge(
                                      label: cmd.requiresAuthNote!,
                                      tone: BadgeTone.warning,
                                      icon: Icons.lock_outline,
                                    ),
                                  ],
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            Icon(
                              Icons.send_rounded,
                              size: 18,
                              color:
                                  controller.isIsoDepConnected &&
                                      !controller.isBusy
                                  ? scheme.primary
                                  : scheme.outline,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        SectionCard(
          title: l10n.customApduTitle,
          subtitle: l10n.customApduSubtitle,
          icon: Icons.terminal_outlined,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                controller: _hexController,
                textDirection: TextDirection.ltr,
                style: const TextStyle(fontFamily: 'monospace', fontSize: 13),
                textCapitalization: TextCapitalization.characters,
                decoration: InputDecoration(
                  hintText: '00 A4 00 0C 02 3F 00',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  isDense: true,
                ),
              ),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: controller.isIsoDepConnected && !controller.isBusy
                      ? _sendCustomApdu
                      : null,
                  icon: const Icon(Icons.play_arrow_rounded),
                  label: Text(l10n.sendReadOnlyApdu),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        SectionCard(
          title: l10n.apduExchangeLogTitle(logs.length),
          subtitle: l10n.apduExchangeLogSubtitle,
          icon: Icons.receipt_long_outlined,
          trailing: TextButton.icon(
            onPressed: () => setState(() => _newestFirst = !_newestFirst),
            icon: Icon(
              _newestFirst ? Icons.arrow_downward : Icons.arrow_upward,
              size: 16,
            ),
            label: Text(_newestFirst ? l10n.newestLabel : l10n.oldestLabel),
          ),
          child: logs.isEmpty
              ? Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Text(
                    l10n.noApduExchanged,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                )
              : Column(
                  children: [
                    for (final entry in logs) ApduLogTile(entry: entry),
                  ],
                ),
        ),
      ],
    );
  }
}
