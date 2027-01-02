import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tu_dien_nhat/services/minami_locale_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    MinamiLocaleService.locale.value = const Locale('vi');
  });

  test('Vietnamese is the default locale', () {
    expect(MinamiLocaleService.locale.value, const Locale('vi'));
  });

  test('selected Japanese locale is persisted', () async {
    await MinamiLocaleService.setLocale(const Locale('ja'));

    expect(MinamiLocaleService.locale.value, const Locale('ja'));
    final preferences = await SharedPreferences.getInstance();
    expect(
      preferences.getString(MinamiLocaleService.preferenceKey),
      'ja',
    );
  });

  test('Simplified Chinese locale is persisted with region', () async {
    await MinamiLocaleService.setLocale(const Locale('zh', 'CN'));

    expect(MinamiLocaleService.locale.value, const Locale('zh', 'CN'));
    final preferences = await SharedPreferences.getInstance();
    expect(
      preferences.getString(MinamiLocaleService.preferenceKey),
      'zh-CN',
    );
  });

  test('shared-link language tags parse to supported locales', () {
    expect(MinamiLocaleService.localeFromTag('vi'), const Locale('vi'));
    expect(MinamiLocaleService.localeFromTag('ja'), const Locale('ja'));
    expect(MinamiLocaleService.localeFromTag('ja-JP'), const Locale('ja'));
    expect(
      MinamiLocaleService.localeFromTag('zh'),
      const Locale('zh', 'CN'),
    );
    expect(
      MinamiLocaleService.localeFromTag('zh-CN'),
      const Locale('zh', 'CN'),
    );
    expect(MinamiLocaleService.localeFromTag('ko'), isNull);
    expect(MinamiLocaleService.localeFromTag(null), isNull);
    expect(MinamiLocaleService.localeFromTag(''), isNull);
  });

  test('unsupported locales are ignored', () async {
    await MinamiLocaleService.setLocale(const Locale('ko'));

    expect(MinamiLocaleService.locale.value, const Locale('vi'));
    final preferences = await SharedPreferences.getInstance();
    expect(preferences.getString(MinamiLocaleService.preferenceKey), isNull);
  });
}
