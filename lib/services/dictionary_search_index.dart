import 'dart:async';

/// Preserve the existing identity: level|type|kanji|hiragana.
/// Materialize the original UI record only for the small displayed result set.
class DictionaryEntry {
  const DictionaryEntry({
    required this.id,
    required this.word,
    required this.type,
    this.reading,
    this.romaji,
    this.meaningVi,
    this.example,
    this.jlptLevel,
    required this.source,
    this.frequencyRank,
  });

  factory DictionaryEntry.fromRecord(
    Map<String, String> record, {
    required String Function(String kana) kanaToRomaji,
  }) {
    final level = (record['level'] ?? '').trim();
    final type = (record['type'] ?? '').trim();
    final word = (record['kanji'] ?? '').trim();
    final reading = (record['hiragana'] ?? '').trim();
    // The current romaji field is also used for Vietnamese Sino readings/notes.
    // Do not assume it is Japanese romaji; derive only from valid kana.
    final validReading = _kanaOnly.hasMatch(reading) ? reading : null;
    return DictionaryEntry(
      id: '$level|$type|$word|$reading',
      word: word,
      type: type,
      reading: validReading,
      romaji: validReading == null ? null : kanaToRomaji(validReading),
      meaningVi: (record['meaningVi'] ?? record['meaning'] ?? '').trim(),
      example: (record['example'] ?? '').trim(),
      jlptLevel: level,
      source: level == 'Phổ thông' ? 'common' : 'jlpt',
    );
  }

  final String id;
  final String word;
  final String type;
  final String? reading;
  final String? romaji;
  final String? meaningVi;
  final String? example;
  final String? jlptLevel;
  final String source;
  final int? frequencyRank;

  Map<String, String> toRecord() => <String, String>{
        'level': jlptLevel ?? '',
        'type': type,
        'kanji': word,
        'hiragana': reading ?? '',
        'romaji': romaji ?? '',
        'meaning': meaningVi ?? '',
        'example': example ?? '',
      };
}

class ScoredDictionaryEntry {
  const ScoredDictionaryEntry(this.entry, this.score);
  final DictionaryEntry entry;
  final int score;
}

final RegExp _kanaOnly = RegExp(r'^[ぁ-んァ-ヶー]+$');
final RegExp _romajiOnly = RegExp(r'^[a-z]+$');

/// Normalize Japanese, romaji and Vietnamese into a compact lookup key.
/// Spaces are removed here; multiword Vietnamese matching uses meaning tokens.
String normalizeDictionarySearch(String input) {
  var value = input.trim().toLowerCase();
  value = String.fromCharCodes(value.runes.map((r) {
    if (r >= 0x30A1 && r <= 0x30F6) return r - 0x60;
    // Normalize full-width ASCII letters/digits so CD and ＣＤ are equivalent.
    if (r >= 0xFF01 && r <= 0xFF5E) return r - 0xFEE0;
    return r;
  }));

  const replacements = <String, String>{
    'ō': 'ou', 'ū': 'uu', 'ā': 'aa', 'ē': 'ee', 'ī': 'ii',
    'à': 'a', 'á': 'a', 'ả': 'a', 'ã': 'a', 'ạ': 'a',
    'ă': 'a', 'ằ': 'a', 'ắ': 'a', 'ẳ': 'a', 'ẵ': 'a', 'ặ': 'a',
    'â': 'a', 'ầ': 'a', 'ấ': 'a', 'ẩ': 'a', 'ẫ': 'a', 'ậ': 'a',
    'è': 'e', 'é': 'e', 'ẻ': 'e', 'ẽ': 'e', 'ẹ': 'e',
    'ê': 'e', 'ề': 'e', 'ế': 'e', 'ể': 'e', 'ễ': 'e', 'ệ': 'e',
    'ì': 'i', 'í': 'i', 'ỉ': 'i', 'ĩ': 'i', 'ị': 'i',
    'ò': 'o', 'ó': 'o', 'ỏ': 'o', 'õ': 'o', 'ọ': 'o',
    'ô': 'o', 'ồ': 'o', 'ố': 'o', 'ổ': 'o', 'ỗ': 'o', 'ộ': 'o',
    'ơ': 'o', 'ờ': 'o', 'ớ': 'o', 'ở': 'o', 'ỡ': 'o', 'ợ': 'o',
    'ù': 'u', 'ú': 'u', 'ủ': 'u', 'ũ': 'u', 'ụ': 'u',
    'ư': 'u', 'ừ': 'u', 'ứ': 'u', 'ử': 'u', 'ữ': 'u', 'ự': 'u',
    'ỳ': 'y', 'ý': 'y', 'ỷ': 'y', 'ỹ': 'y', 'ỵ': 'y', 'đ': 'd',
  };
  replacements.forEach((from, to) => value = value.replaceAll(from, to));

  value = value
      .replaceAll('ou', 'o')
      .replaceAll('oo', 'o')
      .replaceAll('uu', 'u')
      .replaceAll('aa', 'a')
      .replaceAll('ee', 'e')
      .replaceAll('ii', 'i');
  return value.replaceAll(RegExp(r'[^a-z0-9ぁ-ん一-龯]+'), '');
}

