/// Ranking helpers shared by Japanese dictionary search surfaces.
class JapaneseSearchRanker {
  JapaneseSearchRanker._();

  static const Map<String, String> _viReplacements = <String, String>{
    'á':'a','à':'a','ả':'a','ã':'a','ạ':'a','ă':'a','ắ':'a','ằ':'a','ẳ':'a','ẵ':'a','ặ':'a','â':'a','ấ':'a','ầ':'a','ẩ':'a','ẫ':'a','ậ':'a',
    'é':'e','è':'e','ẻ':'e','ẽ':'e','ẹ':'e','ê':'e','ế':'e','ề':'e','ể':'e','ễ':'e','ệ':'e',
    'í':'i','ì':'i','ỉ':'i','ĩ':'i','ị':'i',
    'ó':'o','ò':'o','ỏ':'o','õ':'o','ọ':'o','ô':'o','ố':'o','ồ':'o','ổ':'o','ỗ':'o','ộ':'o','ơ':'o','ớ':'o','ờ':'o','ở':'o','ỡ':'o','ợ':'o',
    'ú':'u','ù':'u','ủ':'u','ũ':'u','ụ':'u','ư':'u','ứ':'u','ừ':'u','ử':'u','ữ':'u','ự':'u',
    'ý':'y','ỳ':'y','ỷ':'y','ỹ':'y','ỵ':'y','đ':'d',
  };

  static const Map<String, String> _macrons = <String, String>{
    'ā':'a','ī':'i','ū':'u','ē':'e','ō':'o','â':'a','î':'i','û':'u','ê':'e','ô':'o',
  };

  static final RegExp _nonAlnumSpace = RegExp(r'[^a-z0-9]+');
  static final RegExp _multiSpace = RegExp(r'\s+');
  static final RegExp _romajiNonAlnum = RegExp(r'[^a-z0-9]');

  static String normalizeVietnamese(String input) {
    final lower = input.toLowerCase();
    final out = StringBuffer();
    for (final rune in lower.runes) {
      final char = String.fromCharCode(rune);
      out.write(_viReplacements[char] ?? char);
    }
    return out
        .toString()
        .replaceAll(_nonAlnumSpace, ' ')
        .trim()
        .replaceAll(_multiSpace, ' ');
  }

  static String _normalizeKana(String input) {
    return String.fromCharCodes(input.toLowerCase().runes.map((r) =>
        r >= 0x30A1 && r <= 0x30F6 ? r - 0x60 : r));
  }

  static Set<String> _romajiVariants(String value) {
    if (value.isEmpty) return const <String>{};
    final kunrei = value
        .replaceAll('shi', 'si')
        .replaceAll('chi', 'ti')
        .replaceAll('tsu', 'tu')
        .replaceAll('fu', 'hu')
        .replaceAll('ji', 'zi')
        .replaceAll('mb', 'nb')
        .replaceAll('mp', 'np');
    final hepburn = value
        .replaceAll('si', 'shi')
        .replaceAll('ti', 'chi')
        .replaceAll('tu', 'tsu')
        .replaceAll('hu', 'fu')
        .replaceAll('zi', 'ji')
        .replaceAll('nb', 'mb')
        .replaceAll('np', 'mp');
    return <String>{kunrei, hepburn}..remove(value);
  }

  static String normalizeRomaji(String input) {
    var value = input.toLowerCase().trim();
    _macrons.forEach((k, v) => value = value.replaceAll(k, v));
    value = value
        .replaceAll('ou', 'o')
        .replaceAll('oo', 'o')
        .replaceAll('uu', 'u')
        .replaceAll('aa', 'a')
        .replaceAll('ee', 'e')
        .replaceAll('ii', 'i');
    return value.replaceAll(_romajiNonAlnum, '');
  }

