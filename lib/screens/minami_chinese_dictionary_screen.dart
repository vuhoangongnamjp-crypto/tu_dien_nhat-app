import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';

import '../services/minami_translation_service.dart';
import '../services/minami_ui_copy.dart';
import '../tts_reader.dart';
import 'minami_voice_translate_screen.dart';
import '../widgets/minami_language_switcher.dart';
import '../widgets/minami_logo_mark.dart';

class MinamiChineseDictionaryScreen extends StatefulWidget {
  final String initialQuery;
  final http.Client? httpClient;

  const MinamiChineseDictionaryScreen({
    super.key,
    this.initialQuery = '',
    this.httpClient,
  });

  @visibleForTesting
  static void clearCacheForTesting() {
    _MinamiChineseDictionaryScreenState._cachedJsonl = null;
  }

  @override
  State<MinamiChineseDictionaryScreen> createState() =>
      _MinamiChineseDictionaryScreenState();
}

class _MinamiChineseDictionaryScreenState
    extends State<MinamiChineseDictionaryScreen> {
  static const _brand = Color(0xFF963D43);
  static const _dataUrl =
      'https://raw.githubusercontent.com/vuhoangongnamjp-crypto/tu_dien_nhat-app/feature/minami-dictionary-data-upload/assets/dictionaries/chinese/cedict_normalized.jsonl';
  static String? _cachedJsonl;
  Future<String>? _dataFuture;

  late final TextEditingController _search;
  Timer? _searchDebounce;
  bool _loading = false, _searching = false, _translating = false;
  bool _voiceWarning = false;
  int _searchToken = 0;
  // Vietnamese status template, localized at display time (with
  // _statusValues for {placeholders}) so switching language updates it.
  String _status =
      'Kho CC-CEDICT có khoảng 125.000 mục từ. Dữ liệu tải khi tra cứu lần đầu.';
  Map<String, Object?> _statusValues = const {};
  String? _error;
  String? _translationNotice;
  List<_ChineseEntry> _results = [];

  bool get _hasChinese => RegExp(r'[\u3400-\u9FFF]').hasMatch(_search.text);

  @override
  void initState() {
    super.initState();
    _search = TextEditingController(text: widget.initialQuery.trim());
    unawaited(TtsReader.checkVoiceAvailability().then((warning) {
      if (mounted && warning) setState(() => _voiceWarning = true);
    }));
    if (_search.text.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _runSearch();
      });
    }
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _searchToken++;
    _search.dispose();
    TtsReader.stop();
    super.dispose();
  }

  String _normalizePinyin(String input) {
    const tones = <String, String>{
      'ā': 'a', 'á': 'a', 'ǎ': 'a', 'à': 'a',
      'ē': 'e', 'é': 'e', 'ě': 'e', 'è': 'e',
      'ī': 'i', 'í': 'i', 'ǐ': 'i', 'ì': 'i',
      'ō': 'o', 'ó': 'o', 'ǒ': 'o', 'ò': 'o',
      'ū': 'u', 'ú': 'u', 'ǔ': 'u', 'ù': 'u',
      'ǖ': 'v', 'ǘ': 'v', 'ǚ': 'v', 'ǜ': 'v', 'ü': 'v',
    };
    var value = input.toLowerCase();
    tones.forEach((key, replacement) {
      value = value.replaceAll(key, replacement);
    });
    return value.replaceAll(RegExp(r'[1-5\s·\-]+'), '');
  }

  Future<String> _loadData() async {
    if (_cachedJsonl != null) return _cachedJsonl!;
    final pending = _dataFuture;
    if (pending != null) return pending;

    final request = _fetchData();
    _dataFuture = request;
    try {
      return await request;
    } finally {
      if (identical(_dataFuture, request)) _dataFuture = null;
    }
  }

  Future<String> _fetchData() async {
    if (mounted) {
      setState(() {
        _loading = true;
        _error = null;
        _status = 'Đang tải dữ liệu từ điển Trung – Việt lần đầu…';
        _statusValues = const {};
      });
    }
    final client = widget.httpClient ?? http.Client();
    final ownsClient = widget.httpClient == null;
    try {
      final response = await client
          .get(Uri.parse(_dataUrl))
          .timeout(const Duration(seconds: 60));
      if (response.statusCode != 200) {
        throw Exception(
          minamiTrf('Máy chủ dữ liệu trả về mã HTTP {code}.', {
            'code': response.statusCode,
          }),
        );
      }
      final decoded = utf8.decode(response.bodyBytes, allowMalformed: true);
      if (decoded.trim().isEmpty) {
        throw FormatException(minamiTr('Dữ liệu từ điển tải về trống.'));
      }
      _cachedJsonl = decoded;
      return decoded;
    } finally {
      if (ownsClient) client.close();
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<MinamiTranslationResult?> _translateSafe(
    String text,
    String from,
    String to,
  ) async {
    try {
      return await MinamiTranslationService.translate(
        text,
        from: from,
        to: to,
        client: widget.httpClient,
        timeout: const Duration(seconds: 12),
      );
    } catch (_) {
      return null;
    }
  }

  Future<List<_ChineseEntry>> _scanDataset(
    String raw,
    String query,
    int token,
  ) async {
    final lowerQuery = query.toLowerCase();
    final chineseQuery = RegExp(r'[\u3400-\u9FFF]').hasMatch(query);
    final normQuery = chineseQuery ? '' : _normalizePinyin(query);
    final exactMatches = <_ChineseEntry>[];
    final partialMatches = <_ChineseEntry>[];
    const maxResults = 40;
    var start = 0;
    var lineCount = 0;

    while (start < raw.length) {
      var end = raw.indexOf('\n', start);
      if (end == -1) end = raw.length;
      final line = raw.substring(start, end).trim();
      start = end + 1;

      if (line.isNotEmpty) {
        // Chinese input must match a headword, never a gloss, metadata,
        // or a tone-normalized JSON line. Keep exact matches ahead of
        // partial matches even when they occur later in the dataset.
        final lowerLine = line.toLowerCase();
        final hasPrecomputedPinyin =
            lowerLine.contains('"pinyinplain"') ||
            lowerLine.contains('"pinyin_plain"');
        final candidate = lowerLine.contains(lowerQuery) ||
            (!chineseQuery &&
                normQuery.length >= 2 &&
                (lowerLine.contains(normQuery) ||
                    (!hasPrecomputedPinyin &&
                        _normalizePinyin(lowerLine).contains(normQuery))));
        if (candidate) {
          try {
            final decoded = jsonDecode(line);
            if (decoded is Map<String, dynamic>) {
              final entry = _ChineseEntry.fromJson(decoded);
              final headwordExact = entry.simplified == query ||
                  entry.traditional == query;
              final headwordPartial = entry.simplified.contains(query) ||
                  entry.traditional.contains(query);
              final pinyinExact = normQuery.isNotEmpty &&
                  entry.pinyinPlain == normQuery;
              final pinyinPartial = normQuery.length >= 2 &&
                  entry.pinyinPlain.contains(normQuery);
              final meaningMatch = !chineseQuery &&
                  (entry.meaningVi.toLowerCase().contains(lowerQuery) ||
                   entry.english.toLowerCase().contains(lowerQuery) ||
                   entry.glosses.any((g) => g.toLowerCase().contains(lowerQuery)));
              if (headwordExact || pinyinExact) {
                if (exactMatches.length < maxResults) exactMatches.add(entry);
              } else if ((headwordPartial ||
                  (!chineseQuery && (pinyinPartial || meaningMatch))) &&
                  partialMatches.length < maxResults) {
                partialMatches.add(entry);
              }
              if (exactMatches.length >= maxResults) break;
            }
          } catch (_) {}
        }
      }
      lineCount++;
      if (lineCount % 2000 == 0) {
        await Future<void>.delayed(Duration.zero);
        if (!mounted || token != _searchToken) return [];
      }
    }
    return [...exactMatches, ...partialMatches.take(maxResults - exactMatches.length)];
  }

  void _onSearchChanged(String value) {
    _searchDebounce?.cancel();
    ++_searchToken;
    if (value.trim().isEmpty) {
      setState(() {
        _results = [];
        _searching = false;
        _translating = false;
        _error = null;
        _translationNotice = null;
        _status = 'Tra cứu chữ giản thể, phồn thể, Pinyin hoặc nghĩa tiếng Việt.';
        _statusValues = const {};
      });
      return;
    }
    setState(() {
      _searching = false;
      _translating = false;
      _error = null;
      _translationNotice = null;
      _status = 'Đang tìm kiếm…';
      _statusValues = const {};
    });
    _searchDebounce = Timer(const Duration(milliseconds: 60), () {
      _runSearch(unfocus: false);
    });
  }

  Future<void> _runSearch({bool unfocus = true}) async {
    _searchDebounce?.cancel();
    if (unfocus) FocusScope.of(context).unfocus();
    final query = _search.text.trim();
    if (query.isEmpty) {
      setState(() {
        _error = null;
        _translationNotice = null;
        _status =
            'Vui lòng nhập chữ Hán, Pinyin hoặc nghĩa tiếng Việt trước khi tra.';
        _statusValues = const {};
      });
      return;
    }
    // Newer input supersedes an in-flight lookup; shared data loading avoids
    // downloading the large dictionary more than once.
    final token = ++_searchToken;
    setState(() {
      _searching = true;
      _translating = false;
      _results = [];
      _error = null;
      _translationNotice = null;
      _status = 'Đang tìm kiếm…';
      _statusValues = const {};
    });
    try {
      final raw = await _loadData();
      if (!mounted || token != _searchToken) return;
      final chinese = _hasChinese;

      var found = await _scanDataset(raw, query, token);
      if (!mounted || token != _searchToken) return;

      String? notice;
      // Vietnamese queries are translated only if literal lookup has no matches.
      if (found.isEmpty && !chinese) {
        final translated = await _translateSafe(query, 'vi', 'en');
        if (!mounted || token != _searchToken) return;
        final translatedQuery = translated?.text.trim() ?? '';
        if (translatedQuery.isNotEmpty &&
            translatedQuery.toLowerCase() != query.toLowerCase()) {
          found = await _scanDataset(raw, translatedQuery, token);
          if (!mounted || token != _searchToken) return;
          if (translated?.usedFallback == true) {
            notice = 'Đã dùng dịch dự phòng để mở rộng tìm kiếm tiếng Việt.';
          }
        } else if (translated == null) {
          notice =
              'Không thể dịch từ khóa tiếng Việt sang tiếng Anh tự động (có thể do giới hạn 429/CORS/mạng). Hãy thử chữ Hán hoặc Pinyin.';
        }
      }

      if (!mounted || token != _searchToken) return;
      setState(() {
        _results = found;
        _translationNotice = notice;
        _status = found.isEmpty
            ? 'Chưa tìm thấy. Thử chữ giản thể, phồn thể, Pinyin (vd: ni hao) hoặc nghĩa tiếng Việt khác.'
            : 'Tìm thấy {count}{plus} kết quả.';
        _statusValues = found.isEmpty
            ? const {}
            : {
                'count': found.length,
                'plus': found.length == 40 ? '+' : '',
              };
      });

      if (found.isNotEmpty) {
        setState(() => _translating = true);
        var failedGlossCount = 0;
        final targets = found.take(12).toList();
        final translated = await Future.wait(
          targets.map((entry) async {
            if (entry.meaningVi.isNotEmpty) return entry.meaningVi;
            final gloss =
                entry.glosses.isEmpty ? entry.english : entry.glosses.join('; ');
            if (gloss.trim().isEmpty) return '';
            final res = await _translateSafe(gloss, 'en', 'vi');
            if (res == null || res.text.isEmpty) {
              failedGlossCount++;
              return '';
            }
            return res.text;
          }),
        );
        if (!mounted || token != _searchToken) return;
        for (var i = 0; i < translated.length; i++) {
          if (translated[i].isNotEmpty) {
            found[i].meaningVi = translated[i];
          }
        }
        if (failedGlossCount > 0) {
          notice =
              'Dịch tự động tiếng Việt tạm thời gián đoạn (HTTP 429/CORS/mạng). Nghĩa gốc tiếng Anh CC-CEDICT vẫn hiển thị đầy đủ.';
        }
      }

      if (mounted && token == _searchToken) {
        setState(() {
          _translationNotice = notice;
          _translating = false;
          _searching = false;
        });
      }
    } catch (error) {
      if (!mounted || token != _searchToken) return;
      setState(() {
        _error = MinamiTranslationService.describeNetworkError(
          error,
          targetName: minamiTr('kho từ điển Trung – Việt'),
        );
        _status = 'Bạn có thể thử lại.';
        _statusValues = const {};
        _searching = false;
        _loading = false;
        _translating = false;
      });
    }
  }

  void _clearSearch() {
    _searchDebounce?.cancel();
    _searchToken++;
    _search.clear();
    setState(() {
      _results = [];
      _error = null;
      _translationNotice = null;
      _loading = false;
      _searching = false;
      _translating = false;
      _status = 'Nhập từ khóa để tra cứu.';
      _statusValues = const {};
    });
  }

  void _openVoiceInterpreter() {
    TtsReader.stop();
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => const MinamiVoiceTranslateScreen(
          initialPair: VoiceInterpreterPair.viZh,
        ),
      ),
    );
  }

  Future<void> _speakBilingual(_ChineseEntry entry) async {
    final chinese = entry.simplified.isNotEmpty
        ? entry.simplified
        : entry.traditional;
    if (chinese.isEmpty || entry.meaningVi.trim().isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              minamiTr('Mục từ này chưa có nghĩa tiếng Việt để đọc song ngữ.'),
            ),
          ),
        );
      }
      return;
    }
    await TtsReader.speakChineseVietnamese(
      chineseText: chinese,
      vietnameseText: entry.meaningVi,
      keyId: 'minami_chinese_bilingual_${entry.simplified}_${entry.traditional}',
    );
    if (mounted) {
      setState(() => _voiceWarning = TtsReader.hasVoiceWarning);
    }
  }

  void _openEntry(_ChineseEntry entry) {
    TtsReader.stop();
    final fallbackGloss =
        entry.glosses.isEmpty ? entry.english : entry.glosses.join('; ');
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFFFAF8F6),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (context) {
        // Rebuild the sheet when the UI language changes.
        Localizations.localeOf(context);
        return Padding(
        padding: const EdgeInsets.fromLTRB(22, 24, 22, 32),
        child: SafeArea(
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  entry.simplified.isNotEmpty
                      ? entry.simplified
                      : entry.traditional,
                  style: const TextStyle(
                    fontSize: 38,
                    fontWeight: FontWeight.bold,
                    color: _brand,
                  ),
                ),
                if (entry.traditional.isNotEmpty &&
                    entry.traditional != entry.simplified)
                  Text(
                    minamiTrf('Phồn thể: {traditional}', {
                      'traditional': entry.traditional,
                    }),
                    style: const TextStyle(fontSize: 18),
                  ),
                const SizedBox(height: 8),
                Text(
                  minamiTrf('Pinyin: {pinyin}', {'pinyin': entry.pinyin}),
                  style: const TextStyle(fontSize: 16, color: Colors.black54),
                ),
                const Divider(height: 26),
                Text(
                  minamiTr('Nghĩa tiếng Việt (dịch tự động)'),
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 6),
                Text(
                  entry.meaningVi.isEmpty
                      ? minamiTr(
                          'Chưa có bản dịch tiếng Việt tự động. Bạn có thể tham khảo nghĩa gốc tiếng Anh bên dưới hoặc thử lại sau.',
                        )
                      : entry.meaningVi,
                  style: const TextStyle(fontSize: 18, height: 1.5),
                ),
                if (fallbackGloss.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Text(
                    minamiTr('Nghĩa gốc tiếng Anh (CC-CEDICT)'),
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: Colors.black54,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    fallbackGloss,
                    style: const TextStyle(fontSize: 14, color: Colors.black87),
                  ),
                ],
                const SizedBox(height: 18),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    OutlinedButton.icon(
                      onPressed: () => TtsReader.speakChinese(
                        entry.simplified.isNotEmpty
                            ? entry.simplified
                            : entry.traditional,
                        keyId: 'minami_chinese_detail',
                      ),
                      icon: const Icon(Icons.volume_up),
                      label: Text(minamiTr('Nghe tiếng Trung')),
                    ),
                    OutlinedButton.icon(
                      onPressed: entry.meaningVi.isEmpty
                          ? null
                          : () => TtsReader.speakVietnamese(
                                entry.meaningVi,
                                keyId: 'minami_chinese_vi_detail',
                              ),
                      icon: const Icon(Icons.record_voice_over),
                      label: Text(minamiTr('Nghe tiếng Việt')),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  minamiTr(
                    'Nguồn: CC-CEDICT / MDBG · CC BY-SA 4.0. Nghĩa tiếng Việt được dịch tự động, chưa phải bản biên tập.',
                  ),
                  style: const TextStyle(fontSize: 11, color: Colors.black54),
                ),
              ],
            ),
          ),
        ),
        );
      },
    ).whenComplete(TtsReader.stop);
  }

  Widget _buildSearchControls() {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 8),
          child: TextField(
            controller: _search,
            onChanged: _onSearchChanged,
            textInputAction: TextInputAction.search,
            onSubmitted: (_) => _runSearch(),
            decoration: InputDecoration(
              hintText: minamiTr('Nhập chữ Hán, Pinyin hoặc nghĩa tiếng Việt…'),
              prefixIcon: const Icon(Icons.search, color: _brand),
              suffixIcon: IconButton(
                tooltip: minamiTr('Xóa'),
                onPressed: _clearSearch,
                icon: const Icon(Icons.close),
              ),
              filled: true,
              fillColor: Colors.white,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(15),
                borderSide: BorderSide.none,
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final compact = constraints.maxWidth < 390;
              final searchButton = FilledButton.icon(
                onPressed: _loading ? null : _runSearch,
                icon: _loading || _searching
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
                  minamiTr(
                    _loading || _searching ? 'Đang tra cứu…' : 'Tra từ điển',
                  ),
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
                  foregroundColor: const Color(0xFF1E5A78),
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
      ],
    );
  }

  Widget _buildFallbackScaffold(BuildContext context, String message) {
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
        title: MinamiAppBarTitle(minamiTr('Từ điển Trung – Việt')),
        backgroundColor: _brand,
        foregroundColor: Colors.white,
      ),
      body: SafeArea(
        child: Column(
          children: [
            _buildSearchControls(),
            const Divider(height: 1),
            Expanded(
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.error_outline,
                          size: 40, color: _brand),
                      const SizedBox(height: 10),
                      Text(message, textAlign: TextAlign.center),
                      const SizedBox(height: 12),
                      FilledButton.icon(
                        onPressed: () => setState(() => _error = null),
                        icon: const Icon(Icons.refresh),
                        label: Text(minamiTr('Thử lại')),
                        style: FilledButton.styleFrom(
                          backgroundColor: _brand,
                          foregroundColor: Colors.white,
                        ),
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

  @override
  Widget build(BuildContext context) {
    // Rebuild immediately when the UI language changes.
    Localizations.localeOf(context);
    try {
      return _buildDictionary(context);
    } catch (error, stack) {
      debugPrint('MINAMI Chinese dictionary build error: $error\n$stack');
      return _buildFallbackScaffold(
        context,
        minamiTr(
          'Không thể hiển thị từ điển Trung – Việt lúc này. Bạn vẫn có thể thử lại hoặc quay lại.',
        ),
      );
    }
  }

  Widget _buildDictionary(BuildContext context) => Scaffold(
        backgroundColor: const Color(0xFFFAF8F6),
        appBar: AppBar(
          leading: Navigator.canPop(context)
              ? IconButton(
                  tooltip: minamiTr('Quay lại'),
                  icon: const Icon(Icons.arrow_back),
                  onPressed: () => Navigator.of(context).maybePop(),
                )
              : null,
          title: MinamiAppBarTitle(minamiTr('Từ điển Trung – Việt')),
          backgroundColor: _brand,
          foregroundColor: Colors.white,
          actions: [
            IconButton(
              tooltip: minamiTr('Máy phiên dịch Việt ⇄ Trung'),
              icon: const Icon(Icons.interpreter_mode_rounded),
              onPressed: _openVoiceInterpreter,
            ),
            const MinamiLanguageSwitcher(compact: true),
          ],
        ),
        body: SafeArea(
          child: Column(
            children: [
              _buildSearchControls(),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 6, 16, 4),
                child: Row(
                  children: [
                    const Icon(Icons.info_outline, size: 16, color: _brand),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        _translating
                            ? minamiTr('Đang dịch nghĩa sang tiếng Việt…')
                            : minamiTrf(_status, _statusValues),
                        style: const TextStyle(
                            fontSize: 12, color: Colors.black54),
                      ),
                    ),
                  ],
                ),
              ),
              if (_voiceWarning)
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 0, 14, 6),
                  child: Text(
                    minamiTr(
                      'Thiết bị có thể thiếu giọng Trung hoặc Việt. MINAMI vẫn giữ nguyên Hán tự, Pinyin và nghĩa để bạn tra cứu.',
                    ),
                    style: const TextStyle(
                      fontSize: 11,
                      color: Colors.black54,
                    ),
                  ),
                ),
              if (_translationNotice != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 0, 14, 6),
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFF4E5),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: const Color(0xFFF5D0A9)),
                    ),
                    child: Text(
                      minamiTr(_translationNotice!),
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: Color(0xFF7C2D12),
                      ),
                    ),
                  ),
                ),
              const Divider(height: 1),
              Expanded(
                child: _results.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: _loading || _searching
                              ? Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const CircularProgressIndicator(),
                                    const SizedBox(height: 12),
                                    Text(
                                      minamiTr(
                                        'Đang tải / tra cứu dữ liệu CC-CEDICT…',
                                      ),
                                      textAlign: TextAlign.center,
                                    ),
                                  ],
                                )
                              : _error != null
                                  ? Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        const Icon(
                                          Icons.cloud_off,
                                          size: 36,
                                          color: Colors.redAccent,
                                        ),
                                        const SizedBox(height: 10),
                                        Text(
                                          _error!,
                                          textAlign: TextAlign.center,
                                          style: const TextStyle(
                                              color: Colors.red),
                                        ),
                                        const SizedBox(height: 12),
                                        FilledButton.icon(
                                          onPressed: _runSearch,
                                          icon: const Icon(Icons.refresh),
                                          label: Text(minamiTr('Thử lại')),
                                          style: FilledButton.styleFrom(
                                            backgroundColor: _brand,
                                            foregroundColor: Colors.white,
                                          ),
                                        ),
                                      ],
                                    )
                                  : Text(
                                      minamiTr(
                                        'Tra cứu chữ giản thể, phồn thể, Pinyin (vd: ni hao) hoặc nghĩa tiếng Việt.',
                                      ),
                                      textAlign: TextAlign.center,
                                      style: const TextStyle(
                                        color: Colors.black54,
                                      ),
                                    ),
                        ),
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.all(12),
                        itemCount: _results.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 8),
                        itemBuilder: (context, index) {
                          final entry = _results[index];
                          final fallbackGloss = entry.glosses.isEmpty
                              ? entry.english
                              : entry.glosses.join('; ');
                          return Card(
                            margin: EdgeInsets.zero,
                            color: Colors.white,
                            elevation: 0,
                            child: ListTile(
                              onTap: () => _openEntry(entry),
                              title: Text(
                                entry.simplified.isNotEmpty
                                    ? entry.simplified
                                    : entry.traditional,
                                style: const TextStyle(
                                  fontSize: 22,
                                  fontWeight: FontWeight.bold,
                                  color: _brand,
                                ),
                              ),
                              subtitle: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  if (entry.traditional.isNotEmpty &&
                                      entry.traditional != entry.simplified)
                                    Text(
                                      minamiTrf('Phồn thể: {traditional}', {
                                        'traditional': entry.traditional,
                                      }),
                                    ),
                                  Text(
                                    minamiTrf('Pinyin: {pinyin}', {
                                      'pinyin': entry.pinyin,
                                    }),
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    entry.meaningVi.isNotEmpty
                                        ? entry.meaningVi
                                        : (fallbackGloss.isNotEmpty
                                            ? minamiTrf('EN: {gloss}', {
                                                'gloss': fallbackGloss,
                                              })
                                            : minamiTr(
                                                'Chưa có nghĩa tiếng Việt',
                                              )),
                                    maxLines: 3,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  Text(
                                    minamiTr(
                                      entry.meaningVi.isNotEmpty
                                          ? 'Dịch tự động'
                                          : 'Nghĩa gốc tiếng Anh (CC-CEDICT)',
                                    ),
                                    style: const TextStyle(
                                      fontSize: 10,
                                      color: Colors.black45,
                                    ),
                                  ),
                                  Align(
                                    alignment: Alignment.centerLeft,
                                    child: TextButton.icon(
                                      onPressed: entry.meaningVi.trim().isEmpty
                                          ? null
                                          : () => _speakBilingual(entry),
                                      icon: const Icon(
                                        Icons.record_voice_over_rounded,
                                        size: 17,
                                      ),
                                      label: Text(minamiTr('Đọc song ngữ')),
                                    ),
                                  ),
                                ],
                              ),
                              trailing: const Icon(Icons.chevron_right),
                            ),
                          );
                        },
                      ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 8, 14, 12),
                child: Text(
                  minamiTr(
                    'Dữ liệu CC-CEDICT / MDBG · CC BY-SA 4.0 (tải từ nhánh data riêng). Nghĩa tiếng Việt hiện được dịch tự động; cần biên tập để đạt độ chính xác cao.',
                  ),
                  style: const TextStyle(fontSize: 10, color: Colors.black54),
                  textAlign: TextAlign.center,
                ),
              ),
            ],
          ),
        ),
      );
}

