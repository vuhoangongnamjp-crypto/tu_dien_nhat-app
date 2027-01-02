import 'dart:async';
import 'dart:convert';
import 'package:flutter/services.dart' show rootBundle;
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import '../services/common_japanese_words.dart';
import '../services/minami_translation_service.dart';
import '../services/minami_locale_service.dart';
import '../services/minami_ui_copy.dart';
import '../services/japanese_search_ranker.dart';
import '../tts_reader.dart';
import '../utils/dictionary_query_url.dart';
import 'minami_voice_translate_screen.dart';
import '../widgets/minami_language_switcher.dart';
import '../widgets/minami_logo_mark.dart';

typedef DictionaryRecord = Map<String, String>;

/// Whether the main search button should show its loading state.
///
/// The general dictionary CSV loads in the background and can take a while
/// on mobile. Once local JLPT/common-word results are already on screen the
/// search must not look stuck on "Đang tra cứu…": the background load is
/// reported with a subtle caption instead. The main loading state is kept
/// only for the general-dictionary tab, or when there is no local result
/// yet for a non-empty query.
bool dictionarySearchButtonLoading({
  required bool generalBusy,
  required bool generalLevelSelected,
  required bool hasVisibleResults,
  required bool hasQuery,
}) {
  if (!generalBusy) return false;
  if (generalLevelSelected) return true;
  return hasQuery && !hasVisibleResults;
}

/// Whether typing/searching may auto-download the general dictionary CSV.
///
/// The general CSV is ~9.8MB gzipped and parsing it indexes ~360k rows:
/// auto-downloading it on every keystroke made common searches such as
/// `gakkou`/`koohii` feel slow on phones and in the Facebook webview even
/// though the offline JLPT/common-word result was already on screen.
/// Auto-load only when the user picked the general tab, when the CSV is
/// already downloaded, or when there is no local result at all. Otherwise
/// the "Tìm thêm trong kho phổ thông" button loads it on demand, so the
/// feature is kept, just not forced on every search.
bool dictionaryShouldAutoLoadGeneral({
  required bool generalLoaded,
  required bool generalLevelSelected,
  required bool hasLocalResults,
}) {
  if (generalLoaded || generalLevelSelected) return true;
  return !hasLocalResults;
}

class MinamiDictionaryScreen extends StatefulWidget {
  final List<DictionaryRecord> entries;
  final String initialQuery;
  final http.Client? httpClient;

  const MinamiDictionaryScreen({
    super.key,
    required this.entries,
    this.initialQuery = '',
    this.httpClient,
  });

  /// Warm the bundled JLPT dictionary in the background (called a few
  /// seconds after app start) so opening Tra từ is instant instead of
  /// fetching/parsing dictionary.json on tap.
  static void preloadBundledEntries() {
    _MinamiDictionaryScreenState._ensureBundledEntries();
  }

  @visibleForTesting
  static void clearCacheForTesting() {
    _MinamiDictionaryScreenState._generalCsvCache = null;
    _MinamiDictionaryScreenState._generalParsedCache = null;
    _MinamiDictionaryScreenState._generalIndexFuture = null;
    _MinamiDictionaryScreenState._generalQueryCache.clear();
  }

  @override
  State<MinamiDictionaryScreen> createState() => _MinamiDictionaryScreenState();
}

class _MinamiDictionaryScreenState extends State<MinamiDictionaryScreen> {
  static const _brand = Color(0xFF963D43);
  static const _favoriteKey = 'minami_dictionary_favorites_v1';
  static const _generalDictionaryUrl =
      'https://raw.githubusercontent.com/bunchaway/tu-dien-nhat-viet/main/final.csv';
  static const _historyKey = 'minami_dictionary_history_v1';
  static const _generalHistoryKey = 'minami_dictionary_general_history_v1';
  static List<DictionaryRecord>? _bundledEntriesCache;
  static Future<List<DictionaryRecord>>? _bundledEntriesFuture;
  static String? _generalCsvCache;
  static List<DictionaryRecord>? _generalParsedCache;
  static Future<List<DictionaryRecord>>? _generalIndexFuture;
  static final Map<String, List<DictionaryRecord>> _generalQueryCache = {};
  static const int _maxQueryCacheEntries = 50;

  Timer? _generalSearchTimer;
  Timer? _localSearchTimer;
  Timer? _urlSyncTimer;
  bool _generalLoading = false;
  bool _generalLoaded = false;
  bool _generalSearching = false;
  String? _generalError;
  List<DictionaryRecord> _generalResults = [];
  int _generalSearchToken = 0;
  String _cachedLocalKey = '';
  List<DictionaryRecord> _cachedLocalResults = const [];

  late final TextEditingController _search;
  List<DictionaryRecord> _indexedEntries = const [];
  String _level = 'Tất cả', _type = 'Tất cả', _view = 'Tất cả';
  Set<String> _favorites = {};
  List<String> _history = [];
  Map<String, DictionaryRecord> _generalHistoryRecords = {};

  static const _levels = ['Tất cả', 'N5', 'N4', 'N3', 'N2', 'N1', 'Phổ thông'];
  static const _types = ['Tất cả', 'Kanji', 'Từ vựng', 'Ngữ pháp', 'Đọc hiểu'];

