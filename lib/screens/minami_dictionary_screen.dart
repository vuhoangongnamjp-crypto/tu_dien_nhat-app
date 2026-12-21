import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../tts_reader.dart';

typedef DictionaryRecord = Map<String, String>;

class MinamiDictionaryScreen extends StatefulWidget {
  final List<DictionaryRecord> entries;
  const MinamiDictionaryScreen({super.key, required this.entries});
  @override
  State<MinamiDictionaryScreen> createState() => _MinamiDictionaryScreenState();
}

class _MinamiDictionaryScreenState extends State<MinamiDictionaryScreen> {
  static const _brand = Color(0xFF963D43);
  static const _favoriteKey = 'minami_dictionary_favorites_v1';
  static const _historyKey = 'minami_dictionary_history_v1';
  final _search = TextEditingController();
  String _level = 'Tất cả', _type = 'Tất cả', _view = 'Tất cả';
  Set<String> _favorites = {};
  List<String> _history = [];
  bool _ready = true; // Render the dictionary immediately; preferences load in the background.
  static const _levels = ['Tất cả', 'N5', 'N4', 'N3', 'N2', 'N1'];
  static const _types = ['Tất cả', 'Kanji', 'Từ vựng', 'Ngữ pháp', 'Đọc hiểu'];

  String _v(DictionaryRecord e, String k) => (e[k] ?? '').trim();
  String _id(DictionaryRecord e) =>
      '${_v(e, 'level')}|${_v(e, 'type')}|${_v(e, 'kanji')}|${_v(e, 'hiragana')}';

  @override
  void initState() { super.initState(); _loadPersonalData(); }

  Future<void> _loadPersonalData() async {
    try {
      final p = await SharedPreferences.getInstance();
      if (!mounted) return;
      setState(() {
        _favorites = (p.getStringList(_favoriteKey) ?? []).toSet();
        _history = p.getStringList(_historyKey) ?? [];
      });
    } catch (_) {
      // Search and dictionary browsing must remain available even if browser
      // storage is blocked or unavailable; only personal history/favorites degrade.
    }
  }

  @override
  void dispose() { _search.dispose(); TtsReader.stop(); super.dispose(); }

  Future<void> _toggleFavorite(DictionaryRecord e) async {
    final id = _id(e);
    setState(() { if (!_favorites.add(id)) _favorites.remove(id); });
    final p = await SharedPreferences.getInstance();
    await p.setStringList(_favoriteKey, _favorites.toList());
  }

  Future<void> _recordHistory(DictionaryRecord e) async {
    final id = _id(e);
    _history.remove(id); _history.insert(0, id);
    if (_history.length > 60) _history = _history.take(60).toList();
    final p = await SharedPreferences.getInstance();
    await p.setStringList(_historyKey, _history);
    if (mounted) setState(() {});
  }

  String _category(String raw) {
    switch (raw.toLowerCase()) {
      case 'kanji': return 'Kanji';
      case 'grammar': return 'Ngữ pháp';
      case 'reading': return 'Đọc hiểu';
      default: return 'Từ vựng';
    }
  }

  List<DictionaryRecord> get _results {
    final q = _search.text.trim().toLowerCase();
    return widget.entries.where((e) {
      final levelOK = _level == 'Tất cả' || _v(e, 'level') == _level;
      final typeOK = _type == 'Tất cả' || _category(_v(e, 'type')) == _type;
      final queryOK = q.isEmpty || ['kanji','hiragana','romaji','meaning','example']
          .any((k) => _v(e, k).toLowerCase().contains(q));
      final viewOK = _view != 'Yêu thích' || _favorites.contains(_id(e));
      return levelOK && typeOK && queryOK && viewOK;
    }).take(300).toList();
  }

  DictionaryRecord? _byId(String id) {
    for (final e in widget.entries) { if (_id(e) == id) return e; }
    return null;
  }

