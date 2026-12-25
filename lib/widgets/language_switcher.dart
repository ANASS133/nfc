import 'package:annex/services/locale_controller.dart';
import 'package:material_ui/material_ui.dart';

/// Permanent compact segmented language switcher (`العربية | Français`) designed
/// for the top AppBar on every screen without overflowing narrow phones or tablets.
class AppBarLanguageSwitcher extends StatelessWidget {
  const AppBarLanguageSwitcher({super.key, this.controller});

  final LocaleController? controller;

  @override
  Widget build(BuildContext context) {
    final ctrl = controller ?? LocaleScope.maybeOf(context);
    if (ctrl == null) return const SizedBox.shrink();

    final scheme = Theme.of(context).colorScheme;
    final isAr = ctrl.isArabic;

    return Directionality(
      // Keep the visual pill order consistent (`العربية | Français`) in both LTR and RTL.
      textDirection: TextDirection.ltr,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
        child: Container(
          decoration: BoxDecoration(
            color: scheme.surfaceContainerHighest.withValues(alpha: 0.85),
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: scheme.outlineVariant),
          ),
          padding: const EdgeInsets.all(2),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _LangPillButton(
                label: 'العربية',
                selected: isAr,
                isArabicLabel: true,
                onTap: () => ctrl.setLocale(const Locale('ar')),
              ),
              _LangPillButton(
                label: 'Français',
                selected: !isAr,
                isArabicLabel: false,
                onTap: () => ctrl.setLocale(const Locale('fr')),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LangPillButton extends StatelessWidget {
  const _LangPillButton({
    required this.label,
    required this.selected,
    required this.isArabicLabel,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final bool isArabicLabel;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: selected ? scheme.primary : Colors.transparent,
      borderRadius: BorderRadius.circular(999),
      child: InkWell(
        borderRadius: BorderRadius.circular(999),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
          child: Text(
            label,
            style: TextStyle(
              fontFamily: isArabicLabel ? 'Tajawal' : null,
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              color: selected ? scheme.onPrimary : scheme.onSurfaceVariant,
              height: 1.15,
            ),
          ),
        ),
      ),
    );
  }
}
