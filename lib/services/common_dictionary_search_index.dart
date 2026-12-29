import 'dart:async';

import 'japanese_search_ranker.dart';

/// Memory-conscious in-memory index for the large two-column common CSV.
///
/// The CSV contains Japanese headwords and Vietnamese meanings, but no
/// reading/romaji columns. This index therefore never invents readings.
class CommonDictionarySearchIndex {
  CommonDictionarySearchIndex._({
    required this.entries,
    required Map<String, List<int>> headwordExact,
    required List<String> headwordSorted,
    required Map<String, List<int>> headwordTrigrams,
    required Map<String, List<int>> headwordBigrams,
    required Map<String, List<int>> meaningTokens,
    required List<String> meaningTokenSorted,
    required List<String> entryHeadwords,
    required Map<int, Set<String>> entryAliases,
  })  : _headwordExact = headwordExact,
        _headwordSorted = headwordSorted,
        _headwordTrigrams = headwordTrigrams,
        _headwordBigrams = headwordBigrams,
        _meaningTokens = meaningTokens,
        _meaningTokenSorted = meaningTokenSorted,
        _entryHeadwords = entryHeadwords,
        _entryAliases = entryAliases;

  final List<Map<String, String>> entries;
  final Map<String, List<int>> _headwordExact;
  final List<String> _headwordSorted;
  final Map<String, List<int>> _headwordTrigrams;
  final Map<String, List<int>> _headwordBigrams;
  final Map<String, List<int>> _meaningTokens;
  final List<String> _meaningTokenSorted;
  final List<String> _entryHeadwords;
  final Map<int, Set<String>> _entryAliases;

  // Curated reading data, verified against the Agency for Cultural Affairs /
  // MEXT Japanese-learning material (p.14):
  // https://www.nihongo-ews.mext.go.jp/contents_files/download/?cfid=295&content_id=768
  // Cross-check: https://kotobank.jp/word/%E5%AD%A6%E6%A0%A1-45158
  // This is a source-backed override, never a kanji-reading guess.
  static const Map<String, String> _verifiedKanaByHeadword = {
    '学校': 'がっこう',
  };

  static String normalizeHeadword(String input) {
    final out = StringBuffer();
    for (final rune in input.toLowerCase().runes) {
      // Full-width ASCII letters and digits -> ASCII.
      final normalized = rune >= 0xFF01 && rune <= 0xFF5E
          ? rune - 0xFEE0
          : rune;
      // Katakana -> hiragana. Keep the prolonged mark as a real character.
      final kana = normalized >= 0x30A1 && normalized <= 0x30F6
          ? normalized - 0x60
          : normalized;
      out.writeCharCode(kana);
    }
    final normalized = out.toString().replaceAll(RegExp(r'\s+'), '');
    final isRomaji = normalized.isNotEmpty &&
        normalized.runes.every((rune) =>
            (rune >= 0x61 && rune <= 0x7A) ||
            (rune >= 0x30 && rune <= 0x39) ||
            'āēīōūâêîôû'.runes.contains(rune));
    if (isRomaji) return JapaneseSearchRanker.normalizeRomaji(normalized);
    return normalized;
  }

  static String normalizeVietnamese(String input) {
    const replacements = <String, String>{
      'á':'a','à':'a','ả':'a','ã':'a','ạ':'a','ă':'a','ắ':'a','ằ':'a','ẳ':'a','ẵ':'a','ặ':'a','â':'a','ấ':'a','ầ':'a','ẩ':'a','ẫ':'a','ậ':'a',
      'é':'e','è':'e','ẻ':'e','ẽ':'e','ẹ':'e','ê':'e','ế':'e','ề':'e','ể':'e','ễ':'e','ệ':'e',
      'í':'i','ì':'i','ỉ':'i','ĩ':'i','ị':'i',
      'ó':'o','ò':'o','ỏ':'o','õ':'o','ọ':'o','ô':'o','ố':'o','ồ':'o','ổ':'o','ỗ':'o','ộ':'o','ơ':'o','ớ':'o','ờ':'o','ở':'o','ỡ':'o','ợ':'o',
      'ú':'u','ù':'u','ủ':'u','ũ':'u','ụ':'u','ư':'u','ứ':'u','ừ':'u','ử':'u','ữ':'u','ự':'u',
      'ý':'y','ỳ':'y','ỷ':'y','ỹ':'y','ỵ':'y','đ':'d',
    };
    final out = StringBuffer();
    for (final rune in input.toLowerCase().runes) {
      final char = String.fromCharCode(rune);
      out.write(replacements[char] ?? char);
    }
    return out.toString().replaceAll(RegExp(r'[^a-z0-9]+'), ' ').trim();
  }