Set<String> romajiVariantKeys(String primaryRomajiKey) {
  if (primaryRomajiKey.isEmpty) return const {};
  final kunrei = primaryRomajiKey
      .replaceAll('shi', 'si')
      .replaceAll('chi', 'ti')
      .replaceAll('tsu', 'tu')
      .replaceAll('fu', 'hu')
      .replaceAll('ji', 'zi')
      .replaceAll('mb', 'nb')
      .replaceAll('mp', 'np');
  final hepburn = primaryRomajiKey
      .replaceAll('si', 'shi')
      .replaceAll('ti', 'chi')
      .replaceAll('tu', 'tsu')
      .replaceAll('hu', 'fu')
      .replaceAll('zi', 'ji')
      .replaceAll('nb', 'mb')
      .replaceAll('np', 'mp');
  return {kunrei, hepburn}..remove(primaryRomajiKey);
}

String? _validRomajiKey(
  DictionaryEntry entry,
  String Function(String kana) kanaToRomaji,
) {
  if (entry.romaji != null && entry.romaji!.trim().isNotEmpty) {
    final key = normalizeDictionarySearch(entry.romaji!);
    return _romajiOnly.hasMatch(key) ? key : null;
  }
  final reading = entry.reading?.trim() ?? '';
  if (reading.isEmpty || !_kanaOnly.hasMatch(reading)) return null;
  final key = normalizeDictionarySearch(kanaToRomaji(reading));
  return _romajiOnly.hasMatch(key) ? key : null;
}

/// Parallel arrays + two-character prefix buckets.
/// kind 0 = word/reading/romaji; kind 1 = Vietnamese meaning token.
class _BucketIndex {
  final List<String> keys = <String>[];
  final List<int> entryIds = <int>[];
  final List<int> kinds = <int>[];
  final Map<String, List<int>> buckets = <String, List<int>>{};

  void add(String key, int entryId, int kind) {
    if (key.isEmpty) return;
    final index = keys.length;
    keys.add(key);
    entryIds.add(entryId);
    kinds.add(kind);
    final bucketKey = key.length >= 2 ? key.substring(0, 2) : key;
    buckets.putIfAbsent(bucketKey, () => <int>[]).add(index);
  }

  Iterable<int> _candidateKeyIndexes(String query) sync* {
    if (query.length >= 2) {
      yield* buckets[query.substring(0, 2)] ?? const <int>[];
    } else {
      for (final bucket in buckets.entries) {
        if (bucket.key.startsWith(query)) yield* bucket.value;
      }
    }
  }