  static String kanaToRomaji(String input) {
    var kana = input;
    const pairs = <String, String>{
      'きゃ':'kya','きゅ':'kyu','きょ':'kyo','しゃ':'sha','しゅ':'shu','しょ':'sho',
      'ちゃ':'cha','ちゅ':'chu','ちょ':'cho','にゃ':'nya','にゅ':'nyu','にょ':'nyo',
      'ひゃ':'hya','ひゅ':'hyu','ひょ':'hyo','みゃ':'mya','みゅ':'myu','みょ':'myo',
      'りゃ':'rya','りゅ':'ryu','りょ':'ryo','ぎゃ':'gya','ぎゅ':'gyu','ぎょ':'gyo',
      'じゃ':'ja','じゅ':'ju','じょ':'jo','びゃ':'bya','びゅ':'byu','びょ':'byo',
      'ぴゃ':'pya','ぴゅ':'pyu','ぴょ':'pyo',
      'あ':'a','い':'i','う':'u','え':'e','お':'o','か':'ka','き':'ki','く':'ku','け':'ke','こ':'ko',
      'さ':'sa','し':'shi','す':'su','せ':'se','そ':'so','た':'ta','ち':'chi','つ':'tsu','て':'te','と':'to',
      'な':'na','に':'ni','ぬ':'nu','ね':'ne','の':'no','は':'ha','ひ':'hi','ふ':'fu','へ':'he','ほ':'ho',
      'ま':'ma','み':'mi','む':'mu','め':'me','も':'mo','や':'ya','ゆ':'yu','よ':'yo',
      'ら':'ra','り':'ri','る':'ru','れ':'re','ろ':'ro','わ':'wa','を':'o','ん':'n',
      'が':'ga','ぎ':'gi','ぐ':'gu','げ':'ge','ご':'go','ざ':'za','じ':'ji','ず':'zu','ぜ':'ze','ぞ':'zo',
      'だ':'da','ぢ':'ji','づ':'zu','で':'de','ど':'do','ば':'ba','び':'bi','ぶ':'bu','べ':'be','ぼ':'bo',
      'ぱ':'pa','ぴ':'pi','ぷ':'pu','ぺ':'pe','ぽ':'po','ゔ':'vu',
    };
    // Convert katakana to hiragana while preserving prolonged-sound marks.
    kana = String.fromCharCodes(kana.runes.map((r) =>
        r >= 0x30A1 && r <= 0x30F6 ? r - 0x60 : r));
    final out = StringBuffer();
    var lastVowel = '';
    void writeSyllable(String syllable) {
      out.write(syllable);
      for (var j = syllable.length - 1; j >= 0; j--) {
        if ('aeiou'.contains(syllable[j])) {
          lastVowel = syllable[j];
          break;
        }
      }
    }
    for (var i = 0; i < kana.length;) {
      if (i + 1 < kana.length && pairs.containsKey(kana.substring(i, i + 2))) {
        writeSyllable(pairs[kana.substring(i, i + 2)]!);
        i += 2;
      } else {
        final char = kana.substring(i, i + 1);
        if (char == 'ー') {
          if (lastVowel.isNotEmpty) out.write(lastVowel);
        } else if (char == 'っ') {
          if (i + 1 < kana.length) {
            final next = kana.substring(i + 1, i + 2);
            final syllable = pairs[next] ?? '';
            if (syllable.isNotEmpty) out.write(syllable[0]);
          }
        } else {
          writeSyllable(pairs[char] ?? char);
        }
        i++;
      }
    }
    return normalizeRomaji(out.toString());
  }