  static Future<CommonDictionarySearchIndex> build(
    List<Map<String, String>> entries, {
    int yieldEvery = 4000,
  }) async {
    final headwordExact = <String, List<int>>{};
    final headwordTrigrams = <String, List<int>>{};
    final headwordBigrams = <String, List<int>>{};
    final meaningTokens = <String, List<int>>{};
    final entryHeadwords = List<String>.filled(entries.length, '');
    final entryAliases = <int, Set<String>>{};

    for (var i = 0; i < entries.length; i++) {
      final entry = entries[i];
      final word = normalizeHeadword(entry['kanji'] ?? '');
      entryHeadwords[i] = word;
      if (word.isNotEmpty) {
        final aliases = <String>{
          word,
          if (_verifiedKanaByHeadword[word] != null)
            normalizeHeadword(_verifiedKanaByHeadword[word]!),
          if (_verifiedKanaByHeadword[word] != null)
            JapaneseSearchRanker.normalizeRomaji(
              JapaneseSearchRanker.kanaToRomaji(
                _verifiedKanaByHeadword[word]!,
              ),
            ),
        }..remove('');
        if (aliases.length > 1) entryAliases[i] = aliases;
        for (final key in aliases) {
          headwordExact.putIfAbsent(key, () => <int>[]).add(i);
          final seenBigrams = <String>{};
          for (var j = 0; j + 2 <= key.length; j++) {
            seenBigrams.add(key.substring(j, j + 2));
          }
          for (final bigram in seenBigrams) {
            headwordBigrams.putIfAbsent(bigram, () => <int>[]).add(i);
          }
          final seenTrigrams = <String>{};
          for (var j = 0; j + 3 <= key.length; j++) {
            seenTrigrams.add(key.substring(j, j + 3));
          }
          for (final trigram in seenTrigrams) {
            headwordTrigrams.putIfAbsent(trigram, () => <int>[]).add(i);
          }
        }
      }

      final meaning = normalizeVietnamese(
        entry['meaningVi'] ?? entry['meaning'] ?? '',
      );
      for (final token in meaning.split(' ').where((value) => value.length >= 2).toSet()) {
        meaningTokens.putIfAbsent(token, () => <int>[]).add(i);
      }

      if (yieldEvery > 0 && (i + 1) % yieldEvery == 0) {
        await Future<void>.delayed(Duration.zero);
      }
    }

    return CommonDictionarySearchIndex._(
      entries: entries,
      headwordExact: headwordExact,
      headwordSorted: headwordExact.keys.toList()..sort(),
      headwordTrigrams: headwordTrigrams,
      headwordBigrams: headwordBigrams,
      meaningTokens: meaningTokens,
      meaningTokenSorted: meaningTokens.keys.toList()..sort(),
      entryHeadwords: entryHeadwords,
      entryAliases: entryAliases,
    );
  }

  static int _lowerBound(List<String> keys, String query) {
    var low = 0;
    var high = keys.length;
    while (low < high) {
      final middle = (low + high) >> 1;
      if (keys[middle].compareTo(query) < 0) {
        low = middle + 1;
      } else {
        high = middle;
      }
    }
    return low;
  }

