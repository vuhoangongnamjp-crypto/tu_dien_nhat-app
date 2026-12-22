import 'dart:convert';
import 'package:flutter/services.dart' show rootBundle;
import 'package:material_ui/material_ui.dart';
import '../tts_reader.dart';

class ChineseStudyEntry {
  final String hanzi;
  final String pinyin;
  final String meaning;
  final String example;
  final String exampleVi;

  const ChineseStudyEntry({
    required this.hanzi,
    required this.pinyin,
    required this.meaning,
    required this.example,
    required this.exampleVi,
  });
}

/// A self-contained Chinese study area. The starter list is intentionally
/// separate from the general Chinese dictionary and its remote CC-CEDICT data.
class MinamiChineseLearningScreen extends StatefulWidget {
  const MinamiChineseLearningScreen({super.key});

  @override
  State<MinamiChineseLearningScreen> createState() =>
      _MinamiChineseLearningScreenState();
}

class _MinamiChineseLearningScreenState
    extends State<MinamiChineseLearningScreen> {
  static const _brand = Color(0xFF1E5A78);
  static const _starterHsk20 = <ChineseStudyEntry>[
    ChineseStudyEntry(hanzi: '你好', pinyin: 'nǐ hǎo', meaning: 'xin chào', example: '你好！', exampleVi: 'Xin chào!'),
    ChineseStudyEntry(hanzi: '我', pinyin: 'wǒ', meaning: 'tôi, mình', example: '我是学生。', exampleVi: 'Tôi là học sinh.'),
    ChineseStudyEntry(hanzi: '你', pinyin: 'nǐ', meaning: 'bạn, anh, chị', example: '你好吗？', exampleVi: 'Bạn khỏe không?'),
    ChineseStudyEntry(hanzi: '他', pinyin: 'tā', meaning: 'anh ấy, ông ấy', example: '他是老师。', exampleVi: 'Anh ấy là giáo viên.'),
    ChineseStudyEntry(hanzi: '她', pinyin: 'tā', meaning: 'cô ấy, chị ấy', example: '她是学生。', exampleVi: 'Cô ấy là học sinh.'),
    ChineseStudyEntry(hanzi: '是', pinyin: 'shì', meaning: 'là, đúng', example: '我是越南人。', exampleVi: 'Tôi là người Việt Nam.'),
    ChineseStudyEntry(hanzi: '不', pinyin: 'bù', meaning: 'không', example: '我不是老师。', exampleVi: 'Tôi không phải giáo viên.'),
    ChineseStudyEntry(hanzi: '好', pinyin: 'hǎo', meaning: 'tốt, khỏe', example: '你好。', exampleVi: 'Xin chào.'),
    ChineseStudyEntry(hanzi: '谢谢', pinyin: 'xièxie', meaning: 'cảm ơn', example: '谢谢你。', exampleVi: 'Cảm ơn bạn.'),
    ChineseStudyEntry(hanzi: '再见', pinyin: 'zàijiàn', meaning: 'tạm biệt', example: '明天见，再见！', exampleVi: 'Hẹn gặp ngày mai, tạm biệt!'),
    ChineseStudyEntry(hanzi: '请', pinyin: 'qǐng', meaning: 'xin mời, vui lòng', example: '请坐。', exampleVi: 'Mời ngồi.'),
    ChineseStudyEntry(hanzi: '叫', pinyin: 'jiào', meaning: 'tên là, gọi là', example: '我叫小明。', exampleVi: 'Tôi tên là Tiểu Minh.'),
    ChineseStudyEntry(hanzi: '名字', pinyin: 'míngzi', meaning: 'tên', example: '你的名字是什么？', exampleVi: 'Tên bạn là gì?'),
    ChineseStudyEntry(hanzi: '人', pinyin: 'rén', meaning: 'người', example: '中国人。', exampleVi: 'Người Trung Quốc.'),
    ChineseStudyEntry(hanzi: '中国', pinyin: 'Zhōngguó', meaning: 'Trung Quốc', example: '我去中国。', exampleVi: 'Tôi đi Trung Quốc.'),
    ChineseStudyEntry(hanzi: '学生', pinyin: 'xuésheng', meaning: 'học sinh, sinh viên', example: '我是学生。', exampleVi: 'Tôi là học sinh.'),
    ChineseStudyEntry(hanzi: '老师', pinyin: 'lǎoshī', meaning: 'giáo viên', example: '老师好！', exampleVi: 'Em chào thầy/cô!'),
    ChineseStudyEntry(hanzi: '学习', pinyin: 'xuéxí', meaning: 'học tập', example: '我学习中文。', exampleVi: 'Tôi học tiếng Trung.'),
    ChineseStudyEntry(hanzi: '中文', pinyin: 'Zhōngwén', meaning: 'tiếng Trung', example: '我喜欢中文。', exampleVi: 'Tôi thích tiếng Trung.'),
    ChineseStudyEntry(hanzi: '吗', pinyin: 'ma', meaning: 'trợ từ nghi vấn', example: '你是学生吗？', exampleVi: 'Bạn là học sinh phải không?'),
  ];

  final Map<int, List<ChineseStudyEntry>> _levels = {};
  final Set<int> _loading = {};
  final Set<int> _failed = {};

  @override
  void initState() {
    super.initState();
    _loadLevel(1);
  }

  Future<void> _loadLevel(int level) async {
    if (_levels.containsKey(level) || _loading.contains(level)) return;
    setState(() { _loading.add(level); _failed.remove(level); });
    try {
      final raw = await rootBundle.loadString(
        'assets/chinese_learning/hsk20_level_$level.json');
      final data = jsonDecode(raw) as Map<String, dynamic>;
      final entries = <ChineseStudyEntry>[];
      for (final item in data['items'] as List) {
        final word = item as Map<String, dynamic>;
        for (final rawSense in word['senses'] as List) {
          final sense = rawSense as Map<String, dynamic>;
          final meaning = sense['meaning_vi'] as String? ?? '';
          final hanzi = word['word'] as String;
          final pinyin = sense['pinyin'] as String? ?? '';
          ChineseStudyEntry? starter;
          for (final e in _starterHsk20) {
            if (e.hanzi == hanzi && e.pinyin == pinyin) {
              starter = e;
              break;
            }
          }
          entries.add(ChineseStudyEntry(
            hanzi: hanzi, pinyin: pinyin,
            meaning: meaning.isEmpty ? 'Chưa có nghĩa tiếng Việt — cần rà soát' : meaning,
            example: starter?.example ?? '',
            exampleVi: starter?.exampleVi ?? '',
          ));
        }
      }
      if (mounted) setState(() { _levels[level] = entries; _loading.remove(level); });
    } catch (_) {
      if (mounted) setState(() { _loading.remove(level); _failed.add(level); });
    }
  }

  String _version = 'HSK 2.0';
  int _level = 1;
  int _index = 0;
  bool _showAnswer = false;
  final Set<String> _learned = <String>{};
  final TextEditingController _search = TextEditingController();

  List<ChineseStudyEntry> get _entries {
    if (_version == 'HSK 3.0') return const [];
    final source = _levels[_level] ?? const <ChineseStudyEntry>[];
    final query = _search.text.trim().toLowerCase();
    if (query.isEmpty) return source;
    return source.where((entry) =>
      entry.hanzi.contains(query) ||
      entry.pinyin.toLowerCase().contains(query) ||
      entry.meaning.toLowerCase().contains(query) ||
      entry.example.contains(query)
    ).toList();
  }

  ChineseStudyEntry? get _current =>
      _entries.isEmpty ? null : _entries[_index.clamp(0, _entries.length - 1)];

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _changeVersion(String version) {
    setState(() {
      _version = version;
      _index = 0;
      _showAnswer = false;
    });
    if (version == 'HSK 2.0') _loadLevel(_level);
  }

  void _next() {
    if (_entries.isEmpty) return;
    setState(() {
      _index = (_index + 1) % _entries.length;
      _showAnswer = false;
    });
  }

  void _toggleLearned() {
    final entry = _current;
    if (entry == null) return;
    setState(() {
      if (!_learned.add(entry.hanzi)) _learned.remove(entry.hanzi);
    });
  }

  @override
  Widget build(BuildContext context) {
    final entry = _current;
    return Scaffold(
      backgroundColor: const Color(0xFFF7F9FA),
      appBar: AppBar(
        title: const Text('MINAMI · Học tiếng Trung'),
        backgroundColor: _brand,
        foregroundColor: Colors.white,
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const Text('HỌC TIẾNG TRUNG', style: TextStyle(
              color: _brand, fontSize: 13, fontWeight: FontWeight.bold,
              letterSpacing: 1.2,
            )),
            const SizedBox(height: 6),
            const Text('Học từ vựng từng bước, bằng tiếng Việt',
              style: TextStyle(fontSize: 21, fontWeight: FontWeight.bold)),
            const SizedBox(height: 14),
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'HSK 2.0', label: Text('HSK 2.0')),
                ButtonSegment(value: 'HSK 3.0', label: Text('HSK 3.0')),
              ],
              selected: {_version},
              onSelectionChanged: (value) => _changeVersion(value.first),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<int>(
              value: _level,
              decoration: const InputDecoration(
                labelText: 'Cấp độ HSK', border: OutlineInputBorder()),
              items: List.generate(6, (i) => DropdownMenuItem(
                value: i + 1, child: Text('HSK ${i + 1}'))),
              onChanged: (value) { setState(() {
                _level = value ?? 1;
                _index = 0;
                _showAnswer = false;
              });
                if (_version == 'HSK 2.0') _loadLevel(_level);
              },
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _search,
              onChanged: (_) => setState(() {
                _index = 0;
                _showAnswer = false;
              }),
              decoration: InputDecoration(
                hintText: 'Tìm chữ Hán, pinyin hoặc nghĩa tiếng Việt',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: IconButton(
                  tooltip: 'Xóa tìm kiếm',
                  onPressed: () {
                    _search.clear();
                    setState(() => _index = 0);
                  },
                  icon: const Icon(Icons.clear),
                ),
                border: const OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 14),
            Row(children: [
              Expanded(child: Text('Đã đánh dấu học: ${_learned.length}',
                style: const TextStyle(fontWeight: FontWeight.w600))),
              Text('${_entries.length} từ trong bộ hiện tại',
                style: const TextStyle(color: Colors.black54)),
            ]),
            const SizedBox(height: 10),
            if (_version == 'HSK 3.0')
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(children: const [
                    Icon(Icons.library_books_outlined, size: 42, color: _brand),
                    SizedBox(height: 10),
                    Text('Bộ dữ liệu HSK 3.0 đang được chuẩn bị',
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 17),
                      textAlign: TextAlign.center),
                    SizedBox(height: 6),
                    Text('Dữ liệu HSK 3.0 sẽ được nhập thành bộ riêng, không trộn với HSK 2.0. Nghĩa tiếng Việt sẽ được rà soát trước khi phát hành.',
                      textAlign: TextAlign.center),
                  ]),
                ),
              )
            else if (_loading.contains(_level))
              const Center(child: CircularProgressIndicator())
            else if (_failed.contains(_level))
              OutlinedButton(onPressed: () => _loadLevel(_level), child: const Text('Tải lại dữ liệu'))
            else if (entry == null)
              Card(child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(_search.text.trim().isNotEmpty
                  ? 'Không tìm thấy từ phù hợp.'
                  : 'Chưa có từ trong bộ này.',
                  textAlign: TextAlign.center),
              ))
            else
              Card(
                elevation: 1,
                color: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                  side: const BorderSide(color: Color(0xFFD8E5EA))),
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(children: [
                    Text('TỪ ${_index + 1} / ${_entries.length}',
                      style: const TextStyle(color: _brand,
                        fontWeight: FontWeight.bold)),
                    const SizedBox(height: 20),
                    Text(entry.hanzi, style: const TextStyle(
                      fontSize: 54, fontWeight: FontWeight.bold, color: _brand)),
                    const SizedBox(height: 8),
                    Text(entry.pinyin, style: const TextStyle(
                      fontSize: 21, color: Color(0xFFB45309))),
                    const SizedBox(height: 18),
                    if (_showAnswer) ...[
                      Text(entry.meaning, style: const TextStyle(
                        fontSize: 22, fontWeight: FontWeight.bold)),
                      if (entry.example.isNotEmpty) ...[
                      const Divider(height: 28),
                      Align(alignment: Alignment.centerLeft,
                        child: Text('Ví dụ: ${entry.example}',
                          style: const TextStyle(fontSize: 19))),
                      const SizedBox(height: 6),
                      Align(alignment: Alignment.centerLeft,
                        child: Text(entry.exampleVi,
                          style: const TextStyle(color: Colors.black54))),
                      ],
                    ] else
                      const Text('Hãy thử nhớ nghĩa tiếng Việt trước khi mở đáp án.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: Colors.black54)),
                    const SizedBox(height: 18),
                    Wrap(alignment: WrapAlignment.center, spacing: 8,
                      runSpacing: 8, children: [
                        OutlinedButton.icon(
                          onPressed: () => TtsReader.speakChinese(
                            entry.hanzi, keyId: 'chinese_study_${entry.hanzi}'),
                          icon: const Icon(Icons.volume_up),
                          label: const Text('Nghe phát âm')),
                        FilledButton(
                          onPressed: () => setState(() => _showAnswer = !_showAnswer),
                          child: Text(_showAnswer ? 'Ẩn đáp án' : 'Xem nghĩa & ví dụ')),
                        OutlinedButton.icon(
                          onPressed: _toggleLearned,
                          icon: Icon(_learned.contains(entry.hanzi)
                            ? Icons.check_circle : Icons.bookmark_add_outlined),
                          label: Text(_learned.contains(entry.hanzi)
                            ? 'Đã học' : 'Đánh dấu đã học')),
                      ]),
                  ]),
                ),
              ),
            if (entry != null) ...[
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: _next,
                icon: const Icon(Icons.skip_next),
                label: const Text('Từ tiếp theo'),
                style: FilledButton.styleFrom(
                  backgroundColor: _brand, foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14)),
              ),
            ],
            const SizedBox(height: 12),
            const Text('Dữ liệu HSK 2.0: nghĩa tiếng Việt được ghép tự động từ CVDICT, cần rà soát; một số từ chưa có nghĩa. Ví dụ chỉ có ở một số từ. Nguồn và giấy phép: assets/chinese_learning/ATTRIBUTION.md.',
              style: TextStyle(fontSize: 12, color: Colors.black54, height: 1.4)),
          ],
        ),
      ),
    );
  }
}
