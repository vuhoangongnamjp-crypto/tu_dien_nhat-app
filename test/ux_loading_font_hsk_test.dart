import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tu_dien_nhat/data/minami_chinese_hsk_loader.dart';
import 'package:tu_dien_nhat/screens/minami_chinese_lessons_screen.dart';
import 'package:tu_dien_nhat/screens/minami_dictionary_screen.dart';
import 'package:tu_dien_nhat/widgets/minami_logo_mark.dart';
import 'package:tu_dien_nhat/services/minami_cjk_font.dart';
import 'dart:convert';
import 'package:flutter/services.dart' show rootBundle;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('dictionarySearchButtonLoading', () {
    test('not loading when general dictionary is idle', () {
      expect(
        dictionarySearchButtonLoading(
          generalBusy: false,
          generalLevelSelected: false,
          hasVisibleResults: false,
          hasQuery: true,
        ),
        isFalse,
      );
    });

    test('local results shown: background CSV load is not main loading', () {
      expect(
        dictionarySearchButtonLoading(
          generalBusy: true,
          generalLevelSelected: false,
          hasVisibleResults: true,
          hasQuery: true,
        ),
        isFalse,
      );
    });

    test('no local result yet for a query: main loading stays', () {
      expect(
        dictionarySearchButtonLoading(
          generalBusy: true,
          generalLevelSelected: false,
          hasVisibleResults: false,
          hasQuery: true,
        ),
        isTrue,
      );
    });

    test('browsing without a query never looks stuck loading', () {
      expect(
        dictionarySearchButtonLoading(
          generalBusy: true,
          generalLevelSelected: false,
          hasVisibleResults: true,
          hasQuery: false,
        ),
        isFalse,
      );
    });

    test('general dictionary tab keeps its loading state', () {
      expect(
        dictionarySearchButtonLoading(
          generalBusy: true,
          generalLevelSelected: true,
          hasVisibleResults: true,
          hasQuery: true,
        ),
        isTrue,
      );
    });
  });

  test('HSK 7-9 introductions have no stray ".0." fragment', () async {
    for (final level in [7, 8, 9]) {
      final records = await MinamiChineseHskLoader.loadLevel(level);
      for (final record in records) {
        final intro = (record['introduction'] ?? '') as String;
        expect(intro, isNot(contains('xác minh.0')), reason: '${record['id']}');
        expect(intro, isNot(contains('riêng.0')), reason: '${record['id']}');
      }
    }
  });

  testWidgets('HSK 7 lesson without examples hides the MẪU CÂU heading',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const MaterialApp(
      home: MinamiChineseLessonsScreen(initialLevel: 7),
    ));
    await tester.pump();
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.textContaining('Bài 20'),
      300,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Bài 20').first);
    await tester.pumpAndSettle();
    expect(find.text('TỪ VỰNG'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('LUYỆN TẬP'), 300);
    await tester.pumpAndSettle();
    expect(find.text('LUYỆN TẬP'), findsOneWidget);
    expect(find.text('MẪU CÂU'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('MinamiAppBarTitle shows logo mark next to section title',
      (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(appBar: null, body: MinamiAppBarTitle('Học tiếng Trung')),
    ));
    await tester.pump();
    expect(find.byType(MinamiLogoMark), findsOneWidget);
    expect(find.text('Học tiếng Trung'), findsOneWidget);
    expect(find.bySemanticsLabel('Logo Nhật Ngữ MINAMI'), findsOneWidget);
  });

  testWidgets('mobile 390px: dictionary deep link, logo, no overflow',
      (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const MaterialApp(
      home: MinamiDictionaryScreen(entries: [], initialQuery: 'gakkou'),
    ));
    await tester.pump();
    expect(find.byType(MinamiLogoMark), findsOneWidget);
    expect(find.text('学校'), findsOneWidget);
    expect(find.text('Tra từ điển'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('mobile 390px: Chinese lessons header with logo, no overflow',
      (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const MaterialApp(
      home: MinamiChineseLessonsScreen(initialLevel: 7),
    ));
    await tester.pump();
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await tester.pumpAndSettle();
    expect(find.byType(MinamiLogoMark), findsOneWidget);
    expect(find.text('Học tiếng Trung'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test('bundled CJK subset font asset decodes to a TTF', () async {
    final encoded = await rootBundle.loadString(minamiCjkFontAsset);
    final bytes = base64Decode(encoded.replaceAll(RegExp(r'\s'), ''));
    expect(bytes.length, greaterThan(100000));
    // OpenType/CFF magic number "OTTO".
    expect(String.fromCharCodes(bytes.sublist(0, 4)), 'OTTO');
  });
}