String _normalizePinyinValue(String input) {
  const tones = <String, String>{
    'ā': 'a', 'á': 'a', 'ǎ': 'a', 'à': 'a',
    'ē': 'e', 'é': 'e', 'ě': 'e', 'è': 'e',
    'ī': 'i', 'í': 'i', 'ǐ': 'i', 'ì': 'i',
    'ō': 'o', 'ó': 'o', 'ǒ': 'o', 'ò': 'o',
    'ū': 'u', 'ú': 'u', 'ǔ': 'u', 'ù': 'u',
    'ǖ': 'v', 'ǘ': 'v', 'ǚ': 'v', 'ǜ': 'v', 'ü': 'v',
  };
  var value = input.toLowerCase();
  tones.forEach((key, replacement) {
    value = value.replaceAll(key, replacement);
  });
  return value.replaceAll(RegExp(r'[1-5\s·\-]+'), '');
}

String _formatPinyinValue(String raw) {
  const marks = <String, List<String>>{
    'a': ['ā', 'á', 'ǎ', 'à'],
    'e': ['ē', 'é', 'ě', 'è'],
    'i': ['ī', 'í', 'ǐ', 'ì'],
    'o': ['ō', 'ó', 'ǒ', 'ò'],
    'u': ['ū', 'ú', 'ǔ', 'ù'],
    'ü': ['ǖ', 'ǘ', 'ǚ', 'ǜ'],
  };
  return raw.trim().split(RegExp(r'\s+')).map((syllable) {
    final match = RegExp(r'^(.*?)([1-5])$').firstMatch(syllable);
    if (match == null) return syllable;
    var base = match.group(1)!;
    final tone = int.parse(match.group(2)!);
    if (tone < 1 || tone > 4) return base;
    final lower = base.toLowerCase();
    var vowel = '';
    if (lower.contains('a')) {
      vowel = 'a';
    } else if (lower.contains('e')) {
      vowel = 'e';
    } else if (lower.contains('ou')) {
      vowel = 'o';
    } else {
      var lastIndex = -1;
      for (final candidate in ['a', 'e', 'i', 'o', 'u', 'ü']) {
        final candidateIndex = lower.lastIndexOf(candidate);
        if (candidateIndex > lastIndex) {
          lastIndex = candidateIndex;
          vowel = candidate;
        }
      }
    }
    if (vowel.isEmpty) return base;
    final index = lower.lastIndexOf(vowel);
    if (index < 0) return base;
    return base.replaceRange(index, index + vowel.length, marks[vowel]![tone - 1]);
  }).join(' ');
}