  String _v(DictionaryRecord e, String k) => (e[k] ?? '').trim();
  String _id(DictionaryRecord e) =>
      '${_v(e, 'level')}|${_v(e, 'type')}|${_v(e, 'kanji')}|${_v(e, 'hiragana')}';

  @override
  void initState() {
    super.initState();
    _search = TextEditingController(text: widget.initialQuery.trim());
    final bundled = _bundledEntriesCache;
    _indexedEntries = mergeCommonJapaneseWords(
      widget.entries.isNotEmpty
          ? widget.entries
          : (bundled ?? const <DictionaryRecord>[]),
    ).map(JapaneseSearchRanker.prepare).toList(growable: false);
    if (widget.entries.isEmpty && bundled == null) _loadBundledEntries();
    _loadPersonalData();
    if (_search.text.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _maybeAutoSearchGeneral();
      });
    }
  }

  /// Fetch/parse dictionary.json once per app session and share it across
  /// every dictionary screen; reopening Tra từ must not re-parse 2MB.
  static Future<List<DictionaryRecord>> _ensureBundledEntries() {
    final cached = _bundledEntriesCache;
    if (cached != null) return Future.value(cached);
    return _bundledEntriesFuture ??= () async {
      try {
        final raw = await rootBundle.loadString('assets/dictionary.json');
        final decoded = jsonDecode(raw);
        if (decoded is! List) return const <DictionaryRecord>[];
        final entries = decoded.whereType<Map>().map((item) {
          String value(String key) => (item[key] ?? '').toString().trim();
          return <String, String>{
            'level': value('level').isEmpty ? 'N1' : value('level'),
            'type': value('type').isEmpty ? 'vocab' : value('type'),
            'kanji': value('kanji'),
            'hiragana': value('hiragana'),
            'romaji': value('romaji'),
            'meaning': value('meaning'),
            'example': value('example'),
          };
        }).toList(growable: false);
        _bundledEntriesCache = entries;
        return entries;
      } catch (_) {
        // General dictionary search remains available if the bundled JLPT
        // asset cannot be read in an embedded/mobile browser.
        return const <DictionaryRecord>[];
      }
    }();
  }

  Future<void> _loadBundledEntries() async {
    final entries = await _ensureBundledEntries();
    if (!mounted || entries.isEmpty) return;
    setState(() {
      _indexedEntries = mergeCommonJapaneseWords(entries)
          .map(JapaneseSearchRanker.prepare)
          .toList(growable: false);
      _invalidateLocalCache();
    });
  }

  bool get _hasLocalResults {
    if (_search.text.trim().isEmpty) return false;
    // _generalResults is empty until the CSV loads, so _results here is
    // exactly the offline JLPT/common-word result set.
    return _results.isNotEmpty;
  }

  /// Auto-search the general dictionary only when it will not make a
  /// search that already has offline results feel slow (see
  /// [dictionaryShouldAutoLoadGeneral]). Waits for the bundled JLPT data
  /// first so a JLPT word is not mistaken for "no local result" while
  /// dictionary.json is still loading.
  Future<void> _maybeAutoSearchGeneral() async {
    if (!_shouldSearchGeneral) return;
    if (_generalLoaded || _generalCsvCache != null) {
      // Already downloaded this session: searching it costs no network.
      await _loadGeneralDictionary();
      return;
    }
    if (_generalLoading) return;
    if (_level != 'Phổ thông' && widget.entries.isEmpty) {
      await _ensureBundledEntries();
      if (!mounted || !_shouldSearchGeneral) return;
      if (_bundledEntriesCache != null &&
          _indexedEntries.length <= commonJapaneseWords.length) {
        await _loadBundledEntries();
        if (!mounted) return;
      }
    }
    if (!dictionaryShouldAutoLoadGeneral(
      generalLoaded: _generalLoaded,
      generalLevelSelected: _level == 'Phổ thông',
      hasLocalResults: _hasLocalResults,
    )) {
      // Offline result already on screen: offer the general dictionary
      // as an explicit button instead of downloading ~9.8MB unasked.
      if (mounted) setState(() {});
      return;
    }
    await _loadGeneralDictionary();
  }

  bool get _shouldSearchGeneral {
    if (_level != 'Tất cả' && _level != 'Phổ thông') return false;
    final query = _search.text.trim();
    if (query.isEmpty) return false;
    final hasJapanese = RegExp(r'[\u3040-\u30FF\u4E00-\u9FFF]').hasMatch(query);
    return hasJapanese || query.runes.length >= 2;
  }

  Future<void> _shareCurrentSearchToFacebook() async {
    final query = _search.text.trim();
    final target = Uri.https(
      'tudien.nhatnguminami.online',
      '/dictionary-ja',
      {
        if (query.isNotEmpty) 'q': query,
        // Shared link reopens in the same UI language (route + q preserved).
        'lang': MinamiLocaleService.locale.value.languageCode,
        'utm_source': 'facebook',
        'utm_medium': 'social',
        'utm_campaign': 'dictionary-share',
      },
    );
    final share = Uri.https('www.facebook.com', '/sharer/sharer.php', {
      'u': target.toString(),
    });
    try {
      await launchUrl(share, mode: LaunchMode.externalApplication);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(minamiTrf('Link tra từ: {url}', {'url': target})),
        ),
      );
    }
  }

  Future<void> _loadPersonalData() async {
    try {
      final p = await SharedPreferences.getInstance();
      if (!mounted) return;
      final savedGeneral = p.getString(_generalHistoryKey);
      final parsedGeneral = <String, DictionaryRecord>{};
      if (savedGeneral != null && savedGeneral.isNotEmpty) {
        final decoded = jsonDecode(savedGeneral);
        if (decoded is Map) {
          decoded.forEach((key, value) {
            if (value is Map) {
              parsedGeneral[key.toString()] = value.map(
                (k, v) => MapEntry(k.toString(), v?.toString() ?? ''),
              );
            }
          });
        }
      }
      setState(() {
        _favorites = (p.getStringList(_favoriteKey) ?? []).toSet();
        _history = p.getStringList(_historyKey) ?? [];
        _generalHistoryRecords = parsedGeneral;
      });
    } catch (_) {
      // Search and dictionary browsing must remain available even if browser
      // storage is blocked or unavailable; only personal history/favorites degrade.
    }
  }

  @override
  void dispose() {
    _generalSearchTimer?.cancel();
    _localSearchTimer?.cancel();
    _urlSyncTimer?.cancel();
    _search.dispose();
    TtsReader.stop();
    super.dispose();
  }

  void _invalidateLocalCache() {
    _cachedLocalKey = '';
  }

  void _selectLevel(String value) {
    _generalSearchTimer?.cancel();
    ++_generalSearchToken;
    setState(() {
      _level = value;
      _view = 'Tất cả';
      if (value == 'Phổ thông') _type = 'Tất cả';
      _generalResults = [];
      _generalSearching = false;
    });
    if (value == 'Phổ thông') _loadGeneralDictionary();
  }

  /// Mirror the query into ?q= (debounced) so a page reload while the
  /// general dictionary downloads restores the same search on restart.
  void _syncQueryToUrlSoon() {
    _urlSyncTimer?.cancel();
    _urlSyncTimer = Timer(const Duration(milliseconds: 350), () {
      syncDictionaryQueryToUrl(_search.text);
    });
  }

  void _onSearchChanged(String value) {
    _syncQueryToUrlSoon();
    _generalSearchTimer?.cancel();
    _localSearchTimer?.cancel();
    ++_generalSearchToken;
    _invalidateLocalCache();
    final trimmed = value.trim();
    if (trimmed.isEmpty) {
      setState(() {
        _view = 'Tất cả';
        _generalResults = [];
        _generalSearching = false;
      });
      return;
    }

    // Local JLPT/common search is in-memory and single-pass: show results
    // in the same frame as the keystroke, no debounce lag.
    setState(() {
      _view = 'Tất cả';
    });

    if (!_shouldSearchGeneral) return;
    _generalSearchTimer = Timer(const Duration(milliseconds: 300), () async {
      await _maybeAutoSearchGeneral();
      // If the first download is already in progress, _loadGeneralDictionary
      // will search using the latest text when that shared request completes.
    });
  }

  Future<void> _triggerSearch() async {
    syncDictionaryQueryToUrl(_search.text);
    FocusScope.of(context).unfocus();
    _generalSearchTimer?.cancel();
    _localSearchTimer?.cancel();
    _invalidateLocalCache();
    setState(() => _view = 'Tất cả');
    if (_shouldSearchGeneral) {
      await _maybeAutoSearchGeneral();
      if (_level == 'Phổ thông') return;
    }
    // Re-filter local JLPT entries immediately.
    if (mounted) setState(() {});
  }

  Future<void> _loadGeneralDictionary() async {
    // Persist the query in the URL before the heavy CSV download/parse,
    // so even if the browser reloads the page the search is restored.
    syncDictionaryQueryToUrl(_search.text);
    // The initial query may preload the CSV while the JLPT view is active.
    // Switching to the general dictionary clears visible results, so always
    // re-run the current query when the data is already loaded.
    if (_generalLoaded) {
      await _runGeneralSearch();
      return;
    }
    if (_generalLoading) return;
    if (_generalCsvCache != null) {
      setState(() {
        _generalLoaded = true;
        _generalError = null;
      });
      await _runGeneralSearch();
      return;
    }
    setState(() {
      _generalLoading = true;
      _generalError = null;
    });
    final client = widget.httpClient ?? http.Client();
    final ownsClient = widget.httpClient == null;
    try {
      final response = await client
          .get(Uri.parse(_generalDictionaryUrl))
          .timeout(const Duration(seconds: 45));
      if (response.statusCode != 200) {
        throw Exception(
          minamiTrf('Máy chủ dữ liệu trả về mã HTTP {code}.', {
            'code': response.statusCode,
          }),
        );
      }
      final body = utf8.decode(response.bodyBytes, allowMalformed: true);
      if (body.trim().isEmpty) {
        throw FormatException(minamiTr('Dữ liệu tải về trống.'));
      }
      _generalCsvCache = body;
      _generalParsedCache = null;
      _generalQueryCache.clear();
      if (!mounted) return;
      setState(() {
        _generalLoaded = true;
        _generalLoading = false;
        _generalError = null;
      });
      await _runGeneralSearch();
    } catch (error) {
      if (!mounted) return;
      final detail = MinamiTranslationService.describeNetworkError(
        error,
        targetName: minamiTr('kho từ điển phổ thông'),
      );
      setState(() {
        _generalLoading = false;
        // Stored untranslated; the display template below is localized
        // at build time so switching language updates the message.
        _generalError = detail;
      });
    } finally {
      if (ownsClient) client.close();
    }
  }

  Future<List<DictionaryRecord>> _ensureGeneralIndex() {
    final existing = _generalParsedCache;
    if (existing != null) return Future.value(existing);
    final pending = _generalIndexFuture;
    if (pending != null) return pending;
    final future = _buildGeneralIndex();
    _generalIndexFuture = future;
    return future.whenComplete(() {
      if (identical(_generalIndexFuture, future)) _generalIndexFuture = null;
    });
  }

  Future<List<DictionaryRecord>> _buildGeneralIndex() async {
    final csv = _generalCsvCache;
    if (csv == null) return const [];

    final parsed = <DictionaryRecord>[];
    final fields = <String>[];
    var field = StringBuffer();
    var quoted = false;
    var i = 0;

    void finishRow() {
      fields.add(field.toString());
      field = StringBuffer();
      if (fields.length >= 2) {
        final word = fields[0].trim();
        final meaning = fields[1].trim();
        if (word.isNotEmpty) {
          parsed.add(
            JapaneseSearchRanker.prepare(<String, String>{
              'level': 'Phổ thông',
              'type': 'vocab',
              'kanji': word,
              'hiragana': '',
              'romaji': '',
              'meaning': meaning,
              'example': '',
            }),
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
      if (i % 50000 == 0) {
        await Future<void>.delayed(Duration.zero);
      }
    }
    if (i >= csv.length && (field.isNotEmpty || fields.isNotEmpty)) {
      finishRow();
    }
    _generalParsedCache = parsed;
    return parsed;
  }

  Future<void> _runGeneralSearch() async {
    final csv = _generalCsvCache;
    final query = _search.text.trim().toLowerCase();
    final token = ++_generalSearchToken;
    if (csv == null || query.isEmpty) {
      if (mounted) {
        setState(() {
          _generalResults = [];
          _generalSearching = false;
        });
      }
      return;
    }

    final cached = _generalQueryCache[query];
    if (cached != null) {
      if (mounted) {
        setState(() {
          _generalResults = cached;
          _generalSearching = false;
        });
      }
      return;
    }

    if (mounted) {
      setState(() => _generalSearching = true);
    }

    final index = await _ensureGeneralIndex();
    if (!mounted || token != _generalSearchToken) return;

    final prepared = JapaneseSearchRanker.prepareQuery(query);
    final found = <({DictionaryRecord entry, int score})>[];
    for (var i = 0; i < index.length; i++) {
      final record = index[i];
      final score = JapaneseSearchRanker.scorePrepared(record, prepared);
      if (score > 0) found.add((entry: record, score: score));
      if (found.length >= 500) {
        found.sort(
          (a, b) => JapaneseSearchRanker.compareRanked(
            a.entry,
            a.score,
            b.entry,
            b.score,
          ),
        );
        found.removeRange(100, found.length);
      }
      if (i > 0 && i % 12000 == 0) {
        await Future<void>.delayed(Duration.zero);
        if (!mounted || token != _generalSearchToken) return;
      }
    }
    found.sort(
      (a, b) => JapaneseSearchRanker.compareRanked(
        a.entry,
        a.score,
        b.entry,
        b.score,
      ),
    );
    final ranked = found.take(100).map((item) => item.entry).toList();
    if (_generalQueryCache.length >= _maxQueryCacheEntries) {
      _generalQueryCache.remove(_generalQueryCache.keys.first);
    }
    _generalQueryCache[query] = ranked;
    if (!mounted || token != _generalSearchToken) return;
    setState(() {
      _generalResults = ranked;
      _generalSearching = false;
    });
  }

  Future<void> _toggleFavorite(DictionaryRecord e) async {
    final id = _id(e);
    setState(() {
      if (!_favorites.add(id)) _favorites.remove(id);
    });
    try {
      final p = await SharedPreferences.getInstance();
      await p.setStringList(_favoriteKey, _favorites.toList());
    } catch (_) {
      // Keep in-memory state if browser storage is unavailable.
    }
  }

  Future<void> _recordHistory(DictionaryRecord e) async {
    final id = _id(e);
    _history.remove(id);
    _history.insert(0, id);
    if (_history.length > 60) _history = _history.take(60).toList();
    if (e['level'] == 'Phổ thông') {
      _generalHistoryRecords[id] = Map<String, String>.from(e);
    }
    if (mounted) setState(() {});
    try {
      final p = await SharedPreferences.getInstance();
      await p.setStringList(_historyKey, _history);
      if (e['level'] == 'Phổ thông') {
        await p.setString(_generalHistoryKey, jsonEncode(_generalHistoryRecords));
      }
    } catch (_) {
      // Keep in-memory history if browser storage is unavailable.
    }
  }

  Future<void> _openSourceUrl() async {
    try {
      await launchUrl(
        Uri.parse('https://github.com/bunchaway/tu-dien-nhat-viet'),
        mode: LaunchMode.externalApplication,
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(minamiTr('Không thể mở liên kết nguồn dữ liệu.')),
        ),
      );
    }
  }

  String _category(String raw) {
    switch (raw.toLowerCase()) {
      case 'kanji':
        return 'Kanji';
      case 'grammar':
        return 'Ngữ pháp';
      case 'reading':
        return 'Đọc hiểu';
      default:
        return 'Từ vựng';
    }
  }

  List<DictionaryRecord> get _results {
    if (_level == 'Phổ thông') {
      if (_view == 'Yêu thích') {
        return _generalHistoryRecords.values
            .where((e) => _favorites.contains(_id(e)))
            .toList();
      }
      return _generalResults;
    }
    final q = _search.text.trim();
    final cacheKey = '$_level|$_type|$_view|$q|${_view == 'Yêu thích' ? _favorites.length : 0}';
    List<DictionaryRecord> localResults;
    if (_cachedLocalKey == cacheKey) {
      localResults = _cachedLocalResults;
    } else {
      // Single pass: score each entry once (previously filtered with
      // scorePrepared, then rank() scored everything a second time).
      final prepared = JapaneseSearchRanker.prepareQuery(q);
      final scored = <({DictionaryRecord entry, int score})>[];
      for (final e in _indexedEntries) {
        if (_level != 'Tất cả' && _v(e, 'level') != _level) continue;
        if (_type != 'Tất cả' && _category(_v(e, 'type')) != _type) continue;
        if (_view == 'Yêu thích' && !_favorites.contains(_id(e))) continue;
        if (q.isEmpty) {
          scored.add((entry: e, score: 0));
          if (scored.length >= 80) break;
        } else {
          final score = JapaneseSearchRanker.scorePrepared(e, prepared);
          if (score > 0) scored.add((entry: e, score: score));
        }
      }
      if (q.isNotEmpty) {
        scored.sort(
          (a, b) => JapaneseSearchRanker.compareRanked(
            a.entry,
            a.score,
            b.entry,
            b.score,
          ),
        );
      }
      localResults = scored.take(80).map((item) => item.entry).toList();
      _cachedLocalKey = cacheKey;
      _cachedLocalResults = localResults;
    }

    // In "Tất cả", combine local JLPT matches with the general dictionary.
    // Keep JLPT level/type filters and the existing "Phổ thông" view intact.
    if (_level == 'Tất cả' &&
        _view == 'Tất cả' &&
        q.isNotEmpty &&
        (_type == 'Tất cả' || _type == 'Từ vựng') &&
        _generalResults.isNotEmpty) {
      return [...localResults, ..._generalResults];
    }
    return localResults;
  }

  void _openVoiceInterpreter() {
    TtsReader.stop();
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => const MinamiVoiceTranslateScreen(
          initialPair: VoiceInterpreterPair.viJa,
        ),
      ),
    );
  }

  void _openEntry(DictionaryRecord e) {
    _recordHistory(e);
    TtsReader.stop();
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFFFAF8F6),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        final jp =
            _v(e, 'hiragana').isNotEmpty ? _v(e, 'hiragana') : _v(e, 'kanji');
        final example = _v(e, 'example');
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            // Rebuild the sheet when the UI language changes.
            Localizations.localeOf(ctx);
            final isFav = _favorites.contains(_id(e));
            return DraggableScrollableSheet(
              expand: false,
              initialChildSize: 0.72,
              maxChildSize: 0.94,
              builder: (ctx, scroll) => ListView(
                controller: scroll,
                padding: const EdgeInsets.fromLTRB(20, 18, 20, 32),
                children: [
                  Center(
                    child: Container(
                      width: 42,
                      height: 4,
                      decoration: BoxDecoration(
                        color: Colors.black26,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      Chip(label: Text(minamiTr(_v(e, 'level')))),
                      const SizedBox(width: 8),
                      Chip(label: Text(minamiTr(_category(_v(e, 'type'))))),
                      const Spacer(),
                      IconButton(
                        tooltip: minamiTr(
                          isFav ? 'Bỏ yêu thích' : 'Lưu yêu thích',
                        ),
                        onPressed: () {
                          _toggleFavorite(e);
                          setSheetState(() {});
                        },
                        icon: Icon(
                          isFav ? Icons.bookmark : Icons.bookmark_border,
                          color: _brand,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    _v(e, 'kanji').isNotEmpty ? _v(e, 'kanji') : jp,
                    style: const TextStyle(
                      fontSize: 36,
                      fontWeight: FontWeight.bold,
                      color: _brand,
                    ),
                  ),
                  if (_v(e, 'hiragana').isNotEmpty)
                    Text(
                      _v(e, 'hiragana'),
                      style:
                          const TextStyle(fontSize: 20, color: Colors.black54),
                    ),
                  const SizedBox(height: 14),
                  Text(
                    _v(e, 'meaning'),
                    style: const TextStyle(fontSize: 18, height: 1.5),
                  ),
                  if (_v(e, 'romaji').isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text(
                      minamiTrf('Romaji: {romaji}', {
                        'romaji': _v(e, 'romaji'),
                      }),
                      style: const TextStyle(fontSize: 14),
                    ),
                  ],
                  if (example.isNotEmpty) ...[
                    const Divider(height: 28),
                    Text(
                      minamiTr('Ví dụ / nội dung'),
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        color: _brand,
                      ),
                    ),
                    const SizedBox(height: 8),
                    SelectableText(
                      example,
                      style: const TextStyle(fontSize: 15, height: 1.6),
                    ),
                  ],
                  const Divider(height: 28),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      OutlinedButton.icon(
                        onPressed: () => TtsReader.speakJapanese(jp,
                            keyId: 'minami_detail_ja'),
                        icon: const Icon(Icons.volume_up),
                        label: Text(minamiTr('Nghe tiếng Nhật')),
                      ),
                      OutlinedButton.icon(
                        onPressed: () => TtsReader.speakVietnamese(
                          _v(e, 'meaning'),
                          keyId: 'minami_detail_vi',
                        ),
                        icon: const Icon(Icons.record_voice_over),
                        label: Text(minamiTr('Nghe tiếng Việt')),
                      ),
                    ],
                  ),
                ],
              ),
            );
          },
        );
      },
    ).whenComplete(TtsReader.stop);
  }

  Widget _entryCard(DictionaryRecord e) {
    final fav = _favorites.contains(_id(e));
    return Card(
      margin: const EdgeInsets.only(bottom: 9),
      elevation: 0,
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: Color(0xFFECE4E1)),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => _openEntry(e),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 58,
                height: 58,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: const Color(0xFFFFF1EF),
                  borderRadius: BorderRadius.circular(12),
                ),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      _v(e, 'kanji').isNotEmpty
                          ? _v(e, 'kanji')
                          : (_v(e, 'hiragana').isNotEmpty
                              ? _v(e, 'hiragana')
                              : '?'),
                      style: const TextStyle(
                        fontSize: 27,
                        fontWeight: FontWeight.bold,
                        color: _brand,
                      ),
                    ),
                  ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          minamiTr(_v(e, 'level')),
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: _brand,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          minamiTr(_category(_v(e, 'type'))),
                          style: const TextStyle(
                            fontSize: 11,
                            color: Colors.black54,
                          ),
                        ),
                      ],
                    ),
                    if (_v(e, 'hiragana').isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 3),
                        child: Text(
                          _v(e, 'hiragana'),
                          style: const TextStyle(fontSize: 13, color: _brand),
                        ),
                      ),
                    const SizedBox(height: 4),
                    Text(
                      _v(e, 'meaning'),
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 14, height: 1.35),
                    ),
                  ],
                ),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                tooltip: minamiTr(fav ? 'Bỏ lưu' : 'Lưu từ'),
                onPressed: () => _toggleFavorite(e),
                icon: Icon(
                  fav ? Icons.bookmark : Icons.bookmark_border,
                  color: fav ? _brand : Colors.black38,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    if (_level == 'Phổ thông') {
      if (_generalLoading || _generalSearching) {
        return Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const CircularProgressIndicator(),
                const SizedBox(height: 12),
                Text(
                  minamiTr('Đang tải / tìm trong kho từ điển phổ thông…'),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        );
      }
      if (_generalError != null) {
        return Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.cloud_off, size: 36, color: Colors.redAccent),
                const SizedBox(height: 10),
                Text(
                  minamiTrf(
                    '{detail} Kho JLPT N1–N5 vẫn tra cứu bình thường.',
                    {'detail': _generalError!},
                  ),
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.black87),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  alignment: WrapAlignment.center,
                  children: [
                    FilledButton.icon(
                      onPressed: _loadGeneralDictionary,
                      icon: const Icon(Icons.refresh),
                      label: Text(minamiTr('Thử lại')),
                      style: FilledButton.styleFrom(
                        backgroundColor: _brand,
                        foregroundColor: Colors.white,
                      ),
                    ),
                    OutlinedButton(
                      onPressed: () => _selectLevel('Tất cả'),
                      child: Text(minamiTr('Dùng kho JLPT offline')),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      }
      if (_search.text.trim().isEmpty) {
        return Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              minamiTr(
                'Nhập từ khóa tiếng Nhật hoặc tiếng Việt rồi bấm "Tra từ điển".',
              ),
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.black54),
            ),
          ),
        );
      }
    }

    final query = _search.text.trim();
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              minamiTr(
                'Không tìm thấy kết quả phù hợp. Thử từ khóa khác nhé!',
              ),
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.black54),
            ),
            if (_level != 'Phổ thông' && query.isNotEmpty) ...[
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: () => _selectLevel('Phổ thông'),
                icon: const Icon(Icons.travel_explore_rounded),
                label: Text(minamiTr('Tìm trong kho phổ thông')),
                style: FilledButton.styleFrom(
                  backgroundColor: _brand,
                  foregroundColor: Colors.white,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildSearchBarRow() {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 8),
          child: TextField(
            controller: _search,
            onChanged: _onSearchChanged,
            textInputAction: TextInputAction.search,
            onSubmitted: (_) => _triggerSearch(),
            decoration: InputDecoration(
              hintText: minamiTr(
                'Nhập Kanji, Hiragana, Romaji hoặc nghĩa tiếng Việt...',
              ),
              prefixIcon: const Icon(Icons.search, color: _brand),
              suffixIcon: IconButton(
                tooltip: minamiTr('Xóa'),
                icon: const Icon(Icons.close),
                onPressed: () {
                  _generalSearchTimer?.cancel();
                  ++_generalSearchToken;
                  _search.clear();
                  syncDictionaryQueryToUrl('');
                  setState(() {
                    _view = 'Tất cả';
                    _generalResults = [];
                    _generalSearching = false;
                  });
                },
              ),
              filled: true,
              fillColor: Colors.white,
              hintStyle: const TextStyle(color: Colors.black54),
              contentPadding:
                  const EdgeInsets.symmetric(vertical: 16, horizontal: 14),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: BorderSide.none,
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 0, 14, 10),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final compact = constraints.maxWidth < 390;
              final generalBusy = _generalLoading || _generalSearching;
              final mainLoading = dictionarySearchButtonLoading(
                generalBusy: generalBusy,
                generalLevelSelected: _level == 'Phổ thông',
                hasVisibleResults: _results.isNotEmpty,
                hasQuery: _search.text.trim().isNotEmpty,
              );
              final searchButton = FilledButton.icon(
                onPressed: mainLoading ? null : _triggerSearch,
                icon: mainLoading
                    ? const SizedBox(
                        width: 17,
                        height: 17,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.search),
                label: Text(
                  minamiTr(mainLoading ? 'Đang tra cứu…' : 'Tra từ điển'),
                ),
                style: FilledButton.styleFrom(
                  minimumSize: const Size(0, 48),
                  backgroundColor: _brand,
                  foregroundColor: Colors.white,
                ),
              );
              final voiceButton = OutlinedButton.icon(
                onPressed: _openVoiceInterpreter,
                icon: const Icon(Icons.mic_rounded, size: 18),
                label: Text(minamiTr('Phiên dịch')),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(0, 48),
                  foregroundColor: _brand,
                ),
              );
              if (compact) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    searchButton,
                    const SizedBox(height: 8),
                    voiceButton,
                  ],
                );
              }
              return Row(
                children: [
                  Expanded(child: searchButton),
                  const SizedBox(width: 8),
                  voiceButton,
                ],
              );
            },
          ),
        ),
        if (!_generalLoaded &&
            !_generalLoading &&
            _level == 'Tất cả' &&
            _search.text.trim().isNotEmpty &&
            _results.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: OutlinedButton.icon(
              onPressed: _loadGeneralDictionary,
              icon: const Icon(Icons.travel_explore_rounded, size: 18),
              label: Text(minamiTr('Tìm thêm trong kho phổ thông')),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(0, 48),
                foregroundColor: _brand,
              ),
            ),
          ),
        if ((_generalLoading || _generalSearching) &&
            _level != 'Phổ thông' &&
            _results.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Row(
              children: [
                const SizedBox(
                  width: 12,
                  height: 12,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    minamiTr('Đang tải thêm kho từ điển phổ thông…'),
                    style: const TextStyle(
                      fontSize: 12,
                      color: Colors.black54,
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    // Rebuild immediately when the UI language changes.
    Localizations.localeOf(context);
    try {
      return _buildDictionary(context);
    } catch (error, stack) {
      debugPrint('MINAMI dictionary build error: $error\n$stack');
      return Scaffold(
        backgroundColor: const Color(0xFFFAF8F6),
        appBar: AppBar(
          leading: Navigator.canPop(context)
              ? IconButton(
                  tooltip: minamiTr('Quay lại'),
                  icon: const Icon(Icons.arrow_back),
                  onPressed: () => Navigator.of(context).maybePop(),
                )
              : null,
          title: MinamiAppBarTitle(minamiTr('Từ điển Nhật – Việt')),
          backgroundColor: _brand,
          foregroundColor: Colors.white,
        ),
        body: SafeArea(
          child: Column(
            children: [
              _buildSearchBarRow(),
              const Divider(height: 1),
              Expanded(
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          minamiTr(
                            'Không thể hiển thị từ điển. Vui lòng thử lại.',
                          ),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 12),
                        FilledButton(
                          onPressed: () => setState(() {}),
                          child: Text(minamiTr('Thử lại')),
                        ),
                        TextButton(
                          onPressed: () => Navigator.of(context).maybePop(),
                          child: Text(minamiTr('Quay lại')),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }
  }

  Widget _buildDictionary(BuildContext context) {
    final results = _results;
    final recent = <DictionaryRecord>[];
    if (_history.isNotEmpty) {
      final wanted = _history.take(8).toSet();
      final byId = <String, DictionaryRecord>{};
      for (final entry in widget.entries) {
        final id = _id(entry);
        if (wanted.contains(id)) byId[id] = entry;
      }
      byId.addAll(_generalHistoryRecords);
      recent.addAll(
        _history.take(8).map((id) => byId[id]).whereType<DictionaryRecord>(),
      );
    }

    return Scaffold(
      backgroundColor: const Color(0xFFFAF8F6),
      appBar: AppBar(
        leading: Navigator.canPop(context)
            ? IconButton(
                tooltip: minamiTr('Quay lại'),
                icon: const Icon(Icons.arrow_back),
                onPressed: () => Navigator.of(context).maybePop(),
              )
            : null,
        title: MinamiAppBarTitle(
          minamiTr('Từ điển Nhật – Việt'),
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        backgroundColor: _brand,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            tooltip: minamiTr('Chia sẻ link tra từ qua Facebook'),
            onPressed: _shareCurrentSearchToFacebook,
            icon: const Icon(Icons.share_outlined),
          ),
          IconButton(
            tooltip: minamiTr('Máy phiên dịch Việt ⇄ Nhật'),
            onPressed: _openVoiceInterpreter,
            icon: const Icon(Icons.interpreter_mode_rounded),
          ),
          IconButton(
            tooltip: minamiTr('Lịch sử tra cứu'),
            onPressed: () => setState(
              () => _view = _view == 'Lịch sử' ? 'Tất cả' : 'Lịch sử',
            ),
            icon: const Icon(Icons.history),
          ),
          IconButton(
            tooltip: minamiTr('Từ yêu thích'),
            onPressed: () => setState(
              () => _view = _view == 'Yêu thích' ? 'Tất cả' : 'Yêu thích',
            ),
            icon: const Icon(Icons.bookmark_outline),
          ),
          const MinamiLanguageSwitcher(compact: true),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            _buildSearchBarRow(),
          SizedBox(
            height: 42,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              children: _levels
                  .map(
                    (v) => Padding(
                      padding: const EdgeInsets.only(right: 7),
                      child: ChoiceChip(
                        label: Text(minamiTr(v)),
                        selected: _level == v,
                        onSelected: (_) => _selectLevel(v),
                      ),
                    ),
                  )
                  .toList(),
            ),
          ),
          if (_level == 'Phổ thông')
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 4),
              child: Row(
                children: [
                  if (_generalLoading) ...[
                    const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        minamiTr('Đang tải kho từ điển phổ thông…'),
                        style: const TextStyle(fontSize: 12),
                      ),
                    ),
                  ] else if (_generalError != null) ...[
                    const Icon(
                      Icons.cloud_off,
                      size: 17,
                      color: Colors.redAccent,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        minamiTrf(
                          '{detail} Kho JLPT N1–N5 vẫn tra cứu bình thường.',
                          {'detail': _generalError!},
                        ),
                        style: const TextStyle(fontSize: 11),
                      ),
                    ),
                    TextButton(
                      onPressed: _loadGeneralDictionary,
                      child: Text(minamiTr('Thử lại')),
                    ),
                  ] else if (!_generalLoaded) ...[
                    Expanded(
                      child: Text(
                        minamiTr('Kho từ điển Nhật–Việt phổ thông'),
                        style: const TextStyle(fontSize: 12),
                      ),
                    ),
                    TextButton(
                      onPressed: _loadGeneralDictionary,
                      child: Text(minamiTr('Tải dữ liệu')),
                    ),
                  ] else ...[
                    Expanded(
                      child: Text(
                        minamiTr(
                          'Dữ liệu Bunchaway · CC BY-SA 4.0 · Nhập từ khóa để tra',
                        ),
                        style: const TextStyle(fontSize: 11),
                      ),
                    ),
                    TextButton(
                      onPressed: _openSourceUrl,
                      child: Text(minamiTr('Nguồn')),
                    ),
                  ],
                ],
              ),
            ),
          if (_level != 'Phổ thông')
            SizedBox(
              height: 42,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                children: _types
                    .map(
                      (v) => Padding(
                        padding: const EdgeInsets.only(right: 7),
                        child: ChoiceChip(
                          label: Text(minamiTr(v)),
                          selected: _type == v,
                          onSelected: (_) => setState(() => _type = v),
                        ),
                      ),
                    )
                    .toList(),
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    _view == 'Yêu thích'
                        ? minamiTrf('TỪ ĐÃ LƯU ({count})', {
                            'count': _favorites.length,
                          })
                        : _view == 'Lịch sử'
                            ? minamiTr('TRA CỨU GẦN ĐÂY')
                            : _level == 'Phổ thông'
                                ? minamiTrf(
                                    'KẾT QUẢ PHỔ THÔNG ({count}{plus})',
                                    {
                                      'count': results.length,
                                      'plus':
                                          results.length == 100 ? '+' : '',
                                    },
                                  )
                                : minamiTrf('KẾT QUẢ JLPT ({count}{plus})', {
                                    'count': results.length,
                                    'plus': results.length == 300 ? '+' : '',
                                  }),
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: _brand,
                    ),
                  ),
                ),
                if (_view != 'Tất cả')
                  TextButton(
                    onPressed: () => setState(() => _view = 'Tất cả'),
                    child: Text(minamiTr('Xóa bộ lọc')),
                  ),
              ],
            ),
          ),
          Expanded(
            child: _view == 'Lịch sử'
                ? recent.isEmpty
                    ? Center(
                        child: Text(minamiTr('Chưa có lịch sử tra cứu.')),
                      )
                    : ListView(
                        padding: const EdgeInsets.fromLTRB(12, 0, 12, 16),
                        children: recent.map(_entryCard).toList(),
                      )
                : results.isEmpty
                    ? _buildEmptyState()
                    : ListView.builder(
                        padding: const EdgeInsets.fromLTRB(12, 0, 12, 16),
                        itemCount: results.length,
                        itemBuilder: (_, i) => _entryCard(results[i]),
                      ),
          ),
          if (_view == 'Tất cả' &&
              _search.text.trim().isEmpty &&
              recent.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 10),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  minamiTrf('Đã tra gần đây: {words}', {
                    'words': recent
                        .take(3)
                        .map((e) => _v(e, 'kanji'))
                        .join(' · '),
                  }),
                  style: const TextStyle(fontSize: 11, color: Colors.black45),
                ),
              ),
            ),
        ],
      ),
      ),
    );
  }
}
