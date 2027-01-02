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

  test('unsupported locales are ignored', () async {
    await MinamiLocaleService.setLocale(const Locale('ko'));

    expect(MinamiLocaleService.locale.value, const Locale('vi'));
    final preferences = await SharedPreferences.getInstance();
    expect(preferences.getString(MinamiLocaleService.preferenceKey), isNull);
  });
}
