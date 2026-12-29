import 'package:flutter_test/flutter_test.dart';
import 'package:tu_dien_nhat/services/dictionary_search_index.dart';
import 'package:tu_dien_nhat/services/japanese_search_ranker.dart';

DictionaryEntry entry({
  required String word,
  String reading = '',
  String meaning = '',
  String level = 'Phổ thông',
  String type = 'vocab',
}) {
  final record = <String, String>{
    'level': level,
    'type': type,
    'kanji': word,
    'hiragana': reading,
    'meaning': meaning,
    'example': '',
  };
  return DictionaryEntry.fromRecord(
    record,
    kanaToRomaji: JapaneseSearchRanker.kanaToRomaji,
  );
}

Future<DictionaryIndex> indexOf(List<DictionaryEntry> entries) {
  return DictionaryIndex.buildAsync(
    entries,
    kanaToRomaji: JapaneseSearchRanker.kanaToRomaji,
  );
}

void main() {
  test('CSV parser preserves the first row and quoted multi-line meanings', () async {
    const csv = '〇,"dòng thứ nhất\ndòng thứ hai"\n学校,"trường học"\n';
    final parsed = await parseCommonDictionaryCsvAsync(
      csv,
      kanaToRomaji: JapaneseSearchRanker.kanaToRomaji,
    );
    expect(parsed, hasLength(2));
    expect(parsed.first.word, '〇');
    expect(parsed.first.meaningVi, 'dòng thứ nhất\ndòng thứ hai');
    expect(parsed.last.word, '学校');
    expect(parsed.last.reading, isNull);
    expect(parsed.last.romaji, isNull);
  });

  test('full-width Latin in dictionary words matches ASCII input', () async {
    final cdPlayer = entry(
      word: 'ＣＤプレイヤー',
      meaning: 'máy nghe đĩa CD',
    );
    expect(normalizeDictionarySearch('ＣＤプレイヤー'), 'cdぷれいや');
    final index = await indexOf([cdPlayer]);
    for (final query in ['ＣＤプレイヤー', 'CDプレイヤー']) {
      final results = await index.searchAsync(query, limit: 20);
      expect(results.any((item) => item.entry.id == cdPlayer.id), isTrue,
          reason: 'query=$query');
    }
  });

  test('legacy ID is preserved exactly and does not collapse different readings', () async {
    final first = entry(word: '食べる', reading: 'たべる', meaning: 'ăn');
    final second = entry(word: '食べる', reading: 'たべもの', meaning: 'thức ăn');
    expect(first.id, 'Phổ thông|vocab|食べる|たべる');
    expect(second.id, 'Phổ thông|vocab|食べる|たべもの');
    expect(first.id, isNot(second.id));

    final index = await indexOf([first, second]);
    final results = await index.searchAsync('食べる', limit: 20);
    expect(results.map((item) => item.entry.id).toSet(),
        containsAll([first.id, second.id]));
  });

  test('Japanese word, kana, katakana and long-vowel romaji lookup', () async {
    final school = entry(
      word: '学校',
      reading: 'がっこう',
      meaning: 'trường học',
    );
    final coffee = entry(
      word: 'コーヒー',
      reading: 'コーヒー',
      meaning: 'cà phê',
    );
    final supermarket = entry(
      word: 'スーパー',
      reading: 'スーパー',
      meaning: 'siêu thị',
    );
    final ramen = entry(
      word: 'ラーメン',
      reading: 'ラーメン',
      meaning: 'mì ramen',
    );
    final index = await indexOf([school, coffee, supermarket, ramen]);

    for (final query in ['gakkou', 'gakkō', 'gakkoo', 'がっこう', 'ガッコウ', '学校']) {
      final results = await index.searchAsync(query, limit: 20);
      expect(results.any((item) => item.entry.id == school.id), isTrue,
          reason: 'query=$query');
    }
    for (final query in ['kohi', 'koohii', 'kōhī']) {
      final results = await index.searchAsync(query, limit: 20);
      expect(results.any((item) => item.entry.id == coffee.id), isTrue,
          reason: 'query=$query');
    }
    for (final query in ['supa', 'suupaa']) {
      final results = await index.searchAsync(query, limit: 20);
      expect(results.any((item) => item.entry.id == supermarket.id), isTrue,
          reason: 'query=$query');
    }
    for (final query in ['ramen', 'raamen']) {
      final results = await index.searchAsync(query, limit: 20);
      expect(results.any((item) => item.entry.id == ramen.id), isTrue,
          reason: 'query=$query');
    }
  });

  test('kana converter preserves prolonged vowels before search normalization', () {
    expect(JapaneseSearchRanker.kanaToRomaji('コーヒー'), 'koohii');
    expect(JapaneseSearchRanker.kanaToRomaji('スーパー'), 'suupaa');
    expect(JapaneseSearchRanker.kanaToRomaji('ラーメン'), 'raamen');
    expect(JapaneseSearchRanker.normalizeRomaji('gakkou'), 'gakko');
    expect(JapaneseSearchRanker.normalizeRomaji('gakkō'), 'gakko');
    expect(JapaneseSearchRanker.normalizeRomaji('gakkoo'), 'gakko');
  });

  test('multiword Vietnamese meanings match by tokens with or without accents', () async {
    final school = entry(
      word: '学校',
      reading: 'がっこう',
      meaning: 'trường học',
    );
    final index = await indexOf([school]);

    for (final query in ['truong hoc', 'trường học']) {
      final results = await index.searchAsync(query, limit: 20);
      expect(results.any((item) => item.entry.id == school.id), isTrue,
          reason: 'query=$query');
    }
  });

  test('Hepburn and Kunrei romaji variants are lower priority than primary', () async {
    final shinkansen = entry(
      word: '新幹線',
      reading: 'しんかんせん',
      meaning: 'tàu cao tốc',
    );
    final index = await indexOf([shinkansen]);
    final primary = await index.searchAsync('shinkansen', limit: 20);
    final variant = await index.searchAsync('sinkansen', limit: 20);
    expect(primary.single.score, lessThan(variant.single.score));
  });

  test('CSV-style records without kana never gain inferred romaji', () async {
    final noReading = entry(
      word: '学校',
      meaning: 'trường học',
    );
    expect(noReading.reading, isNull);
    expect(noReading.romaji, isNull);

    final index = await indexOf([noReading]);
    final results = await index.searchAsync('gakkou', limit: 20);
    expect(results, isEmpty);
  });

  test('a superseded query can cancel contains fallback work', () async {
    final item = entry(
      word: '新幹線',
      reading: 'しんかんせん',
      meaning: 'tàu cao tốc',
    );
    final index = await indexOf([item]);
    final results = await index.searchAsync(
      'not-a-match',
      limit: 20,
      isCancelled: () => true,
    );
    expect(results, isEmpty);
  });

  test('Vietnamese meaning tokens are searchable but not contains-indexed', () async {
    final school = entry(
      word: '学校',
      meaning: 'trường học',
    );
    final index = await indexOf([school]);
    final tokenMatch = await index.searchAsync('truong', limit: 20);
    expect(tokenMatch.any((item) => item.entry.id == school.id), isTrue);

    // Meaning text is token-indexed, not searched by arbitrary substring.
    final substringOnly = await index.searchAsync('uongh', limit: 20);
    expect(substringOnly, isEmpty);
  });
}
