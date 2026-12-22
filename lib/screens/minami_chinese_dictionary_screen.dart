import 'dart:async';
import 'dart:convert';
import 'package:material_ui/material_ui.dart';
import 'package:http/http.dart' as http;
import '../tts_reader.dart';

class MinamiChineseDictionaryScreen extends StatefulWidget {
  final String initialQuery;

  const MinamiChineseDictionaryScreen({
    super.key,
    this.initialQuery = '',
  });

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
  static final Map<String, String> _translationCache = {};
  Future<String>? _dataFuture;

  late final TextEditingController _search;
  Timer? _searchDebounce;
  bool _loading = false, _searching = false, _translating = false;
  int _searchToken = 0;
  String _status =
      'Kho CC-CEDICT có khoảng 125.000 mục từ. Dữ liệu tải khi tra cứu lần đầu.';
  String? _error;
  List<_ChineseEntry> _results = [];

  bool get _hasChinese => RegExp(r'[\u3400-\u9FFF]').hasMatch(_search.text);

  @override
  void initState() {
    super.initState();
    _search = TextEditingController(text: widget.initialQuery.trim());
    if (_search.text.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _runSearch();
      });
    }
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _search.dispose();
    TtsReader.stop();
    super.dispose();
  }

  Future<String> _loadData() async {
    if (_cachedJsonl != null) return _cachedJsonl!;

    // Share the first network request between overlapping searches. This
    // prevents rapid typing from downloading the 52 MB dictionary repeatedly.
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
        _status = 'Đang tải dữ liệu từ điển lần đầu…';
      });
    }
    try {
      final response = await http
          .get(Uri.parse(_dataUrl))
          .timeout(const Duration(seconds: 60));
      if (response.statusCode != 200) {
        throw Exception('Máy chủ trả về mã ${response.statusCode}.');
      }
      final decoded = utf8.decode(response.bodyBytes, allowMalformed: true);
      if (decoded.trim().isEmpty) {
        throw const FormatException('Dữ liệu tải về trống.');
      }
      _cachedJsonl = decoded;
      return decoded;
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<String> _translate(String text, String from, String to) async {
    final value = text.trim();
    if (value.isEmpty) return '';
    final key = '$from>$to:$value';
    if (_translationCache.containsKey(key)) return _translationCache[key]!;
    try {
      final uri = Uri.https('translate.googleapis.com', '/translate_a/single', {
        'client': 'gtx',
        'sl': from,
        'tl': to,
        'dt': 't',
        'q': value,
      });
      final response = await http.get(uri).timeout(const Duration(seconds: 12));
      if (response.statusCode == 200) {
        final decoded = jsonDecode(response.body) as List<dynamic>;
        final segments = decoded.first as List<dynamic>;
        final translated = segments
            .whereType<List<dynamic>>()
            .map((part) => part.isNotEmpty ? part.first.toString() : '')
            .join()
            .trim();
        if (translated.isNotEmpty) {
          _translationCache[key] = translated;
          return translated;
        }
      }
    } catch (_) {}
    return from == 'en' && to == 'vi' ? '' : value;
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
        _status = 'Tra cứu chữ giản thể, phồn thể, Pinyin hoặc nghĩa tiếng Việt.';
      });
      return;
    }
    setState(() {
      _searching = false;
      _translating = false;
      _error = null;
      _status = 'Đang tìm kiếm…';
    });
    _searchDebounce = Timer(const Duration(milliseconds: 400), () {
      _runSearch(unfocus: false);
    });
  }

  Future<void> _runSearch({bool unfocus = true}) async {
    if (unfocus) FocusScope.of(context).unfocus();
    final query = _search.text.trim();
    if (query.isEmpty) {
      setState(() {
        _error = null;
        _status = 'Vui lòng nhập chữ Hán, Pinyin hoặc nghĩa tiếng Việt trước khi tra.';
      });
      return;
    }
    // A newer query supersedes the previous one. Do not reject it just
    // because an older search is still awaiting the shared data request.
    final token = ++_searchToken;
    setState(() {
      _searching = true;
      _translating = false;
      _results = [];
      _error = null;
      _status = 'Đang tìm kiếm…';
    });
    try {
      final raw = await _loadData();
      if (!mounted || token != _searchToken) return;
      final chinese = _hasChinese;

      Future<List<_ChineseEntry>> scan(String needle) async {
        final found = <_ChineseEntry>[];
        final lines = const LineSplitter().convert(raw);
        for (var i = 0; i < lines.length; i++) {
          final line = lines[i];
          if (line.isNotEmpty && line.toLowerCase().contains(needle)) {
            try {
              final entry = _ChineseEntry.fromJson(
                jsonDecode(line) as Map<String, dynamic>,
              );
              if (entry.simplified.isNotEmpty || entry.traditional.isNotEmpty) {
                found.add(entry);
              }
              if (found.length >= 40) break;
            } catch (_) {}
          }
          if (i % 8000 == 0 && i > 0) {
            await Future<void>.delayed(Duration.zero);
            if (!mounted || token != _searchToken) return [];
          }
        }
        return found;
      }

      var found = await scan(query.toLowerCase());
      if (!mounted || token != _searchToken) return;

      // Vietnamese queries are translated only if the literal lookup (including
      // Pinyin and English glosses) has no matches.
      if (found.isEmpty && !chinese) {
        final translatedQuery =
            (await _translate(query, 'vi', 'en')).toLowerCase();
        if (!mounted || token != _searchToken) return;
        if (translatedQuery.isNotEmpty &&
            translatedQuery != query.toLowerCase()) {
          found = await scan(translatedQuery);
        }
      }
      if (!mounted || token != _searchToken) return;
      setState(() {
        _results = found;
        _status = found.isEmpty
            ? 'Chưa tìm thấy. Thử chữ giản thể, phồn thể, Pinyin hoặc nghĩa tiếng Việt khác.'
            : 'Tìm thấy ${found.length}${found.length == 40 ? '+' : ''} kết quả.';
      });
      if (found.isNotEmpty) {
        setState(() => _translating = true);
        final translated = await Future.wait(
          found.take(12).map((entry) {
            if (entry.meaningVi.isNotEmpty) return Future.value(entry.meaningVi);
            final gloss =
                entry.glosses.isEmpty ? entry.english : entry.glosses.join('; ');
            return _translate(gloss, 'en', 'vi');
          }),
        );
        if (!mounted || token != _searchToken) return;
        for (var i = 0; i < translated.length; i++) {
          found[i].meaningVi = translated[i];
        }
      }
      if (mounted && token == _searchToken) {
        setState(() {
          _translating = false;
          _searching = false;
        });
      }
    } on TimeoutException {
      if (!mounted || token != _searchToken) return;
      setState(() {
        _error =
            'Tải dữ liệu từ điển quá thời gian chờ. Vui lòng kiểm tra mạng và thử lại.';
        _status = 'Bạn có thể thử lại.';
        _searching = false;
        _loading = false;
        _translating = false;
      });
    } catch (_) {
      if (!mounted || token != _searchToken) return;
      setState(() {
        _error =
            'Không tải được kho từ điển Trung – Việt (có thể do mạng hoặc nguồn dữ liệu chưa sẵn sàng). Vui lòng thử lại sau.';
        _status = 'Bạn có thể thử lại.';
        _searching = false;
        _loading = false;
        _translating = false;
      });
    }
  }

  void _clearSearch() {
    _searchToken++;
    _search.clear();
    setState(() {
      _results = [];
      _error = null;
      _loading = false;
      _searching = false;
      _translating = false;
      _status = 'Nhập từ khóa để tra cứu.';
    });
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
      builder: (context) => Padding(
        padding: const EdgeInsets.fromLTRB(22, 24, 22, 32),
        child: SafeArea(
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  entry.simplified,
                  style: const TextStyle(
                    fontSize: 38,
                    fontWeight: FontWeight.bold,
                    color: _brand,
                  ),
                ),
                if (entry.traditional != entry.simplified)
                  Text(
                    'Phồn thể: ${entry.traditional}',
                    style: const TextStyle(fontSize: 18),
                  ),
                const SizedBox(height: 8),
                Text(
                  'Pinyin: ${entry.pinyin}',
                  style: const TextStyle(fontSize: 16, color: Colors.black54),
                ),
                const Divider(height: 26),
                const Text(
                  'Nghĩa tiếng Việt (dịch tự động)',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 6),
                Text(
                  entry.meaningVi.isEmpty
                      ? 'Chưa có bản dịch tiếng Việt tự động. Bạn có thể thử lại sau.'
                      : entry.meaningVi,
                  style: const TextStyle(fontSize: 18, height: 1.5),
                ),
                if (fallbackGloss.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  const Text(
                    'Nghĩa gốc tiếng Anh (CC-CEDICT)',
                    style: TextStyle(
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
                        entry.simplified,
                        keyId: 'minami_chinese_detail',
                      ),
                      icon: const Icon(Icons.volume_up),
                      label: const Text('Nghe tiếng Trung'),
                    ),
                    OutlinedButton.icon(
                      onPressed: entry.meaningVi.isEmpty
                          ? null
                          : () => TtsReader.speakVietnamese(
                                entry.meaningVi,
                                keyId: 'minami_chinese_vi_detail',
                              ),
                      icon: const Icon(Icons.record_voice_over),
                      label: const Text('Nghe tiếng Việt'),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                const Text(
                  'Nguồn: CC-CEDICT / MDBG · CC BY-SA 4.0. Nghĩa tiếng Việt được dịch tự động, chưa phải bản biên tập.',
                  style: TextStyle(fontSize: 11, color: Colors.black54),
                ),
              ],
            ),
          ),
        ),
      ),
    ).whenComplete(TtsReader.stop);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: const Color(0xFFFAF8F6),
        appBar: AppBar(
          title: const Text('Từ điển Trung – Việt'),
          backgroundColor: _brand,
          foregroundColor: Colors.white,
        ),
        body: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 16, 14, 8),
              child: TextField(
                controller: _search,
                onChanged: _onSearchChanged,
                textInputAction: TextInputAction.search,
                onSubmitted: (_) => _runSearch(),
                decoration: InputDecoration(
                  hintText: 'Nhập chữ Hán, Pinyin hoặc nghĩa tiếng Việt…',
                  prefixIcon: const Icon(Icons.search, color: _brand),
                  suffixIcon: IconButton(
                    tooltip: 'Xóa',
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
            const SizedBox(height: 4),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 8),
              child: Row(
                children: [
                  const Icon(Icons.info_outline, size: 16, color: _brand),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      _translating ? 'Đang dịch nghĩa sang tiếng Việt…' : _status,
                      style:
                          const TextStyle(fontSize: 12, color: Colors.black54),
                    ),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: _results.isEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: _error != null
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
                                    style: const TextStyle(color: Colors.red),
                                  ),
                                  const SizedBox(height: 12),
                                  FilledButton.icon(
                                    onPressed: _runSearch,
                                    icon: const Icon(Icons.refresh),
                                    label: const Text('Thử lại'),
                                    style: FilledButton.styleFrom(
                                      backgroundColor: _brand,
                                      foregroundColor: Colors.white,
                                    ),
                                  ),
                                ],
                              )
                            : const Text(
                                'Tra cứu chữ giản thể, phồn thể, Pinyin hoặc nghĩa tiếng Việt.',
                                textAlign: TextAlign.center,
                                style: TextStyle(color: Colors.black54),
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
                              entry.simplified,
                              style: const TextStyle(
                                fontSize: 22,
                                fontWeight: FontWeight.bold,
                                color: _brand,
                              ),
                            ),
                            subtitle: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                if (entry.traditional != entry.simplified)
                                  Text('Phồn thể: ${entry.traditional}'),
                                Text('Pinyin: ${entry.pinyin}'),
                                const SizedBox(height: 3),
                                Text(
                                  entry.meaningVi.isNotEmpty
                                      ? entry.meaningVi
                                      : (fallbackGloss.isNotEmpty
                                          ? 'EN: $fallbackGloss'
                                          : 'Chưa có nghĩa tiếng Việt'),
                                  maxLines: 3,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                Text(
                                  entry.meaningVi.isNotEmpty
                                      ? 'Dịch tự động'
                                      : 'Nghĩa gốc tiếng Anh (CC-CEDICT)',
                                  style: const TextStyle(
                                    fontSize: 10,
                                    color: Colors.black45,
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
            const Padding(
              padding: EdgeInsets.fromLTRB(14, 8, 14, 12),
              child: Text(
                'Dữ liệu CC-CEDICT / MDBG · CC BY-SA 4.0. Nghĩa tiếng Việt hiện được dịch tự động; cần biên tập để đạt độ chính xác cao.',
                style: TextStyle(fontSize: 10, color: Colors.black54),
                textAlign: TextAlign.center,
              ),
            ),
          ],
        ),
      );
}

class _ChineseEntry {
  _ChineseEntry({
    required this.traditional,
    required this.simplified,
    required this.pinyin,
    required this.english,
    required this.glosses,
    this.meaningVi = '',
  });

  final String traditional, simplified, pinyin, english;
  final List<String> glosses;
  String meaningVi;

  factory _ChineseEntry.fromJson(Map<String, dynamic> json) {
    final glosses = (json['glosses_en'] as List<dynamic>? ?? const [])
        .map((v) => v.toString())
        .toList();
    return _ChineseEntry(
      traditional: (json['traditional'] ?? '').toString(),
      simplified: (json['simplified'] ?? '').toString(),
      pinyin: (json['pinyin'] ?? '').toString(),
      english: (json['meaning_en_raw'] ?? '').toString(),
      glosses: glosses,
      meaningVi: ((json['meaning_vi'] as List<dynamic>?) ?? const [])
          .map((v) => v.toString())
          .join('; '),
    );
  }
}