  void collectExactAndPrefix(
    String query,
    int scoreBase,
    Map<int, int> scores,
  ) {
    for (final keyIndex in _candidateKeyIndexes(query)) {
      final key = keys[keyIndex];
      final exact = key == query;
      if (!exact && !key.startsWith(query)) continue;
      final meaningOffset = kinds[keyIndex] == 1 ? 4 : 0;
      final score = scoreBase + meaningOffset + (exact ? 0 : 1);
      final entryId = entryIds[keyIndex];
      final current = scores[entryId];
      if (current == null || score < current) scores[entryId] = score;
    }
  }
}

class DictionaryIndex {
  DictionaryIndex._(this._entries, this._primary, this._variant);

  final List<DictionaryEntry> _entries;
  final _BucketIndex _primary;
  final _BucketIndex _variant;

  static Future<DictionaryIndex> buildAsync(
    List<DictionaryEntry> entries, {
    required String Function(String kana) kanaToRomaji,
    void Function(double progress)? onProgress,
  }) async {
    final primary = _BucketIndex();
    final variant = _BucketIndex();
    final stopwatch = Stopwatch()..start();

    for (var i = 0; i < entries.length; i++) {
      final entry = entries[i];
      primary.add(normalizeDictionarySearch(entry.word), i, 0);

      final reading = entry.reading?.trim() ?? '';
      if (reading.isNotEmpty && _kanaOnly.hasMatch(reading)) {
        primary.add(normalizeDictionarySearch(reading), i, 0);
      }

      final romajiKey = _validRomajiKey(entry, kanaToRomaji);
      if (romajiKey != null) {
        primary.add(romajiKey, i, 0);
        for (final key in romajiVariantKeys(romajiKey)) {
          variant.add(key, i, 0);
        }
      }

      final meaning = entry.meaningVi?.trim() ?? '';
      if (meaning.isNotEmpty) {
        final tokens = <String>{};
        for (final rawToken in meaning.split(RegExp(r'\s+'))) {
          final token = normalizeDictionarySearch(rawToken);
          if (token.length >= 2) tokens.add(token);
        }
        for (final token in tokens) {
          primary.add(token, i, 1);
        }
      }

      if (i % 500 == 499 && stopwatch.elapsedMilliseconds >= 8) {
        onProgress?.call((i + 1) / entries.length);
        await Future<void>.delayed(Duration.zero);
        stopwatch.reset();
      }
    }

    onProgress?.call(1);
    return DictionaryIndex._(
      List<DictionaryEntry>.unmodifiable(entries),
      primary,
      variant,
    );
  }

  Future<List<ScoredDictionaryEntry>> searchAsync(
    String rawQuery, {
    int limit = 20,
    bool Function()? isCancelled,
  }) async {
    final query = normalizeDictionarySearch(rawQuery);
    if (query.isEmpty) return const [];

    final scores = <int, int>{};
    _primary.collectExactAndPrefix(query, 0, scores);
    _variant.collectExactAndPrefix(query, 2, scores);
    for (final variantQuery in romajiVariantKeys(query)) {
      _variant.collectExactAndPrefix(variantQuery, 2, scores);
    }

    final queryTokens = rawQuery
        .trim()
        .split(RegExp(r'\s+'))
        .map(normalizeDictionarySearch)
        .where((token) => token.length >= 2)
        .toList(growable: false);
    if (queryTokens.length > 1) {
      final candidates = <int, int>{};
      _primary.collectExactAndPrefix(queryTokens.first, 0, candidates);
      for (final entryId in candidates.keys) {
        final meaning = _entries[entryId].meaningVi;
        if (meaning == null) continue;
        final meaningTokens = meaning
            .split(RegExp(r'\s+'))
            .map(normalizeDictionarySearch)
            .where((token) => token.isNotEmpty);
        final matchesAll = queryTokens.every(
          (queryToken) => meaningTokens.any(
            (meaningToken) => meaningToken.startsWith(queryToken),
          ),
        );
        if (matchesAll) {
          final current = scores[entryId];
          if (current == null || 5 < current) scores[entryId] = 5;
        }
      }
    }

    // Contains fallback only scans word/reading/romaji keys, never meanings.
    if (scores.length < limit && query.length >= 3) {
      final stopwatch = Stopwatch()..start();
      for (var keyIndex = 0; keyIndex < _primary.keys.length; keyIndex++) {
        if (_primary.kinds[keyIndex] == 0 &&
            _primary.keys[keyIndex].contains(query)) {
          final entryId = _primary.entryIds[keyIndex];
          final current = scores[entryId];
          if (current == null || 6 < current) scores[entryId] = 6;
        }
        if (keyIndex % 20000 == 19999 &&
            stopwatch.elapsedMilliseconds >= 8) {
          if (isCancelled?.call() ?? false) return const [];
          await Future<void>.delayed(Duration.zero);
          stopwatch.reset();
        }
      }
    }

    if (isCancelled?.call() ?? false) return const [];

    final ids = scores.keys.toList()
      ..sort((a, b) => _compareScored(
            ScoredDictionaryEntry(_entries[a], scores[a]!),
            ScoredDictionaryEntry(_entries[b], scores[b]!),
          ));
    return ids
        .take(limit)
        .map((id) => ScoredDictionaryEntry(_entries[id], scores[id]!))
        .toList(growable: false);
  }
}

