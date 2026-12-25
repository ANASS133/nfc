import 'package:annex/models/apdu_models.dart';
import 'package:annex/widgets/status_badge.dart';
import 'package:material_ui/material_ui.dart';

/// Displays an ISO 7816-4 APDU request/response log entry in hexadecimal format.
class ApduLogTile extends StatelessWidget {
  const ApduLogTile({super.key, required this.entry});

  final ApduLogEntry entry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final tone = _toneForEntry(entry);

    final cmdDisplay = entry.redactCommandData && entry.commandBytes.length > 4
        ? '${formatHex(entry.commandBytes.sublist(0, 4))} [PROTECTED/REDACTED ${entry.commandBytes.length - 4} B]'
        : entry.commandHex;

    final String rspDisplay;
    if (entry.errorMessage != null) {
      rspDisplay = entry.errorMessage!;
    } else if (entry.response == null) {
      rspDisplay = 'No response';
    } else if (entry.redactResponseData && entry.response!.data.isNotEmpty) {
      rspDisplay =
          '[SENSITIVE PAYLOAD REDACTED: ${entry.response!.data.length} B]  SW ${entry.statusWordHex}';
    } else if (entry.response!.data.isEmpty) {
      rspDisplay = 'SW ${entry.statusWordHex}';
    } else {
      rspDisplay = '${entry.responseDataHex}  SW ${entry.statusWordHex}';
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                '#${entry.id}',
                style: theme.textTheme.labelMedium?.copyWith(
                  fontFamily: 'monospace',
                  color: scheme.onSurfaceVariant,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  entry.label,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (entry.secureMessagingWrapped) ...[
                const SizedBox(width: 6),
                const StatusBadge(label: 'SM', tone: BadgeTone.info),
              ],
              const SizedBox(width: 6),
              StatusBadge(label: entry.statusWordHex, tone: tone),
            ],
          ),
          const SizedBox(height: 8),
          _HexLine(
            prefix: 'C-APDU',
            value: cmdDisplay,
            accentColor: scheme.primary,
          ),
          const SizedBox(height: 4),
          _HexLine(
            prefix: 'R-APDU',
            value: rspDisplay,
            accentColor: entry.errorMessage != null
                ? scheme.error
                : scheme.secondary,
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: Text(
                  entry.statusDescription,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '${entry.duration.inMilliseconds} ms',
                style: theme.textTheme.labelSmall?.copyWith(
                  fontFamily: 'monospace',
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  BadgeTone _toneForEntry(ApduLogEntry entry) {
    if (entry.errorMessage != null || entry.response == null) {
      return BadgeTone.error;
    }
    final resp = entry.response!;
    if (resp.isSuccess) return BadgeTone.success;
    if (resp.isAccessProtected || resp.isWarning) return BadgeTone.warning;
    return BadgeTone.error;
  }
}

class _HexLine extends StatelessWidget {
  const _HexLine({
    required this.prefix,
    required this.value,
    required this.accentColor,
  });

  final String prefix;
  final String value;
  final Color accentColor;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        decoration: BoxDecoration(
          color: scheme.surfaceContainerLow,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              prefix,
              style: theme.textTheme.labelSmall?.copyWith(
                fontFamily: 'monospace',
                fontWeight: FontWeight.w800,
                color: accentColor,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: SelectableText(
                value,
                style: theme.textTheme.bodySmall?.copyWith(
                  fontFamily: 'monospace',
                  fontSize: 11.5,
                  height: 1.35,
                  color: scheme.onSurface,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
