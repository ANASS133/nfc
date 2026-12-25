import 'package:material_ui/material_ui.dart';

enum BadgeTone { success, warning, error, info, neutral }

/// Compact status pill with icon and semantic tone.
class StatusBadge extends StatelessWidget {
  const StatusBadge({
    super.key,
    required this.label,
    required this.tone,
    this.icon,
  });

  final String label;
  final BadgeTone tone;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final (bg, fg) = switch (tone) {
      BadgeTone.success =>
        isDark
            ? (const Color(0xFF143D2C), const Color(0xFF8CE0B8))
            : (const Color(0xFFE6F2EC), const Color(0xFF006847)),
      BadgeTone.warning =>
        isDark
            ? (const Color(0xFF3E2D10), const Color(0xFFFFD584))
            : (const Color(0xFFFFF3DA), const Color(0xFF8A5300)),
      BadgeTone.error => (const Color(0xFFC1272D), Colors.white),
      BadgeTone.info =>
        isDark
            ? (const Color(0xFF142D47), const Color(0xFF9AC8FF))
            : (const Color(0xFFE5EFFA), const Color(0xFF0F4C81)),
      BadgeTone.neutral =>
        isDark
            ? (scheme.surfaceContainerHighest, scheme.onSurfaceVariant)
            : (const Color(0xFFF3F5F2), const Color(0xFF4B554E)),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 14, color: fg),
            const SizedBox(width: 5),
          ],
          Text(
            label,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: fg,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.2,
            ),
          ),
        ],
      ),
    );
  }
}