  /// Build reusable normalized fields once when dictionary assets are loaded.
  static Map<String, String> prepare(Map<String, String> entry) {
    final copy = Map<String, String>.from(entry);
    final kana = (entry['hiragana'] ?? '').trim();
    final romaji = kanaToRomaji(kana);
    final meaning = (entry['meaningVi'] ?? entry['meaning'] ?? '').trim();
    final example = (entry['example'] ?? '').trim();
    copy['kanjiNorm'] = (entry['kanji'] ?? '').trim().toLowerCase();
    copy['kanaNorm'] = _normalizeKana(kana);
    copy['romajiNorm'] = romaji;
    copy['moraCount'] = kana.runes.length.toString();
    copy['tokenLen'] = romaji.length.toString();
    copy['meaningVi'] = meaning;
    copy['meaningViPlain'] = normalizeVietnamese(meaning);
    copy['examplePlain'] = example.isEmpty ? '' : normalizeVietnamese(example);
    return copy;
  }

  /// Exact headword/readings outrank romaji, then prefix, then contains.
  /// Vietnamese primary meanings outrank examples; accent-sensitive matches
  /// receive a bonus over accent-insensitive fallback matches.
  static int score(Map<String, String> entry, String rawQuery) {
    final query = rawQuery.trim().toLowerCase();
    if (query.isEmpty) return 0;
    final kanji = entry['kanjiNorm'] ?? (entry['kanji'] ?? '').trim().toLowerCase();
    final kana = entry['kanaNorm'] ?? (entry['hiragana'] ?? '').trim().toLowerCase();
    final kanaPlain = _normalizeKana(kana).replaceAll(' ', '');
    final qKana = _normalizeKana(query).replaceAll(' ', '');
    final romaji = entry['romajiNorm'] ?? kanaToRomaji(kana);
    final qRomaji = normalizeRomaji(query);
    final meaning = (entry['meaningVi'] ?? entry['meaning'] ?? '').toLowerCase();
    final meaningPlain = entry['meaningViPlain'] ?? normalizeVietnamese(meaning);
    final qPlain = normalizeVietnamese(query);
    final example = (entry['example'] ?? '').toLowerCase();
    final examplePlain = entry['examplePlain'] ??
        (example.isEmpty ? '' : normalizeVietnamese(example));

    if (query == kanji || query == kana || qKana == kanaPlain) return 1000;
    if (qRomaji.isNotEmpty && qRomaji == romaji) return 900;
    final romajiVariants = _romajiVariants(qRomaji);
    if (romajiVariants.contains(romaji)) return 850;
    if (kanji.startsWith(query) || (qKana.isNotEmpty && kanaPlain.startsWith(qKana))) return 700;
    if (qRomaji.length >= 2 && romaji.startsWith(qRomaji)) return 650;
    if (romajiVariants.any((variant) => variant.length >= 2 && romaji.startsWith(variant))) return 620;
    if (meaning.contains(query)) return 520;
    if (meaningPlain.contains(qPlain) && qPlain.isNotEmpty) {
      return meaning.contains(query) ? 520 : 460;
    }
    if (kanji.contains(query) || kana.contains(query)) return 400;
    if (qRomaji.length >= 2 && romaji.contains(qRomaji)) return 350;
    if (romajiVariants.any((variant) => variant.length >= 2 && romaji.contains(variant))) return 320;
    if (example.contains(query)) return 180;
    if (qPlain.isNotEmpty && examplePlain.contains(qPlain)) return 120;
    return 0;
  }

  static int jlptTieBreak(Map<String, String> entry) {
    const levels = {'N5': 5, 'N4': 4, 'N3': 3, 'N2': 2, 'N1': 1};
    final level = levels[(entry['level'] ?? '').toUpperCase()] ?? 0;
    return level;
  }

  static List<Map<String, String>> rank(
    Iterable<Map<String, String>> entries,
    String query,
  ) {
    final ranked = entries
        .map((entry) => (entry: entry, score: score(entry, query)))
        .where((item) => item.score > 0)
        .toList();
    ranked.sort((a, b) {
      final byScore = b.score.compareTo(a.score);
      if (byScore != 0) return byScore;
      return jlptTieBreak(b.entry).compareTo(jlptTieBreak(a.entry));
    });
    return ranked.map((item) => item.entry).toList();
  }
}
