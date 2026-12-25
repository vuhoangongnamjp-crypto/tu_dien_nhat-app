import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tu_dien_nhat/screens/minami_chinese_lessons_screen.dart';
import 'package:tu_dien_nhat/data/minami_chinese_hsk_loader.dart';

Future<void> _pumpUntilLevelReady(WidgetTester tester, int level) async {
  final loading = find.text('Đang tải nội dung HSK ' + level.toString() + '…');
  for (var attempt = 0; attempt < 100; attempt++) {
    if (loading.evaluate().isEmpty) return;
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await tester.pump();
  }
  expect(loading, findsNothing,
      reason: 'HSK $level asset loading did not finish within 2 seconds');
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('HSK 1 asset has sixteen authored supplemental lessons', () async {
    final records = await MinamiChineseHskLoader.loadLevel(1);
    expect(records, hasLength(16));
    expect(records.map((e) => e['id']).toSet(), hasLength(16));
    for (final record in records) {
      expect(record['script'], 'Hans');
      expect(record['level'], 1);
      expect(record['grammarNotes'], isNotEmpty);
      expect(record['vocabulary'], isNotEmpty);
      expect(record['examples'], isNotEmpty);
      expect(record['exercises'], isNotEmpty);
    }
  });

  test('HSK 2 has four authored lessons and HSK 3-6 remain empty', () async {
    final hsk2 = await MinamiChineseHskLoader.loadLevel(2);
    expect(hsk2, hasLength(4));
    expect(hsk2.map((e) => e['id']).toList(), [
      'zh-hsk2-01', 'zh-hsk2-02', 'zh-hsk2-03', 'zh-hsk2-04',
    ]);
    for (final lesson in hsk2) {
      expect(lesson['vocabulary'], hasLength(5));
      expect(lesson['examples'], hasLength(2));
      expect(lesson['exercises'], hasLength(3));
    }
    for (var level = 3; level <= 6; level++) {
      expect(await MinamiChineseHskLoader.loadLevel(level), isEmpty);
    }
  });

  testWidgets('empty HSK level cannot mark lessons completed', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const MaterialApp(home: MinamiChineseLessonsScreen()));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ChoiceChip, 'HSK 3'));
    await tester.pump();
    await _pumpUntilLevelReady(tester, 3);
    expect(find.textContaining('Nội dung sẽ được triển khai'), findsOneWidget);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getStringList('minami_chinese_lessons_completed_v1'), isNull);
  });

  test('loader rejects mismatched metadata', () async {
    final bundle = _FakeBundle('{"level":2,"script":"Hans","lessons":[]}');
    await expectLater(
      MinamiChineseHskLoader.loadLevel(1, bundle: bundle),
      throwsFormatException,
    );
  });
}

class _FakeBundle extends CachingAssetBundle {
  _FakeBundle(this.source);
  final String source;
  @override
  Future<ByteData> load(String key) async {
    final bytes = utf8.encode(source);
    return ByteData.sublistView(Uint8List.fromList(bytes));
  }
}
