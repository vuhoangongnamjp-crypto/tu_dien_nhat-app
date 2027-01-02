import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tu_dien_nhat/screens/minami_dictionary_screen.dart';
import 'package:tu_dien_nhat/services/common_japanese_words.dart';
import 'package:tu_dien_nhat/services/japanese_search_ranker.dart';

void main() {
  setUp(MinamiDictionaryScreen.clearCacheForTesting);

  test('common offline set covers daily-life romaji searches', () {
    expect(commonJapaneseWords.length, greaterThanOrEqualTo(150));

    final prepared = mergeCommonJapaneseWords(const [])
        .map(JapaneseSearchRanker.prepare)
        .toList(growable: false);

    expect(JapaneseSearchRanker.rank(prepared, 'gakkou').first['kanji'], '学校');
    expect(
      JapaneseSearchRanker.rank(prepared, 'koohii').first['kanji'],
      'コーヒー',
    );
    expect(JapaneseSearchRanker.rank(prepared, 'byouin').first['kanji'], '病院');
  });

  test('greetings answer instantly offline in every script', () {
    final prepared = mergeCommonJapaneseWords(const [])
        .map(JapaneseSearchRanker.prepare)
        .toList(growable: false);

    for (final query in ['ありがとう', 'アリガトウ', 'arigatou', 'cảm ơn', 'cam on']) {
      final first = JapaneseSearchRanker.rank(prepared, query).first;
      expect(first['kanji'], 'ありがとう', reason: 'query: $query');
      expect(first['meaning'], 'cảm ơn', reason: 'query: $query');
    }
    for (final query in ['学校', 'がっこう', 'ガッコウ', 'gakkou']) {
      expect(
        JapaneseSearchRanker.rank(prepared, query).first['kanji'],
        '学校',
        reason: 'query: $query',
      );
    }
  });

  test('merge preserves exact level|type|kanji|hiragana identity', () {
    const existing = <Map<String, String>>[
      {
        'level': 'N5',
        'type': 'vocab',
        'kanji': '学校',
        'hiragana': 'がっこう',
        'romaji': 'gakkou',
        'meaning': 'trường học (bản hiện có)',
        'example': '',
      },
    ];

    final merged = mergeCommonJapaneseWords(existing);
    final schools = merged.where((entry) => entry['kanji'] == '学校').toList();

    expect(schools, hasLength(1));
    expect(schools.single['meaning'], 'trường học (bản hiện có)');
  });

  testWidgets('gakkou deep link shows 学校 before network data loads', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: MinamiDictionaryScreen(entries: [], initialQuery: 'gakkou'),
      ),
    );
    await tester.pump();

    expect(find.text('学校'), findsOneWidget);
    expect(find.text('がっこう'), findsOneWidget);
    expect(find.text('trường học'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('arigatou deep link shows cảm ơn before network data loads', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: MinamiDictionaryScreen(entries: [], initialQuery: 'ありがとう'),
      ),
    );
    await tester.pump();

    expect(find.text('ありがとう'), findsWidgets);
    expect(find.text('cảm ơn'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
