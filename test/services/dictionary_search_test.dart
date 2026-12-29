import 'package:flutter_test/flutter_test.dart';
import 'package:tu_dien_nhat/services/common_dictionary_search_index.dart';
import 'package:tu_dien_nhat/services/japanese_search_ranker.dart';

void main() {
  group('JapaneseSearchRanker', () {
    final school = JapaneseSearchRanker.prepare(<String, String>{
      'level': 'N5',
      'type': 'vocab',
      'kanji': '学校',
      'hiragana': 'がっこう',
      'romaji': '',
      'meaning': 'trường học',
      'example': '',
    });

    test('matches long vowels in Hepburn spellings', () {
      for (final query in <String>['gakkou', 'gakkō']) {
        expect(JapaneseSearchRanker.score(school, query), greaterThan(0));
      }
    });

    test('matches hiragana, katakana and kanji', () {
      for (final query in <String>['がっこう', 'ガッコウ', '学校']) {
        expect(JapaneseSearchRanker.score(school, query), greaterThan(0));
      }
    });

    test('matches Vietnamese meaning with and without accents', () {
      expect(JapaneseSearchRanker.score(school, 'trường học'), greaterThan(0));
      expect(JapaneseSearchRanker.score(school, 'truong hoc'), greaterThan(0));
    });

    test('ranks direct Hepburn above Kunrei variant', () {
      final shinkansen = JapaneseSearchRanker.prepare(<String, String>{
        'level': 'N2',
        'type': 'vocab',
        'kanji': '新幹線',
        'hiragana': 'しんかんせん',
        'romaji': '',
        'meaning': 'tàu cao tốc',
        'example': '',
      });
      final direct = JapaneseSearchRanker.score(shinkansen, 'shinkansen');
      final variant = JapaneseSearchRanker.score(shinkansen, 'sinkansen');
      expect(direct, greaterThan(variant));
      expect(variant, greaterThan(0));
    });

    test('kanaToRomaji repeats the preceding vowel for ー', () {
      expect(JapaneseSearchRanker.kanaToRomaji('スーパー'), 'supa');
      expect(JapaneseSearchRanker.kanaToRomaji('コーヒー'), 'kohi');
    });
  });

  group('CommonDictionarySearchIndex', () {
    late CommonDictionarySearchIndex index;

    setUp(() async {
      index = await CommonDictionarySearchIndex.build(<Map<String, String>>[
        <String, String>{
          'level': 'Phổ thông',
          'type': 'vocab',
          'kanji': '学校',
          'hiragana': '',
          'meaning': 'Trường học, nơi học tập',
          'example': '',
        },
        <String, String>{
          'level': 'Phổ thông',
          'type': 'vocab',
          'kanji': '新幹線',
          'hiragana': '',
          'meaning': 'tàu cao tốc',
          'example': '',
        },
      ]);
    });

    test('searches exact and contained Japanese headwords', () {
      expect(index.search('学校').first['kanji'], '学校');
      expect(index.search('学').first['kanji'], '学校');
      expect(index.search('幹線').first['kanji'], '新幹線');
    });

    test('searches Vietnamese tokens with and without accents', () {
      expect(index.search('trường học').first['kanji'], '学校');
      expect(index.search('truong hoc').first['kanji'], '学校');
    });

    test('normalizes katakana and full-width Latin headwords', () {
      expect(
        CommonDictionarySearchIndex.normalizeHeadword('ガッコウ'),
        CommonDictionarySearchIndex.normalizeHeadword('がっこう'),
      );
      expect(
        CommonDictionarySearchIndex.normalizeHeadword('ＣＤプレイヤー'),
        CommonDictionarySearchIndex.normalizeHeadword('CDプレイヤー'),
      );
    });
  });
}
