import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tu_dien_nhat/main.dart';
import 'package:tu_dien_nhat/social/supabase_social_service.dart';

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    await SupabaseSocialService.initialize();
  });

  for (final width in [320.0, 390.0]) {
    testWidgets('app shell fits ${width.toInt()}px phone, all 5 tabs',
        (tester) async {
      tester.view.physicalSize = Size(width, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(const JapaneseDictionaryApp());
      await tester.pump(const Duration(milliseconds: 150));
      expect(find.text('Trang chủ'), findsWidgets);
      expect(find.text('Cuộc sống'), findsWidgets);
      expect(tester.takeException(), isNull);

      // Every bottom tab opens without overflow at phone width.
      for (var i = 1; i < 5; i++) {
        await tester.tap(find.byKey(ValueKey('minami-nav-$i')));
        await tester.pump(const Duration(milliseconds: 300));
        expect(tester.takeException(), isNull,
            reason: 'tab $i overflowed at ${width.toInt()}px');
      }
    });
  }

  test('web shell: splash, lazy heavy scripts, FB use-inside banner', () {
    for (final path in ['web/index.html', 'web/404.html']) {
      final html = File(path).readAsStringSync();
      expect(html, contains('minami-loading'), reason: path);
      expect(html, contains('flutter-first-frame'), reason: path);
      expect(html, contains("import('/minami_game3d.js"), reason: path);
      expect(html, contains('requestIdleCallback'), reason: path);
      expect(html, contains('MINAMI dùng ngay trong Facebook'), reason: path);
      expect(html, contains('viewport-fit=cover'), reason: path);
      // Heavy scripts must not load eagerly in <head> any more.
      expect(html, isNot(contains('<script async src="https://pagead2')),
          reason: path);
      expect(html, isNot(contains('<script type="module" src="minami_game3d')),
          reason: path);
    }
  });
}
