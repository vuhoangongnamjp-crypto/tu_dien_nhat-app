import 'package:flutter_test/flutter_test.dart';
import 'package:tu_dien_nhat/services/japanese_search_ranker.dart';

void main() {
  const taberu = <String, String>{
    'level': 'N5',
    'kanji': '食べる',
    'hiragana': 'たべる',
    'meaning': 'ăn',
    'example': '毎日ご飯を食べる。',
  };
  const taberuLong = <String, String>{
    'level': 'N3',
    'kanji': '食べ物',
    'hiragana': 'たべもの',
    'meaning': 'thức ăn',
    'example': '',
  };

  test('exact kanji and kana outrank prefixes and longer compounds', () {
    expect(JapaneseSearchRanker.score(taberu, '食べる'), 1000);
    expect(JapaneseSearchRanker.score(taberu, 'たべる'), 1000);
    final ranked = JapaneseSearchRanker.rank([taberuLong, taberu], 'たべる');
    expect(ranked.first['kanji'], '食べる');
  });

  test('romaji derived from kana matches taberu and katakana', () {
    expect(JapaneseSearchRanker.kanaToRomaji('たべる'), 'taberu');
    expect(JapaneseSearchRanker.kanaToRomaji('タベル'), 'taberu');
    expect(JapaneseSearchRanker.score(taberu, 'taberu'), 900);
  });

  test('short romaji ni prefers exact reading over longer prefix', () {
    const exact = <String, String>{
      'level': 'N5', 'kanji': '二', 'hiragana': 'に', 'meaning': 'hai',
    };
    const compound = <String, String>{
      'level': 'N2', 'kanji': '日本語', 'hiragana': 'にほんご', 'meaning': 'tiếng Nhật',
    };
    final ranked = JapaneseSearchRanker.rank([compound, exact], 'ni');
    expect(ranked.first['kanji'], '二');
  });

  test('Vietnamese unaccented search matches primary meaning, not long examples', () {
    const primary = <String, String>{
      'level': 'N5', 'kanji': '食べる', 'hiragana': 'たべる',
      'meaning': 'ăn', 'example': 'Một đoạn ví dụ dài nói về học tập và sinh hoạt.',
    };
    const exampleOnly = <String, String>{
      'level': 'N5', 'kanji': '勉強', 'hiragana': 'べんきょう',
      'meaning': 'học tập', 'example': 'Tôi thích ăn uống và học tập mỗi ngày.',
    };
    expect(JapaneseSearchRanker.score(primary, 'ăn'), greaterThan(
      JapaneseSearchRanker.score(exampleOnly, 'an')));
    expect(JapaneseSearchRanker.score(primary, 'an'), greaterThan(0));
    expect(JapaneseSearchRanker.normalizeVietnamese('Ăn uống'), 'an uong');
  });

  test('accented Vietnamese match scores higher than accent-free fallback', () {
    const entry = <String, String>{
      'level': 'N5', 'kanji': '食べる', 'hiragana': 'たべる',
      'meaning': 'ăn uống', 'example': '',
    };
    expect(JapaneseSearchRanker.score(entry, 'ăn'), greaterThan(
      JapaneseSearchRanker.score(entry, 'an')));
  });

  test('long vowel mark extends the previous romaji vowel', () {
    expect(JapaneseSearchRanker.kanaToRomaji('コーヒー'), 'koohii');
    expect(JapaneseSearchRanker.kanaToRomaji('ラーメン'), 'raamen');
    expect(JapaneseSearchRanker.kanaToRomaji('スーパー'), 'suupaa');
  });

  test('prepared query can be reused for scoring', () {
    final prepared = JapaneseSearchRanker.prepareQuery('taberu');
    expect(JapaneseSearchRanker.scorePrepared(taberu, prepared), 900);
    expect(JapaneseSearchRanker.scorePrepared(taberuLong, prepared), 0);
  });

  test('JLPT common level is only a tie-breaker after relevance', () {
    const n5 = <String, String>{
      'level': 'N5', 'kanji': '食べる', 'hiragana': 'たべる', 'meaning': 'ăn',
    };
    const n2 = <String, String>{
      'level': 'N2', 'kanji': '食物', 'hiragana': 'しょくもつ', 'meaning': 'đồ ăn',
    };
    final ranked = JapaneseSearchRanker.rank([n2, n5], 'an');
    expect(ranked.first['kanji'], '食べる');
  });

  test('katakana query matches hiragana reading exactly', () {
    const arigatou = <String, String>{
      'level': 'N5', 'type': 'vocab', 'kanji': 'ありがとう',
      'hiragana': 'ありがとう', 'meaning': 'cảm ơn',
    };
    expect(JapaneseSearchRanker.katakanaToHiragana('アリガトウ'), 'ありがとう');
    expect(JapaneseSearchRanker.score(arigatou, 'アリガトウ'), 1000);
    expect(JapaneseSearchRanker.score(arigatou, 'ありがとう'), 1000);
    expect(JapaneseSearchRanker.score(arigatou, 'arigatou'), 900);
  });

  test('exact Vietnamese meaning outranks longer containing meaning', () {
    const exact = <String, String>{
      'level': 'N5', 'type': 'vocab', 'kanji': 'ありがとう',
      'hiragana': 'ありがとう', 'meaning': 'cảm ơn',
    };
    const polite = <String, String>{
      'level': 'N5', 'type': 'vocab', 'kanji': 'ありがとうございます',
      'hiragana': 'ありがとうございます', 'meaning': 'cảm ơn (lịch sự)',
    };
    expect(JapaneseSearchRanker.rank([polite, exact], 'cảm ơn').first['kanji'],
        'ありがとう');
    expect(JapaneseSearchRanker.rank([polite, exact], 'cam on').first['kanji'],
        'ありがとう');
  });

  test('vocab card outranks reading passage at equal relevance', () {
    const reading = <String, String>{
      'level': 'N2', 'type': 'reading', 'kanji': '読解',
      'hiragana': 'どっかい', 'meaning': 'bài đọc',
      'example': 'ありがとうございます。',
    };
    const vocab = <String, String>{
      'level': 'N5', 'type': 'vocab', 'kanji': 'ありがたい',
      'hiragana': 'ありがたい', 'meaning': 'đáng quý',
      'example': 'ありがとうございます。',
    };
    final ranked = JapaneseSearchRanker.rank([reading, vocab], 'ありがとう');
    expect(ranked.first['type'], 'vocab');
    // Nothing is removed: the reading result is still present.
    expect(ranked, hasLength(2));
  });
}