  List<Map<String, String>> search(String rawQuery, {int limit = 100}) {
    final query = normalizeHeadword(rawQuery);
    final meaningQuery = normalizeVietnamese(rawQuery);
    if (query.isEmpty && meaningQuery.isEmpty) return const [];

    final scores = <int, int>{};
    void add(Iterable<int> ids, int score) {
      for (final id in ids) {
        final previous = scores[id];
        if (previous == null || score < previous) scores[id] = score;
      }
    }

    final exact = _headwordExact[query];
    if (exact != null) add(exact, 0);

    if (query.isNotEmpty) {
      for (var i = _lowerBound(_headwordSorted, query); i < _headwordSorted.length; i++) {
        final key = _headwordSorted[i];
        if (!key.startsWith(query)) break;
        if (key != query) add(_headwordExact[key]!, 1);
      }

      if (query.runes.length == 2) {
        final posting = _headwordBigrams[query];
        for (final id in posting ?? const <int>[]) {
          if (_entryHeadwords[id].contains(query) ||
              (_entryAliases[id]?.any((key) => key.contains(query)) ?? false)) {
            add([id], 4);
          }
        }
      } else if (query.runes.length >= 3) {
        List<int>? smallest;
        for (var i = 0; i + 3 <= query.length; i++) {
          final posting = _headwordTrigrams[query.substring(i, i + 3)];
          if (posting == null) {
            smallest = const <int>[];
            break;
          }
          if (smallest == null || posting.length < smallest.length) smallest = posting;
        }
        for (final id in smallest ?? const <int>[]) {
          if (_entryHeadwords[id].contains(query) ||
              (_entryAliases[id]?.any((key) => key.contains(query)) ?? false)) {
            add([id], 4);
          }
        }
      }
    }

    final tokens = meaningQuery.split(' ').where((token) => token.length >= 2).toList();
    if (tokens.isNotEmpty) {
      Set<int>? matching;
      for (final token in tokens) {
        final tokenMatches = <int>{};
        for (var i = _lowerBound(_meaningTokenSorted, token); i < _meaningTokenSorted.length; i++) {
          final key = _meaningTokenSorted[i];
          if (!key.startsWith(token)) break;
          tokenMatches.addAll(_meaningTokens[key]!);
        }
        matching = matching == null
            ? tokenMatches
            : matching.intersection(tokenMatches);
        if (matching.isEmpty) break;
      }
      if (matching != null && matching.isNotEmpty) {
        add(matching, tokens.length > 1 ? 5 : 6);
      }
    }

    final ids = scores.keys.toList()
      ..sort((a, b) {
        final scoreOrder = scores[a]!.compareTo(scores[b]!);
        if (scoreOrder != 0) return scoreOrder;
        final aWord = _entryHeadwords[a];
        final bWord = _entryHeadwords[b];
        final lengthOrder = aWord.length.compareTo(bWord.length);
        return lengthOrder != 0 ? lengthOrder : a.compareTo(b);
      });

    return ids.take(limit).map((id) => entries[id]).toList(growable: false);
  }
}
).hasMatch(normalized)) {
      return JapaneseSearchRanker.normalizeRomaji(normalized);
    }
    return normalized;
  }

  static String normalizeVietnamese(String input) {
    const replacements = <String, String>{
      'á':'a','à':'a','ả':'a','ã':'a','ạ':'a','ă':'a','ắ':'a','ằ':'a','ẳ':'a','ẵ':'a','ặ':'a','â':'a','ấ':'a','ầ':'a','ẩ':'a','ẫ':'a','ậ':'a',
      'é':'e','è':'e','ẻ':'e','ẽ':'e','ẹ':'e','ê':'e','ế':'e','ề':'e','ể':'e','ễ':'e','ệ':'e',
      'í':'i','ì':'i','ỉ':'i','ĩ':'i','ị':'i',
      'ó':'o','ò':'o','ỏ':'o','õ':'o','ọ':'o','ô':'o','ố':'o','ồ':'o','ổ':'o','ỗ':'o','ộ':'o','ơ':'o','ớ':'o','ờ':'o','ở':'o','ỡ':'o','ợ':'o',
      'ú':'u','ù':'u','ủ':'u','ũ':'u','ụ':'u','ư':'u','ứ':'u','ừ':'u','ử':'u','ữ':'u','ự':'u',
      'ý':'y','ỳ':'y','ỷ':'y','ỹ':'y','ỵ':'y','đ':'d',
    };
    final out = StringBuffer();
    for (final rune in input.toLowerCase().runes) {
      final char = String.fromCharCode(rune);
      out.write(replacements[char] ?? char);
    }
    return out.toString().replaceAll(RegExp(r'[^a-z0-9]+'), ' ').trim();
  }

  static Future<CommonDictionarySearchIndex> build(
    List<Map<String, String>> entries, {
    int yieldEvery = 4000,
  }) async {
    final headwordExact = <String, List<int>>{};
    final headwordTrigrams = <String, List<int>>{};
    final headwordBigrams = <String, List<int>>{};
    final meaningTokens = <String, List<int>>{};
    final entryHeadwords = List<String>.filled(entries.length, '');

    for (var i = 0; i < entries.length; i++) {
      final entry = entries[i];
      final word = normalizeHeadword(entry['kanji'] ?? '');
      entryHeadwords[i] = word;
      if (word.isNotEmpty) {
        headwordExact.putIfAbsent(word, () => <int>[]).add(i);
        final seenBigrams = <String>{};
        for (var j = 0; j + 2 <= word.length; j++) {
          seenBigrams.add(word.substring(j, j + 2));
        }
        for (final bigram in seenBigrams) {
          headwordBigrams.putIfAbsent(bigram, () => <int>[]).add(i);
        }
        final seenTrigrams = <String>{};
        for (var j = 0; j + 3 <= word.length; j++) {
          seenTrigrams.add(word.substring(j, j + 3));
        }
        for (final trigram in seenTrigrams) {
          headwordTrigrams.putIfAbsent(trigram, () => <int>[]).add(i);
        }
      }

      final meaning = normalizeVietnamese(
        entry['meaningVi'] ?? entry['meaning'] ?? '',
      );
      for (final token in meaning.split(' ').where((value) => value.length >= 2).toSet()) {
        meaningTokens.putIfAbsent(token, () => <int>[]).add(i);
      }

      if (yieldEvery > 0 && (i + 1) % yieldEvery == 0) {
        await Future<void>.delayed(Duration.zero);
      }
    }

    return CommonDictionarySearchIndex._(
      entries: entries,
      headwordExact: headwordExact,
      headwordSorted: headwordExact.keys.toList()..sort(),
      headwordTrigrams: headwordTrigrams,
      headwordBigrams: headwordBigrams,
      meaningTokens: meaningTokens,
      meaningTokenSorted: meaningTokens.keys.toList()..sort(),
      entryHeadwords: entryHeadwords,
    );
  }

  static int _lowerBound(List<String> keys, String query) {
    var low = 0;
    var high = keys.length;
    while (low < high) {
      final middle = (low + high) >> 1;
      if (keys[middle].compareTo(query) < 0) {
        low = middle + 1;
      } else {
        high = middle;
      }
    }
    return low;
  }

  List<Map<String, String>> search(String rawQuery, {int limit = 100}) {
    final query = normalizeHeadword(rawQuery);
    final meaningQuery = normalizeVietnamese(rawQuery);
    if (query.isEmpty && meaningQuery.isEmpty) return const [];

    final scores = <int, int>{};
    void add(Iterable<int> ids, int score) {
      for (final id in ids) {
        final previous = scores[id];
        if (previous == null || score < previous) scores[id] = score;
      }
    }

    final exact = _headwordExact[query];
    if (exact != null) add(exact, 0);

    if (query.isNotEmpty) {
      for (var i = _lowerBound(_headwordSorted, query); i < _headwordSorted.length; i++) {
        final key = _headwordSorted[i];
        if (!key.startsWith(query)) break;
        if (key != query) add(_headwordExact[key]!, 1);
      }

      if (query.runes.length == 2) {
        final posting = _headwordBigrams[query];
        for (final id in posting ?? const <int>[]) {
          if (_entryHeadwords[id].contains(query)) add([id], 4);
        }
      } else if (query.runes.length >= 3) {
        List<int>? smallest;
        for (var i = 0; i + 3 <= query.length; i++) {
          final posting = _headwordTrigrams[query.substring(i, i + 3)];
          if (posting == null) {
            smallest = const <int>[];
            break;
          }
          if (smallest == null || posting.length < smallest.length) smallest = posting;
        }
        for (final id in smallest ?? const <int>[]) {
          if (_entryHeadwords[id].contains(query)) add([id], 4);
        }
      }
    }

    final tokens = meaningQuery.split(' ').where((token) => token.length >= 2).toList();
    if (tokens.isNotEmpty) {
      Set<int>? matching;
      for (final token in tokens) {
        final tokenMatches = <int>{};
        for (var i = _lowerBound(_meaningTokenSorted, token); i < _meaningTokenSorted.length; i++) {
          final key = _meaningTokenSorted[i];
          if (!key.startsWith(token)) break;
          tokenMatches.addAll(_meaningTokens[key]!);
        }
        matching = matching == null
            ? tokenMatches
            : matching.intersection(tokenMatches);
        if (matching.isEmpty) break;
      }
      if (matching != null && matching.isNotEmpty) {
        add(matching, tokens.length > 1 ? 5 : 6);
      }
    }

    final ids = scores.keys.toList()
      ..sort((a, b) {
        final scoreOrder = scores[a]!.compareTo(scores[b]!);
        if (scoreOrder != 0) return scoreOrder;
        final aWord = _entryHeadwords[a];
        final bWord = _entryHeadwords[b];
        final lengthOrder = aWord.length.compareTo(bWord.length);
        return lengthOrder != 0 ? lengthOrder : a.compareTo(b);
      });

    return ids.take(limit).map((id) => entries[id]).toList(growable: false);
  }
}
