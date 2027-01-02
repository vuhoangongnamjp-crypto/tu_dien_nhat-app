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

  /// Parse a language tag from a shared link (`?lang=ja`, `?lang=zh-CN`)
  /// or from saved preferences. Returns null for anything unsupported.
  static Locale? localeFromTag(String? tag) {
    if (tag == null) return null;
    final normalized = tag.trim().toLowerCase().replaceAll('_', '-');
    return switch (normalized) {
      'vi' || 'vi-vn' => const Locale('vi'),
      'ja' || 'ja-jp' => const Locale('ja'),
      'zh' || 'zh-cn' || 'zh-hans' => const Locale('zh', 'CN'),
      _ => null,
    };
  }

  static Future<void> load() async {
    if (_loaded) return;
    _loaded = true;
    // A shared Facebook/SNS link may carry ?lang=ja|zh|vi: open in that
    // language (route and ?q= are untouched) and remember the choice.
    final fromLink = localeFromTag(Uri.base.queryParameters['lang']);
    if (fromLink != null) {
      locale.value = fromLink;
      try {
        final preferences = await SharedPreferences.getInstance();
        await preferences.setString(
            preferenceKey, fromLink.toLanguageTag());
      } catch (error) {
        debugPrint('MINAMI locale persistence skipped: $error');
      }
      return;
    }
    try {
      final preferences = await SharedPreferences.getInstance();
      final restored = localeFromTag(preferences.getString(preferenceKey));
      if (restored != null) locale.value = restored;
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
