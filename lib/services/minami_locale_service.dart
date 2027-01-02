import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// App-wide language preference. Vietnamese remains the safe default.
class MinamiLocaleService {
  MinamiLocaleService._();

  static const preferenceKey = 'minami_ui_locale_v1';
  static const supportedLocales = <Locale>[
    Locale('vi'),
    Locale('ja'),
    Locale('zh', 'CN'),
  ];

  static final ValueNotifier<Locale> locale =
      ValueNotifier<Locale>(const Locale('vi'));
  static bool _loaded = false;

  static Future<void> load() async {
    if (_loaded) return;
    _loaded = true;
    try {
      final preferences = await SharedPreferences.getInstance();
      final saved = preferences.getString(preferenceKey);
      final restored = supportedLocales.where((item) => item.toLanguageTag() == saved);
      if (restored.isNotEmpty) locale.value = restored.first;
    } catch (error) {
      debugPrint('MINAMI locale restore skipped: $error');
    }
  }

  static Future<void> setLocale(Locale next) async {
    final supported = supportedLocales.any((item) =>
        item.languageCode == next.languageCode &&
        (item.countryCode ?? '') == (next.countryCode ?? ''));
    if (!supported) return;
    locale.value = next;
    try {
      final preferences = await SharedPreferences.getInstance();
      await preferences.setString(preferenceKey, next.toLanguageTag());
    } catch (error) {
      debugPrint('MINAMI locale persistence skipped: $error');
    }
  }
}