class _ChineseEntry {
  _ChineseEntry({
    required this.traditional,
    required this.simplified,
    required this.pinyin,
    required this.pinyinPlain,
    required this.english,
    required this.glosses,
    this.meaningVi = '',
  });

  final String traditional, simplified, pinyin, pinyinPlain, english;
  final List<String> glosses;
  String meaningVi;

  factory _ChineseEntry.fromJson(Map<String, dynamic> json) {
    final glosses = (json['glosses_en'] as List<dynamic>? ?? const [])
        .map((v) => v.toString())
        .toList();
    final rawPinyin = (json['pinyin_display'] ??
            json['pinyin_tone'] ?? json['pinyin'] ?? '')
        .toString();
    final displayPinyin = _formatPinyinValue(rawPinyin);
    final suppliedPlain = (json['pinyinPlain'] ?? json['pinyin_plain'] ?? '')
        .toString();
    return _ChineseEntry(
      traditional: (json['traditional'] ?? '').toString(),
      simplified: (json['simplified'] ?? '').toString(),
      pinyin: displayPinyin,
      pinyinPlain: suppliedPlain.isNotEmpty
          ? _normalizePinyinValue(suppliedPlain)
          : _normalizePinyinValue(displayPinyin),
      english: (json['meaning_en_raw'] ?? '').toString(),
      glosses: glosses,
      meaningVi: ((json['meaning_vi'] as List<dynamic>?) ?? const [])
          .map((v) => v.toString())
          .join('; '),
    );
  }
}
