import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import '../tts_reader.dart';

class MinamiChineseDictionaryScreen extends StatefulWidget {
  const MinamiChineseDictionaryScreen({super.key});
  @override
  State<MinamiChineseDictionaryScreen> createState() => _MinamiChineseDictionaryScreenState();
}

class _MinamiChineseDictionaryScreenState extends State<MinamiChineseDictionaryScreen> {
  static const _brand = Color(0xFF963D43);
  static const _dataUrl = 'https://raw.githubusercontent.com/vuhoangongnamjp-crypto/tu_dien_nhat-app/feature/minami-dictionary-data-upload/assets/dictionaries/chinese/cedict_normalized.jsonl';
  static String? _cachedJsonl;
  static final Map<String, String> _translationCache = {};
  final _search = TextEditingController();
  bool _loading = false, _searching = false, _translating = false;
  String _status = 'Kho CC-CEDICT có khoảng 125.000 mục từ. Dữ liệu tải khi tra cứu lần đầu.';
  String? _error;
  List<_ChineseEntry> _results = [];
  bool get _hasChinese => RegExp(r'[\u3400-\u9FFF]').hasMatch(_search.text);

  @override
  void dispose() { _search.dispose(); TtsReader.stop(); super.dispose(); }

  Future<String> _loadData() async {
    if (_cachedJsonl != null) return _cachedJsonl!;
    setState(() { _loading = true; _error = null; _status = 'Đang tải dữ liệu từ điển lần đầu…'; });
    try {
      final response = await http.get(Uri.parse(_dataUrl)).timeout(const Duration(minutes: 3));
      if (response.statusCode != 200) throw Exception('Máy chủ trả về mã ' + response.statusCode.toString());
      _cachedJsonl = utf8.decode(response.bodyBytes);
      return _cachedJsonl!;
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<String> _translate(String text, String from, String to) async {
    final value = text.trim();
    if (value.isEmpty) return '';
    final key = from + '>' + to + ':' + value;
    if (_translationCache.containsKey(key)) return _translationCache[key]!;
    try {
      final uri = Uri.https('translate.googleapis.com', '/translate_a/single', {
        'client': 'gtx', 'sl': from, 'tl': to, 'dt': 't', 'q': value,
      });
      final response = await http.get(uri).timeout(const Duration(seconds: 12));
      if (response.statusCode == 200) {
        final decoded = jsonDecode(response.body) as List<dynamic>;
        final segments = decoded.first as List<dynamic>;
        final translated = segments.whereType<List<dynamic>>()
            .map((part) => part.isNotEmpty ? part.first.toString() : '').join().trim();
        if (translated.isNotEmpty) {
          _translationCache[key] = translated;
          return translated;
        }
      }
    } catch (_) {}
    return value;
  }

  Future<void> _runSearch() async {
    final query = _search.text.trim();
    if (query.isEmpty || _searching) return;
    setState(() { _searching = true; _results = []; _error = null; _status = 'Đang tìm kiếm…'; });
    try {
      final raw = await _loadData();
      final chinese = _hasChinese;
      List<_ChineseEntry> scan(String needle) {
        final found = <_ChineseEntry>[];
        for (final line in const LineSplitter().convert(raw)) {
          if (line.isEmpty || !line.toLowerCase().contains(needle)) continue;
          try {
            final entry = _ChineseEntry.fromJson(jsonDecode(line) as Map<String, dynamic>);
            if (entry.simplified.isNotEmpty || entry.traditional.isNotEmpty) found.add(entry);
            if (found.length >= 40) break;
          } catch (_) {}
        }
        return found;
      }

      var found = scan(query.toLowerCase());
      // Vietnamese queries are translated only if the literal lookup (including
      // Pinyin and English glosses) has no matches.
      if (found.isEmpty && !chinese) {
        final translatedQuery = (await _translate(query, 'vi', 'en')).toLowerCase();
        if (translatedQuery != query.toLowerCase()) found = scan(translatedQuery);
      }
      if (!mounted) return;
      setState(() {
        _results = found;
        _status = found.isEmpty
            ? 'Chưa tìm thấy. Thử chữ giản thể, phồn thể, Pinyin hoặc nghĩa tiếng Việt khác.'
            : 'Tìm thấy ' + found.length.toString() + (found.length == 40 ? '+' : '') + ' kết quả.';
      });
      if (found.isNotEmpty) {
        setState(() => _translating = true);
        final translated = await Future.wait(found.take(12).map((entry) {
          if (entry.meaningVi.isNotEmpty) return Future.value(entry.meaningVi);
          final gloss = entry.glosses.isEmpty ? entry.english : entry.glosses.join('; ');
          return _translate(gloss, 'en', 'vi');
        }));
        if (!mounted) return;
        for (var i = 0; i < translated.length; i++) { found[i].meaningVi = translated[i]; }
      }
      if (mounted) setState(() { _translating = false; _searching = false; });
    } catch (error) {
      if (!mounted) return;
      setState(() { _error = 'Không tải hoặc đọc được dữ liệu: ' + error.toString(); _status = 'Bạn có thể thử lại.'; _searching = false; _loading = false; _translating = false; });
    }
  }

  void _openEntry(_ChineseEntry entry) {
    TtsReader.stop();
    showModalBottomSheet<void>(
      context: context, isScrollControlled: true,
      backgroundColor: const Color(0xFFFAF8F6),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (context) => Padding(
        padding: const EdgeInsets.fromLTRB(22, 24, 22, 32),
        child: SafeArea(child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(entry.simplified, style: const TextStyle(fontSize: 38, fontWeight: FontWeight.bold, color: _brand)),
          if (entry.traditional != entry.simplified) Text('Phồn thể: ' + entry.traditional, style: const TextStyle(fontSize: 18)),
          const SizedBox(height: 8),
          Text('Pinyin: ' + entry.pinyin, style: const TextStyle(fontSize: 16, color: Colors.black54)),
          const Divider(height: 26),
          const Text('Nghĩa tiếng Việt (dịch tự động)', style: TextStyle(fontWeight: FontWeight.bold)),
          const SizedBox(height: 6),
          Text(entry.meaningVi.isEmpty ? entry.english : entry.meaningVi, style: const TextStyle(fontSize: 18, height: 1.5)),
          if (entry.english.isNotEmpty) ...[
            const SizedBox(height: 12),
            const Text('Nghĩa gốc tham khảo (tiếng Anh)', style: TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 4), SelectableText(entry.english),
          ],
          const SizedBox(height: 18),
          Wrap(spacing: 8, children: [
            OutlinedButton.icon(onPressed: () => TtsReader.speakChinese(entry.simplified, keyId: 'minami_chinese_detail'), icon: const Icon(Icons.volume_up), label: const Text('Nghe tiếng Trung')),
            OutlinedButton.icon(onPressed: () => TtsReader.speakVietnamese(entry.meaningVi.isEmpty ? entry.english : entry.meaningVi, keyId: 'minami_chinese_vi_detail'), icon: const Icon(Icons.record_voice_over), label: const Text('Nghe tiếng Việt')),
          ]),
          const SizedBox(height: 12),
          const Text('Nguồn: CC-CEDICT / MDBG · CC BY-SA 4.0. Nghĩa tiếng Việt được dịch tự động, chưa phải bản biên tập.', style: TextStyle(fontSize: 11, color: Colors.black54)),
        ])),
      ),
    ).whenComplete(TtsReader.stop);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xFFFAF8F6),
    appBar: AppBar(title: const Text('Từ điển Trung – Việt'), backgroundColor: _brand, foregroundColor: Colors.white),
    body: Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(14, 16, 14, 8),
        child: TextField(
          controller: _search, textInputAction: TextInputAction.search, onSubmitted: (_) => _runSearch(),
          decoration: InputDecoration(
            hintText: 'Nhập chữ Hán, Pinyin hoặc nghĩa tiếng Việt…',
            prefixIcon: const Icon(Icons.search, color: _brand),
            suffixIcon: IconButton(tooltip: 'Xóa', onPressed: () => setState(() { _search.clear(); _results = []; _error = null; _status = 'Nhập từ khóa để tra cứu.'; }), icon: const Icon(Icons.close)),
            filled: true, fillColor: Colors.white,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(15), borderSide: BorderSide.none),
          ),
        ),
      ),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        child: SizedBox(width: double.infinity, child: FilledButton.icon(
          onPressed: _loading || _searching ? null : _runSearch,
          icon: _loading || _searching ? const SizedBox(width: 17, height: 17, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.search),
          label: Text(_loading || _searching ? 'Đang tra cứu…' : 'Tra từ điển'),
          style: FilledButton.styleFrom(backgroundColor: _brand, foregroundColor: Colors.white),
        )),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 6, 16, 8),
        child: Row(children: [
          const Icon(Icons.info_outline, size: 16, color: _brand), const SizedBox(width: 6),
          Expanded(child: Text(_translating ? 'Đang dịch nghĩa sang tiếng Việt…' : _status, style: const TextStyle(fontSize: 12, color: Colors.black54))),
        ]),
      ),
      if (_error != null) Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: Text(_error!, style: const TextStyle(color: Colors.red))),
      const Divider(height: 1),
      Expanded(child: _results.isEmpty
        ? Center(child: Padding(padding: const EdgeInsets.all(24), child: Text(_error ?? 'Tra cứu chữ giản thể, phồn thể, Pinyin hoặc nghĩa tiếng Việt.', textAlign: TextAlign.center, style: const TextStyle(color: Colors.black54))))
        : ListView.separated(
            padding: const EdgeInsets.all(12), itemCount: _results.length, separatorBuilder: (_, __) => const SizedBox(height: 8),
            itemBuilder: (context, index) {
              final entry = _results[index];
              return Card(
                margin: EdgeInsets.zero, color: Colors.white, elevation: 0,
                child: ListTile(
                  onTap: () => _openEntry(entry),
                  title: Text(entry.simplified, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: _brand)),
                  subtitle: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    if (entry.traditional != entry.simplified) Text('Phồn thể: ' + entry.traditional),
                    Text('Pinyin: ' + entry.pinyin), const SizedBox(height: 3),
                    Text(entry.meaningVi.isEmpty ? entry.english : entry.meaningVi, maxLines: 3, overflow: TextOverflow.ellipsis),
                    if (entry.meaningVi.isNotEmpty) const Text('Dịch tự động', style: TextStyle(fontSize: 10, color: Colors.black45)),
                  ]),
                  trailing: const Icon(Icons.chevron_right),
                ),
              );
            },
          )),
      const Padding(padding: EdgeInsets.fromLTRB(14, 8, 14, 12), child: Text(
        'Dữ liệu CC-CEDICT / MDBG · CC BY-SA 4.0. Nghĩa tiếng Việt hiện được dịch tự động; cần biên tập để đạt độ chính xác cao.',
        style: TextStyle(fontSize: 10, color: Colors.black54), textAlign: TextAlign.center,
      )),
    ]),
  );
}

class _ChineseEntry {
  _ChineseEntry({required this.traditional, required this.simplified, required this.pinyin, required this.english, required this.glosses, this.meaningVi = ''});
  final String traditional, simplified, pinyin, english;
  final List<String> glosses;
  String meaningVi;
  factory _ChineseEntry.fromJson(Map<String, dynamic> json) {
    final glosses = (json['glosses_en'] as List<dynamic>? ?? const []).map((v) => v.toString()).toList();
    return _ChineseEntry(
      traditional: (json['traditional'] ?? '').toString(),
      simplified: (json['simplified'] ?? '').toString(),
      pinyin: (json['pinyin'] ?? '').toString(),
      english: (json['meaning_en_raw'] ?? '').toString(),
      glosses: glosses,
      meaningVi: ((json['meaning_vi'] as List<dynamic>?) ?? const []).map((v) => v.toString()).join('; '),
    );
  }
}