  void _openEntry(DictionaryRecord e) {
    _recordHistory(e); TtsReader.stop();
    showModalBottomSheet(
      context: context, isScrollControlled: true,
      backgroundColor: const Color(0xFFFAF8F6),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) {
        final jp = _v(e, 'hiragana').isNotEmpty ? _v(e, 'hiragana') : _v(e, 'kanji');
        final example = _v(e, 'example');
        return DraggableScrollableSheet(
          expand: false, initialChildSize: 0.72, maxChildSize: 0.94,
          builder: (ctx, scroll) => ListView(
            controller: scroll, padding: const EdgeInsets.fromLTRB(20, 18, 20, 32),
            children: [
              Center(child: Container(width: 42, height: 4, decoration: BoxDecoration(color: Colors.black26, borderRadius: BorderRadius.circular(4)))),
              const SizedBox(height: 18),
              Row(children: [
                Chip(label: Text(_v(e, 'level'))), const SizedBox(width: 8),
                Chip(label: Text(_category(_v(e, 'type')))), const Spacer(),
                IconButton(
                  tooltip: _favorites.contains(_id(e)) ? 'Bỏ yêu thích' : 'Lưu yêu thích',
                  onPressed: () { _toggleFavorite(e); Navigator.pop(ctx); },
                  icon: Icon(_favorites.contains(_id(e)) ? Icons.bookmark : Icons.bookmark_border, color: _brand)),
              ]),
              const SizedBox(height: 8),
              Text(_v(e, 'kanji'), style: const TextStyle(fontSize: 36, fontWeight: FontWeight.bold, color: _brand)),
              if (_v(e, 'hiragana').isNotEmpty) Text(_v(e, 'hiragana'), style: const TextStyle(fontSize: 20, color: Colors.black54)),
              const SizedBox(height: 14),
              Text(_v(e, 'meaning'), style: const TextStyle(fontSize: 18, height: 1.5)),
              if (_v(e, 'romaji').isNotEmpty) ...[
                const SizedBox(height: 8),
                Text('Thông tin / âm Hán Việt: ${_v(e, 'romaji')}', style: const TextStyle(fontSize: 14)),
              ],
              if (example.isNotEmpty) ...[
                const Divider(height: 28),
                const Text('Ví dụ / nội dung', style: TextStyle(fontWeight: FontWeight.bold, color: _brand)),
                const SizedBox(height: 8),
                SelectableText(example, style: const TextStyle(fontSize: 15, height: 1.6)),
              ],
              const Divider(height: 28),
              Wrap(spacing: 8, runSpacing: 8, children: [
                OutlinedButton.icon(onPressed: () => TtsReader.speakJapanese(jp, keyId: 'minami_detail_ja'), icon: const Icon(Icons.volume_up), label: const Text('Nghe tiếng Nhật')),
                OutlinedButton.icon(onPressed: () => TtsReader.speakVietnamese(_v(e, 'meaning'), keyId: 'minami_detail_vi'), icon: const Icon(Icons.record_voice_over), label: const Text('Nghe tiếng Việt')),
              ]),
            ],
          ),
        );
      },
    ).whenComplete(TtsReader.stop);
  }

  Widget _entryCard(DictionaryRecord e) {
    final fav = _favorites.contains(_id(e));
    return Card(
      margin: const EdgeInsets.only(bottom: 9), elevation: 0, color: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: const BorderSide(color: Color(0xFFECE4E1))),
      child: InkWell(
        borderRadius: BorderRadius.circular(16), onTap: () => _openEntry(e),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Container(width: 58, height: 58, alignment: Alignment.center,
              decoration: BoxDecoration(color: const Color(0xFFFFF1EF), borderRadius: BorderRadius.circular(12)),
              child: FittedBox(fit: BoxFit.scaleDown, child: Text(_v(e, 'kanji'), style: const TextStyle(fontSize: 27, fontWeight: FontWeight.bold, color: _brand)))),
            const SizedBox(width: 12),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Text(_v(e, 'level'), style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: _brand)),
                const SizedBox(width: 8),
                Text(_category(_v(e, 'type')), style: const TextStyle(fontSize: 11, color: Colors.black54)),
              ]),
              if (_v(e, 'hiragana').isNotEmpty) Padding(padding: const EdgeInsets.only(top: 3), child: Text(_v(e, 'hiragana'), style: const TextStyle(fontSize: 13, color: _brand))),
              const SizedBox(height: 4),
              Text(_v(e, 'meaning'), maxLines: 3, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 14, height: 1.35)),
            ])),
            IconButton(visualDensity: VisualDensity.compact, tooltip: fav ? 'Bỏ lưu' : 'Lưu từ',
              onPressed: () => _toggleFavorite(e),
              icon: Icon(fav ? Icons.bookmark : Icons.bookmark_border, color: fav ? _brand : Colors.black38)),
          ]),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    try {
      return _buildDictionary(context);
    } catch (error, stack) {
      debugPrint('MINAMI dictionary build error: $error\n$stack');
      return Scaffold(
        appBar: AppBar(title: const Text('Từ điển MINAMI')),
        body: Center(child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Text('Không thể hiển thị từ điển. Vui lòng thử lại.'),
            const SizedBox(height: 12),
            ElevatedButton(onPressed: () => setState(() {}), child: const Text('Thử lại')),
            TextButton(onPressed: () => Navigator.of(context).maybePop(), child: const Text('Quay lại')),
          ]),
        )),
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
      recent.addAll(_history.take(8).map((id) => byId[id]).whereType<DictionaryRecord>());
    }
    return Scaffold(
      backgroundColor: const Color(0xFFFAF8F6),
      appBar: AppBar(
        title: const Text('MINAMI Japanese Dictionary', style: TextStyle(fontWeight: FontWeight.bold)),
        backgroundColor: _brand, foregroundColor: Colors.white,
        actions: [
          IconButton(tooltip: 'Lịch sử tra cứu', onPressed: () => setState(() => _view = _view == 'Lịch sử' ? 'Tất cả' : 'Lịch sử'), icon: const Icon(Icons.history)),
          IconButton(tooltip: 'Từ yêu thích', onPressed: () => setState(() => _view = _view == 'Yêu thích' ? 'Tất cả' : 'Yêu thích'), icon: const Icon(Icons.bookmark_outline)),
        ],
      ),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 8),
          child: TextField(
            controller: _search, onChanged: (_) => setState(() => _view = 'Tất cả'),
            decoration: InputDecoration(
              hintText: 'Nhập Kanji, Hiragana, Romaji hoặc nghĩa tiếng Việt...',
              prefixIcon: const Icon(Icons.search, color: _brand),
              suffixIcon: IconButton(icon: const Icon(Icons.close), onPressed: () { _search.clear(); setState(() => _view = 'Tất cả'); }),
              filled: true, fillColor: Colors.white,
              hintStyle: const TextStyle(color: Colors.black54),
              contentPadding: const EdgeInsets.symmetric(vertical: 16, horizontal: 14),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
            ),
          ),
        ),
        SizedBox(height: 42, child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 12),
          children: _levels.map((v) => Padding(padding: const EdgeInsets.only(right: 7), child: ChoiceChip(label: Text(v), selected: _level == v, onSelected: (_) => setState(() => _level = v)))).toList())),
        SizedBox(height: 42, child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 12),
          children: _types.map((v) => Padding(padding: const EdgeInsets.only(right: 7), child: ChoiceChip(label: Text(v), selected: _type == v, onSelected: (_) => setState(() => _type = v)))).toList())),
        Padding(padding: const EdgeInsets.fromLTRB(16, 4, 16, 8), child: Row(children: [
          Expanded(child: Text(
            _view == 'Yêu thích' ? 'TỪ ĐÃ LƯU (${_favorites.length})' :
            _view == 'Lịch sử' ? 'TRA CỨU GẦN ĐÂY' : 'KẾT QUẢ (${results.length}${results.length == 300 ? '+' : ''})',
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: _brand))),
          if (_view != 'Tất cả') TextButton(onPressed: () => setState(() => _view = 'Tất cả'), child: const Text('Xóa bộ lọc')),
        ])),
        Expanded(child: _view == 'Lịch sử'
          ? recent.isEmpty ? const Center(child: Text('Chưa có lịch sử tra cứu.'))
            : ListView(padding: const EdgeInsets.fromLTRB(12, 0, 12, 16), children: recent.map(_entryCard).toList())
          : results.isEmpty ? const Center(child: Text('Không tìm thấy kết quả phù hợp. Thử từ khóa khác nhé!'))
            : ListView.builder(padding: const EdgeInsets.fromLTRB(12, 0, 12, 16), itemCount: results.length, itemBuilder: (_, i) => _entryCard(results[i]))),
        if (_view == 'Tất cả' && _search.text.trim().isEmpty && recent.isNotEmpty)
          Padding(padding: const EdgeInsets.fromLTRB(14, 0, 14, 10), child: Align(alignment: Alignment.centerLeft,
            child: Text('Đã tra gần đây: ${recent.take(3).map((e) => _v(e, 'kanji')).join(' · ')}', style: const TextStyle(fontSize: 11, color: Colors.black45)))),
      ]),
    );
  }
}
