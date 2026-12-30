import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tu_dien_nhat/screens/minami_chinese_lessons_screen.dart';
import 'package:tu_dien_nhat/data/minami_chinese_hsk_loader.dart';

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
      expect((record['vocabulary'] as List).length, greaterThanOrEqualTo(4));
      expect((record['examples'] as List).length, greaterThanOrEqualTo(2));
      expect((record['exercises'] as List).length, greaterThanOrEqualTo(5));
    }
  });

  test('HSK 2 asset has twenty authored lessons with complete learning data', () async {
    final records = await MinamiChineseHskLoader.loadLevel(2);
    expect(records, hasLength(20));
    expect(records.map((e) => e['id']).toSet(), hasLength(20));
    for (final record in records) {
      expect(record['script'], 'Hans');
      expect(record['level'], 2);
      expect((record['vocabulary'] as List).length, greaterThanOrEqualTo(6));
      expect((record['examples'] as List).length, greaterThanOrEqualTo(2));
      expect((record['exercises'] as List).length, greaterThanOrEqualTo(5));
      expect(record['grammarNotes'], isNotEmpty);
    }
  });

  test('HSK 3 asset has twenty authored lessons with complete learning data', () async {
    final records = await MinamiChineseHskLoader.loadLevel(3);
    expect(records, hasLength(20));
    expect(records.map((e) => e['id']).toSet(), hasLength(20));
    for (final record in records) {
      expect(record['script'], 'Hans');
      expect(record['level'], 3);
      expect((record['vocabulary'] as List).length, greaterThanOrEqualTo(5));
      expect((record['examples'] as List).length, greaterThanOrEqualTo(2));
      expect((record['exercises'] as List).length, greaterThanOrEqualTo(5));
      expect(record['grammarNotes'], isNotEmpty);
    }
  });

  test('HSK 4 asset has twenty authored lessons with complete learning data', () async {
    final records = await MinamiChineseHskLoader.loadLevel(4);
    expect(records, hasLength(20));
    expect(records.map((e) => e['id']).toSet(), hasLength(20));
    for (final record in records) {
      expect(record['script'], 'Hans');
      expect(record['level'], 4);
      expect((record['vocabulary'] as List).length, greaterThanOrEqualTo(5));
      expect((record['examples'] as List).length, greaterThanOrEqualTo(2));
      expect((record['exercises'] as List).length, greaterThanOrEqualTo(5));
      expect(record['grammarNotes'], isNotEmpty);
    }
  });

  test('HSK 5 asset has twenty authored lessons with complete learning data', () async {
    final records = await MinamiChineseHskLoader.loadLevel(5);
    expect(records, hasLength(20));
    expect(records.map((e) => e['id']).toSet(), hasLength(20));
    for (final record in records) {
      expect(record['script'], 'Hans');
      expect(record['level'], 5);
      expect((record['vocabulary'] as List).length, greaterThanOrEqualTo(5));
      expect((record['examples'] as List).length, greaterThanOrEqualTo(2));
      expect((record['exercises'] as List).length, greaterThanOrEqualTo(5));
      expect(record['grammarNotes'], isNotEmpty);
    }
  });

  test('HSK 6 asset has twenty authored lessons with complete learning data', () async {
    final records = await MinamiChineseHskLoader.loadLevel(6);
    expect(records, hasLength(20));
    expect(records.map((e) => e['id']).toSet(), hasLength(20));
    for (final record in records) {
      expect(record['script'], 'Hans');
      expect(record['level'], 6);
      expect((record['vocabulary'] as List).length, greaterThanOrEqualTo(5));
      expect((record['examples'] as List).length, greaterThanOrEqualTo(2));
      expect((record['exercises'] as List).length, greaterThanOrEqualTo(5));
      expect(record['grammarNotes'], isNotEmpty);
    }
  });

  testWidgets('HSK 2 lessons are visible and open with vocabulary and exercises', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const MaterialApp(home: MinamiChineseLessonsScreen()));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ChoiceChip, 'HSK 2'));
    await tester.pump();
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 100));
    });
    await tester.pumpAndSettle();
    expect(find.text('Bài 1 · Sinh hoạt hằng ngày'), findsOneWidget);
    await tester.tap(find.text('Bài 1 · Sinh hoạt hằng ngày'));
    await tester.pumpAndSettle();
    expect(find.text('TỪ VỰNG'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('MẪU CÂU'), 250);
    await tester.pumpAndSettle();
    expect(find.text('MẪU CÂU'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('LUYỆN TẬP'), 250);
    await tester.pumpAndSettle();
    expect(find.text('LUYỆN TẬP'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ChoiceChip, 'HSK 3'));
    await tester.pump();
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 100));
    });
    await tester.pumpAndSettle();
    expect(find.text('Bài 1 · Chuyển nhà và nơi ở'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.tap(find.widgetWithText(ChoiceChip, 'HSK 4'));
    await tester.pump();
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 100));
    });
    await tester.pumpAndSettle();
    expect(find.text('Bài 1 · Giao tiếp chuyên nghiệp'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.tap(find.widgetWithText(ChoiceChip, 'HSK 5'));
    await tester.pump();
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 100));
    });
    await tester.pumpAndSettle();
    expect(find.text('Bài 1 · Chiến lược và ra quyết định'), findsOneWidget);
    await tester.tap(find.widgetWithText(ChoiceChip, 'HSK 6'));
    await tester.pump();
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 100));
    });
    await tester.pumpAndSettle();
    expect(find.text('Bài 1 · Triết học và tư duy hệ thống'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });


  for (final level in [7, 8, 9]) {
    test('HSK $level advanced band has four MINAMI study groups with 25 words', () async {
      final records = await MinamiChineseHskLoader.loadLevel(level);
      expect(records, hasLength(4));
      expect(records.map((e) => e['id']).toSet(), hasLength(4));
      for (final record in records) {
        expect(record['script'], 'Hans');
        expect(record['level'], level);
        expect((record['vocabulary'] as List), hasLength(25));
        expect((record['grammarNotes'] as List).length, inInclusiveRange(3, 5));
        expect((record['examples'] as List).length, greaterThanOrEqualTo(2));
        expect((record['exercises'] as List).length, greaterThanOrEqualTo(4));
        expect(record['verified'], isFalse);
        expect(record['needs_review'], isTrue);
      }
    });
  }


  test('HSK 7-9 advanced vocabulary and sentence fields are complete and unique', () async {
    final all = <Map<String, dynamic>>[];
    for (final level in [7, 8, 9]) {
      all.addAll(await MinamiChineseHskLoader.loadLevel(level));
    }
    final newLessons = all.where((lesson) =>
      ['zh-hsk7-04', 'zh-hsk8-04', 'zh-hsk9-04'].contains(lesson['id']));
    expect(newLessons, hasLength(3));
    final allWords = <String>[];
    for (final lesson in newLessons) {
      final vocabulary = lesson['vocabulary'] as List;
      expect(vocabulary, hasLength(25));
      for (final item in vocabulary) {
        expect((item['hanzi'] as String).trim(), isNotEmpty);
        expect((item['pinyin'] as String).trim(), isNotEmpty);
        expect((item['meaningVi'] as String).trim(), isNotEmpty);
        allWords.add(item['hanzi'] as String);
      }
      for (final example in lesson['examples'] as List) {
        expect((example['hanzi'] as String).trim(), isNotEmpty);
        expect((example['pinyin'] as String).trim(), isNotEmpty);
        expect((example['meaningVi'] as String).trim(), isNotEmpty);
      }
      for (final exercise in lesson['exercises'] as List) {
        expect((exercise['options'] as List), hasLength(3));
        expect(exercise['answerIndex'], inInclusiveRange(0, 2));
      }
      expect(lesson['verified'], isFalse);
      expect(lesson['needs_review'], isTrue);
    }
    expect(allWords.toSet(), hasLength(75));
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
