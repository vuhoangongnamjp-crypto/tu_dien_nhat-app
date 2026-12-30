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
    test('HSK $level has twenty internal advanced-stage lessons', () async {
      final records = await MinamiChineseHskLoader.loadLevel(level);
      expect(records, hasLength(20));
      expect(records.map((e) => e['id']).toSet(), hasLength(20));
      for (var i = 0; i < records.length; i++) {
        final record = records[i];
        expect(record['script'], 'Hans');
        expect(record['level'], level);
        expect((record['vocabulary'] as List), hasLength(25));
        expect((record['grammarNotes'] as List).length, inInclusiveRange(3, 5));
        expect((record['examples'] as List).length, greaterThanOrEqualTo(2));
        expect(record['verified'], isFalse);
        expect(record['needs_review'], isTrue);
        final lessonNumber = i + 1;
        if (lessonNumber >= 5) {
          expect((record['exercises'] as List).length,
              lessonNumber % 5 == 0 ? 15 : 5);
          expect((record['listeningText'] as String).trim(), isNotEmpty);
          expect((record['readingText'] as String).trim(), isNotEmpty);
        } else {
          expect((record['exercises'] as List).length, greaterThanOrEqualTo(4));
        }
        if (lessonNumber % 5 == 0) {
          expect(record['checkpointStartIndex'], 5);
          expect((record['checkpointTitle'] as String).trim(), isNotEmpty);
        } else {
          expect(record['checkpointStartIndex'], isNull);
        }
      }
    });
  }

  test('HSK 7–9 has 1,500 unique source-linked vocabulary entries', () async {
    final allLessons = <Map<String, dynamic>>[];
    for (final level in [7, 8, 9]) {
      allLessons.addAll(await MinamiChineseHskLoader.loadLevel(level));
    }
    expect(allLessons, hasLength(60));
    final provenance = jsonDecode(
      await rootBundle.loadString('assets/chinese_hsk/hsk7_9_provenance.json'),
    ) as Map<String, dynamic>;
    final provenanceLessons = (provenance['lessons'] as List)
        .cast<Map<String, dynamic>>();
    expect(provenanceLessons, hasLength(60));
    final provenanceById = {
      for (final lesson in provenanceLessons) lesson['id'] as String: lesson,
    };
    final sourceIds = <int>[];
    final wordPairs = <String>[];
    var checkpointCount = 0;
    for (final lesson in allLessons) {
      final source = provenanceById[lesson['id']]!;
      final vocabulary = (lesson['vocabulary'] as List).cast<Map>();
      final sourceVocabulary = (source['vocabulary'] as List).cast<Map>();
      expect(vocabulary, hasLength(25));
      expect(sourceVocabulary, hasLength(25));
      final sourceByPair = {
        for (final item in sourceVocabulary)
          '${item['hanzi']}|${item['pinyin']}': item,
      };
      for (final word in vocabulary) {
        final pair = '${word['hanzi']}|${word['pinyin']}';
        final sourceWord = sourceByPair[pair]!;
        expect((word['meaningVi'] as String).trim(), isNotEmpty);
        expect(sourceWord['meaningVi'], word['meaningVi']);
        expect((sourceWord['dictionary_glosses'] as List), isNotEmpty);
        expect(sourceWord['dictionary_pinyin'], isNotEmpty);
        expect(sourceWord['source_pdf_page'], isNotNull);
        sourceIds.add(sourceWord['source_id'] as int);
        wordPairs.add(pair);
      }
      expect((source['grammar'] as List), hasLength(3));
      expect((lesson['grammarNotes'] as List), hasLength(3));
      final lessonNumber = int.parse((lesson['id'] as String).split('-').last);
      if (lessonNumber >= 5) {
        final examples = (lesson['examples'] as List).cast<Map>();
        final sourceExamples = (source['examples'] as List).cast<Map>();
        expect(examples.length, greaterThanOrEqualTo(2));
        expect(examples.map((e) => e['hanzi']).toList(),
            sourceExamples.map((e) => e['hanzi']).toList());
        expect(examples.every((e) => (e['pinyin'] as String).isEmpty), isTrue);
        expect(examples.every((e) => (e['meaningVi'] as String).isEmpty), isTrue);
        expect(lesson['readingText'], sourceExamples.map((e) => e['hanzi']).join('\n'));
        expect(lesson['listeningText'], sourceExamples.first['hanzi']);
      }
      if (lesson['checkpointStartIndex'] != null) {
        checkpointCount++;
        expect(lesson['checkpointStartIndex'], 5);
        expect((lesson['exercises'] as List), hasLength(15));
        expect((source['checkpoint']['source_lesson_ids'] as List), hasLength(5));
      }
      expect(lesson['verified'], isFalse);
      expect(lesson['needs_review'], isTrue);
    }
    expect(sourceIds.toSet(), hasLength(1500));
    expect(wordPairs.toSet(), hasLength(1500));
    expect(checkpointCount, 12);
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
