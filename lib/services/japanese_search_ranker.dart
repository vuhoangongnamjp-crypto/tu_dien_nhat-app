/// Query fields normalized once and reused for every dictionary record.
class PreparedJapaneseQuery {
  const PreparedJapaneseQuery({
    required this.raw,
    required this.query,
    required this.kana,
    required this.romaji,
    required this.plain,
  });

  final String raw;
  final String query;
  final String kana;
  final String romaji;
  final String plain;
}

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

  /// Convert katakana to hiragana so アリガトウ matches ありがとう exactly.
  /// The prolonged-sound mark ー is preserved (it is shared by both scripts).
  static String katakanaToHiragana(String input) {
    return String.fromCharCodes(input.runes.map(
      (r) => r >= 0x30A1 && r <= 0x30F6 ? r - 0x60 : r,
    ));
  }

  static String normalizeRomaji(String input) {
    var value = input.toLowerCase().trim();
    _macrons.forEach((k, v) => value = value.replaceAll(k, v));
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
    kana = katakanaToHiragana(kana);
    final out = StringBuffer();
    for (var i = 0; i < kana.length;) {
      if (i + 1 < kana.length && pairs.containsKey(kana.substring(i, i + 2))) {
        out.write(pairs[kana.substring(i, i + 2)]);
        i += 2;
      } else {
        final char = kana.substring(i, i + 1);
        if (char == 'っ') {
          if (i + 1 < kana.length) {
            final next = kana.substring(i + 1, i + 2);
            final syllable = pairs[next] ?? '';
            if (syllable.isNotEmpty) out.write(syllable[0]);
          }
        } else if (char == 'ー') {
          final current = out.toString();
          if (current.isNotEmpty) {
            final last = current[current.length - 1];
            if ('aiueo'.contains(last)) out.write(last);
          }
        } else {
          out.write(pairs[char] ?? char);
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
    copy['kanjiKanaNorm'] =
        katakanaToHiragana(copy['kanjiNorm']!).replaceAll(' ', '');
    copy['kanaNorm'] = katakanaToHiragana(kana.toLowerCase());
    copy['kanaPlainNorm'] =
        katakanaToHiragana(kana.toLowerCase()).replaceAll(' ', '');
    copy['romajiNorm'] = romaji;
    copy['moraCount'] = kana.runes.length.toString();
    copy['tokenLen'] = romaji.length.toString();
    copy['meaningVi'] = meaning;
    copy['meaningViPlain'] = normalizeVietnamese(meaning);
    copy['meaningLower'] = meaning.toLowerCase();
    copy['exampleLower'] = example.toLowerCase();
    copy['examplePlain'] = example.isEmpty ? '' : normalizeVietnamese(example);
    return copy;
  }

  /// Exact headword/readings outrank romaji, then prefix, then contains.
  /// Vietnamese primary meanings outrank examples; accent-sensitive matches
  /// receive a bonus over accent-insensitive fallback matches.
  static PreparedJapaneseQuery prepareQuery(String rawQuery) {
    final query = rawQuery.trim().toLowerCase();
    return PreparedJapaneseQuery(
      raw: rawQuery,
      query: query,
      kana: katakanaToHiragana(query.replaceAll(' ', '')),
      romaji: normalizeRomaji(query),
      plain: normalizeVietnamese(query),
    );
  }

  static int score(Map<String, String> entry, String rawQuery) =>
      scorePrepared(entry, prepareQuery(rawQuery));

  static int scorePrepared(
    Map<String, String> entry,
    PreparedJapaneseQuery prepared,
  ) {
    final query = prepared.query;
    if (query.isEmpty) return 0;
    final kanji = entry['kanjiNorm'] ?? (entry['kanji'] ?? '').trim().toLowerCase();
    final kanjiKana = entry['kanjiKanaNorm'] ??
        katakanaToHiragana(kanji).replaceAll(' ', '');
    final kana = entry['kanaNorm'] ??
        katakanaToHiragana((entry['hiragana'] ?? '').trim().toLowerCase());
    final kanaPlain = entry['kanaPlainNorm'] ?? kana.replaceAll(' ', '');
    final romaji = entry['romajiNorm'] ?? kanaToRomaji(kana);
    final meaning = entry['meaningLower'] ??
        (entry['meaningVi'] ?? entry['meaning'] ?? '').toLowerCase();
    final meaningPlain = entry['meaningViPlain'] ?? normalizeVietnamese(meaning);
    final example = entry['exampleLower'] ?? (entry['example'] ?? '').toLowerCase();
    final examplePlain = entry['examplePlain'] ??
        (example.isEmpty ? '' : normalizeVietnamese(example));

    if (query == kanji ||
        query == kana ||
        prepared.kana == kanaPlain ||
        (prepared.kana.isNotEmpty && prepared.kana == kanjiKana)) {
      return 1000;
    }
    if (prepared.romaji.isNotEmpty && prepared.romaji == romaji) return 900;
    if (kanji.startsWith(query) ||
        kana.startsWith(query) ||
        (prepared.kana.isNotEmpty &&
            (kanaPlain.startsWith(prepared.kana) ||
                kanjiKana.startsWith(prepared.kana)))) {
      return 700;
    }
    if (prepared.romaji.length >= 2 && romaji.startsWith(prepared.romaji)) return 650;
    // An exact Vietnamese meaning ("cảm ơn") must outrank longer meanings
    // that merely contain the query ("cảm ơn (lịch sự)").
    if (meaning == query) return 580;
    if (prepared.plain.isNotEmpty && meaningPlain == prepared.plain) return 540;
    if (meaning.contains(query)) return 520;
    if (prepared.plain.isNotEmpty && meaningPlain.contains(prepared.plain)) return 460;
    if (kanji.contains(query) ||
        kana.contains(query) ||
        (prepared.kana.isNotEmpty &&
            (kanaPlain.contains(prepared.kana) ||
                kanjiKana.contains(prepared.kana)))) {
      return 400;
    }
    if (prepared.romaji.length >= 2 && romaji.contains(prepared.romaji)) return 350;
    if (example.contains(query)) return 180;
    if (prepared.plain.isNotEmpty && examplePlain.contains(prepared.plain)) return 120;
    return 0;
  }

  static int jlptTieBreak(Map<String, String> entry) {
    const levels = {'N5': 5, 'N4': 4, 'N3': 3, 'N2': 2, 'N1': 1};
    final level = levels[(entry['level'] ?? '').toUpperCase()] ?? 0;
    return level;
  }

  /// Vocabulary cards before grammar/reading cards at equal relevance, so a
  /// reading passage that merely mentions the query never sits above the
  /// word itself. Nothing is removed; this only orders equal scores.
  static int typeTieBreak(Map<String, String> entry) {
    switch ((entry['type'] ?? '').toLowerCase()) {
      case 'vocab':
        return 3;
      case 'kanji':
        return 2;
      case 'grammar':
        return 1;
      default:
        return 0;
    }
  }

  /// Shared ordering for every search surface: relevance, then card type,
  /// then easier JLPT level, then the shorter reading.
  static int compareRanked(
    Map<String, String> a,
    int scoreA,
    Map<String, String> b,
    int scoreB,
  ) {
    final byScore = scoreB.compareTo(scoreA);
    if (byScore != 0) return byScore;
    final byType = typeTieBreak(b).compareTo(typeTieBreak(a));
    if (byType != 0) return byType;
    final byLevel = jlptTieBreak(b).compareTo(jlptTieBreak(a));
    if (byLevel != 0) return byLevel;
    return (a['hiragana'] ?? '').length.compareTo((b['hiragana'] ?? '').length);
  }

  static List<Map<String, String>> rank(
    Iterable<Map<String, String>> entries,
    String query,
  ) {
    final prepared = prepareQuery(query);
    final ranked = entries
        .map((entry) => (entry: entry, score: scorePrepared(entry, prepared)))
        .where((item) => item.score > 0)
        .toList();
    ranked.sort(
      (a, b) => compareRanked(a.entry, a.score, b.entry, b.score),
    );
    return ranked.map((item) => item.entry).toList();
  }
}
