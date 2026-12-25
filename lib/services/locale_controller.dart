import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Persists and instantaneously switches the application locale between
/// Arabic (`ar`, default RTL) and French (`fr`, LTR) without restarting the app.
class LocaleController extends ChangeNotifier {
  LocaleController({Locale initialLocale = const Locale('ar')})
    : _locale = initialLocale;

  static const String _prefKey = 'annex_app_locale_v1';
  static const List<Locale> supportedLocales = [Locale('ar'), Locale('fr')];

  Locale _locale;

  Locale get locale => _locale;
  bool get isArabic => _locale.languageCode == 'ar';
  bool get isFrench => _locale.languageCode == 'fr';

  /// Loads the persisted language from SharedPreferences, defaulting to Arabic (`ar`).
  Future<void> loadSavedLocale() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getString(_prefKey);
      if (saved == 'fr' || saved == 'ar') {
        final next = Locale(saved!);
        if (next != _locale) {
          _locale = next;
          notifyListeners();
        }
      }
    } catch (_) {
      // Safe fallback to default Arabic in headless/test environments.
    }
  }

  /// Switches the active language immediately and persists it to SharedPreferences.
  Future<void> setLocale(Locale newLocale) async {
    final code = newLocale.languageCode == 'fr' ? 'fr' : 'ar';
    final normalized = Locale(code);
    if (_locale == normalized) return;
    _locale = normalized;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_prefKey, code);
    } catch (_) {
      // Keep in-memory selection even if SharedPreferences is unavailable in tests.
    }
  }
}

/// Inherited notifier providing instant access to `LocaleController` on every screen
/// (including pushed routes such as the continuous camera scanner).
class LocaleScope extends InheritedNotifier<LocaleController> {
  const LocaleScope({
    super.key,
    required LocaleController controller,
    required super.child,
  }) : super(notifier: controller);

  static LocaleController? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<LocaleScope>()?.notifier;

  static LocaleController of(BuildContext context) {
    final ctrl = maybeOf(context);
    assert(ctrl != null, 'No LocaleScope found in widget tree.');
    return ctrl!;
  }
}