int _compareScored(ScoredDictionaryEntry a, ScoredDictionaryEntry b) {
  final byScore = a.score.compareTo(b.score);
  if (byScore != 0) return byScore;
  if (a.entry.source != b.entry.source) {
    return a.entry.source == 'jlpt' ? -1 : 1;
  }
  final byFrequency = (a.entry.frequencyRank ?? 999999)
      .compareTo(b.entry.frequencyRank ?? 999999);
  if (byFrequency != 0) return byFrequency;
  return a.entry.word.length.compareTo(b.entry.word.length);
}


/// Parse the current Bunchaway common CSV format. It has no header row and
/// meanings may contain quoted commas/newlines. Parsing yields to the event
/// loop in short batches so Flutter Web remains responsive.
Future<List<DictionaryEntry>> parseCommonDictionaryCsvAsync(
  String csv, {
  required String Function(String kana) kanaToRomaji,
  void Function(double progress)? onProgress,
}) async {
  final parsed = <DictionaryEntry>[];
  final fields = <String>[];
  var field = StringBuffer();
  var quoted = false;
  var i = 0;
  final stopwatch = Stopwatch()..start();

  void finishRow() {
    fields.add(field.toString());
    field = StringBuffer();
    if (fields.length >= 2) {
      final word = fields[0].trim();
      final meaning = fields[1].trim();
      if (word.isNotEmpty) {
        parsed.add(
          DictionaryEntry.fromRecord(
            <String, String>{
              'level': 'Phổ thông',
              'type': 'vocab',
              'kanji': word,
              'hiragana': '',
              'romaji': '',
              'meaning': meaning,
              'example': '',
            },
            kanaToRomaji: kanaToRomaji,
          ),
        );
      }
    }
    fields.clear();
  }

  while (i < csv.length) {
    final ch = csv[i];
    if (quoted) {
      if (ch == '"') {
        if (i + 1 < csv.length && csv[i + 1] == '"') {
          field.write('"');
          i++;
        } else {
          quoted = false;
        }
      } else {
        field.write(ch);
      }
    } else if (ch == '"' && field.isEmpty) {
      quoted = true;
    } else if (ch == ',') {
      fields.add(field.toString());
      field = StringBuffer();
    } else if (ch == '\n') {
      finishRow();
    } else if (ch != '\r') {
      field.write(ch);
    }
    i++;
    if (i % 20000 == 0 && stopwatch.elapsedMilliseconds >= 8) {
      onProgress?.call(i / csv.length);
      await Future<void>.delayed(Duration.zero);
      stopwatch.reset();
    }
  }
  if (quoted) {
    throw const FormatException('CSV kết thúc khi trường trích dẫn chưa đóng.');
  }
  if (i >= csv.length && (field.isNotEmpty || fields.isNotEmpty)) {
    finishRow();
  }
  onProgress?.call(1);
  return parsed;
}
