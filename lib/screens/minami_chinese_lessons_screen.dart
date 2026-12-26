import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../tts_reader.dart';
import '../data/minami_chinese_hsk_loader.dart';
import 'minami_chinese_four_skills_screen.dart';

part 'minami_chinese_hsk_curriculum.dart';

class MinamiChineseLessonsScreen extends StatefulWidget {
  const MinamiChineseLessonsScreen({super.key, this.initialLevel = 1});

  final int initialLevel;

  @override
  State<MinamiChineseLessonsScreen> createState() =>
      _MinamiChineseLessonsScreenState();
}

class _MinamiChineseLessonsScreenState
    extends State<MinamiChineseLessonsScreen> {
  static const _brand = Color(0xFF1E5A78);
  static const _progressKey = 'minami_chinese_lessons_completed_v1';
  Set<String> _completed = <String>{};
  bool _progressReady = false;
  bool _curriculumReady = false;
  int _loadRequest = 0;
  int _selectedLevel = 1;
  List<_ChineseLesson> _lessons = _legacyLessons;

  @override
  void initState() {
    super.initState();
    _loadProgress();
    _loadHskLevel(widget.initialLevel.clamp(1, 6).toInt());
  }

  Future<void> _loadProgress() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getStringList(_progressKey) ?? const <String>[];
      if (!mounted) return;
      setState(() {
        _completed = saved.toSet();
        _progressReady = true;
      });
    } catch (_) {
      if (mounted) setState(() => _progressReady = true);
    }
  }


  Future<void> _loadHskLevel(int level) async {
    debugPrint('Loading HSK level $level');
    final request = ++_loadRequest;
    setState(() {
      _selectedLevel = level;
      _curriculumReady = false;
      _lessons = level == 1 ? _legacyLessons : <_ChineseLesson>[];
    });
    try {
      final records = await MinamiChineseHskLoader.loadLevel(level);
      final additions = records
          .map((record) => _ChineseLesson.fromJson(record, level))
          .toList();
      if (!mounted || request != _loadRequest) return;
      setState(() {
        _lessons = level == 1 ? [..._legacyLessons, ...additions] : additions;
        _curriculumReady = true;
      });
    } catch (error, stackTrace) {
      debugPrint('Failed to load HSK $level curriculum: $error');
      debugPrintStack(stackTrace: stackTrace);
      if (mounted && request == _loadRequest) {
        setState(() => _curriculumReady = true);
      }
    }
  }

  Future<void> _markCompleted(String id) async {
    final updated = {..._completed, id};
    setState(() => _completed = updated);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(_progressKey, updated.toList()..sort());
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Chưa thể lưu tiến độ trên thiết bị này.')),
        );
      }
    }
  }

  @override
  void dispose() {
    TtsReader.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final lessons = _lessons;
    final completedInLevel = lessons.where((lesson) => _completed.contains(lesson.id)).length;
    final progress = lessons.isEmpty ? 0.0 : completedInLevel / lessons.length;
    return Scaffold(
      backgroundColor: const Color(0xFFF6F8FA),
      appBar: AppBar(title: const Text('Học tiếng Trung'), backgroundColor: _brand, foregroundColor: Colors.white),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(elevation: 0, color: Colors.white, child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Lộ trình tiếng Trung cơ bản', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
              const SizedBox(height: 6),
              const Text('HSK 1–6 · 120 bài học · Chữ Hán giản thể · Giải thích tiếng Việt'),
              const SizedBox(height: 14),
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (var level = 1; level <= 6; level++)
                  ChoiceChip(
                    label: Text('HSK ' + level.toString()),
                    selected: _selectedLevel == level,
                    onSelected: (_) => _loadHskLevel(level),
                  ),
              ]),
              const SizedBox(height: 14),
              if (!_curriculumReady)
                Text('Đang tải nội dung HSK ' + _selectedLevel.toString() + '…'),
              if (_curriculumReady && lessons.isNotEmpty) ...[
                LinearProgressIndicator(value: progress, minHeight: 8),
                const SizedBox(height: 8),
                Text(_progressReady
                    ? 'HSK ' + _selectedLevel.toString() + ': đã hoàn thành ' +
                        completedInLevel.toString() + '/' + lessons.length.toString() + ' bài'
                    : 'Đang tải tiến độ học…'),
              ],
              if (_curriculumReady && lessons.isEmpty)
                const Text('Nội dung cấp độ này đang được biên soạn.', style: TextStyle(color: Colors.black54)),
            ]),
          )),
          const SizedBox(height: 12),
          if (_selectedLevel == 1 || _curriculumReady)
            for (final lesson in lessons)
              Card(elevation: 0, color: Colors.white, margin: const EdgeInsets.only(bottom: 10), child: ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                leading: CircleAvatar(
                  backgroundColor: _completed.contains(lesson.id) ? Colors.green.shade100 : const Color(0xFFE8F0F5),
                  child: Icon(_completed.contains(lesson.id) ? Icons.check : Icons.menu_book_rounded, color: _completed.contains(lesson.id) ? Colors.green : _brand),
                ),
                title: Text(lesson.titleVi, style: const TextStyle(fontWeight: FontWeight.bold)),
                subtitle: Text(lesson.level + ' · ' + lesson.vocabulary.length.toString() + ' từ mới'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => _openLesson(lesson),
              )),
          const SizedBox(height: 8),
          const Text('Bốn bài nền tảng ban đầu được giữ nguyên; tiến độ cũ tiếp tục dùng khóa lưu trữ hiện tại.', style: TextStyle(color: Colors.black54, fontSize: 12)),
        ],
      ),
    );
  }
  Future<void> _openLesson(_ChineseLesson lesson) async {
    TtsReader.stop();
    await Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => _ChineseLessonDetailScreen(
        lesson: lesson,
        completed: _completed.contains(lesson.id),
        onCompleted: () => _markCompleted(lesson.id),
      ),
    ));
    if (mounted) setState(() {});
  }
}

class _ChineseLessonDetailScreen extends StatefulWidget {
  final _ChineseLesson lesson;
  final bool completed;
  final Future<void> Function() onCompleted;

  const _ChineseLessonDetailScreen({
    required this.lesson,
    required this.completed,
    required this.onCompleted,
  });

  @override
  State<_ChineseLessonDetailScreen> createState() =>
      _ChineseLessonDetailScreenState();
}

class _ChineseLessonDetailScreenState extends State<_ChineseLessonDetailScreen> {
  int _questionIndex = 0;
  int? _selected;
  bool _answered = false;
  int _correct = 0;
  bool _finished = false;

  @override
  void dispose() {
    TtsReader.stop();
    super.dispose();
  }

  void _answer(int index) {
    if (_answered || _finished) return;
    setState(() {
      _selected = index;
      _answered = true;
      if (index == widget.lesson.exercises[_questionIndex].answerIndex) {
        _correct++;
      }
    });
  }

  Future<void> _next() async {
    if (_questionIndex + 1 < widget.lesson.exercises.length) {
      setState(() {
        _questionIndex++;
        _selected = null;
        _answered = false;
      });
      return;
    }
    setState(() => _finished = true);
    if (_correct == widget.lesson.exercises.length) {
      await widget.onCompleted();
    }
  }

  @override
  Widget build(BuildContext context) {
    final lesson = widget.lesson;
    return Scaffold(
      appBar: AppBar(title: Text(lesson.titleVi)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(lesson.level, style: const TextStyle(color: Color(0xFF1E5A78), fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          Text(lesson.introduction, style: const TextStyle(height: 1.5)),
          const SizedBox(height: 16),
          const Text('TỪ VỰNG', style: TextStyle(fontWeight: FontWeight.bold, letterSpacing: 1)),
          const SizedBox(height: 8),
          for (final word in lesson.vocabulary)
            Card(
              elevation: 0,
              child: ListTile(
                title: Text(word.hanzi, style: const TextStyle(fontSize: 27, fontWeight: FontWeight.bold)),
                subtitle: Text('${word.pinyin} · ${word.meaningVi}'),
                trailing: IconButton(
                  tooltip: 'Nghe phát âm tiếng Trung',
                  icon: const Icon(Icons.volume_up_rounded),
                  onPressed: () => TtsReader.speakChinese(word.hanzi, keyId: 'lesson_${lesson.id}_${word.hanzi}'),
                ),
              ),
            ),
          const SizedBox(height: 8),
          const Text('MẪU CÂU', style: TextStyle(fontWeight: FontWeight.bold, letterSpacing: 1)),
          for (final example in lesson.examples)
            Card(
              elevation: 0,
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(example.hanzi, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
                    Text(example.pinyin, style: const TextStyle(color: Color(0xFF1E5A78))),
                    const SizedBox(height: 4),
                    Text(example.meaningVi),
                    Align(
                      alignment: Alignment.centerRight,
                      child: IconButton(
                        tooltip: 'Nghe câu tiếng Trung',
                        onPressed: () => TtsReader.speakChinese(example.hanzi, keyId: 'lesson_example_${lesson.id}'),
                        icon: const Icon(Icons.volume_up_rounded),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          const SizedBox(height: 12),
          Card(
            elevation: 0,
            child: ListTile(
              leading: const Icon(Icons.record_voice_over_rounded, color: Color(0xFF1E5A78)),
              title: const Text('Luyện đủ 4 kỹ năng'),
              subtitle: const Text('Nghe · Nói · Đọc · Viết'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => MinamiChineseFourSkillsScreen(
                  lessonTitle: lesson.titleVi,
                  vocabulary: lesson.vocabulary.map((word) => <String, String>{
                    'hanzi': word.hanzi,
                    'pinyin': word.pinyin,
                    'meaningVi': word.meaningVi,
                  }).toList(),
                  examples: lesson.examples.map((example) => <String, String>{
                    'hanzi': example.hanzi,
                    'pinyin': example.pinyin,
                    'meaningVi': example.meaningVi,
                  }).toList(),
                ),
              )),
            ),
          ),
          const SizedBox(height: 12),
          const Text('LUYỆN TẬP', style: TextStyle(fontWeight: FontWeight.bold, letterSpacing: 1)),
          const SizedBox(height: 8),
          if (!_finished) _buildExercise(lesson.exercises[_questionIndex]),
          if (_finished)
            Card(
              color: const Color(0xFFEAF3F7),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    Text('Kết quả: $_correct/${lesson.exercises.length}',
                        style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 6),
                    Text(_correct == lesson.exercises.length
                        ? 'Xuất sắc! Bài học đã được đánh dấu hoàn thành.'
                        : 'Hãy ôn lại từ vựng và thử lại bài tập để hoàn thành bài học.'),
                    if (_correct != lesson.exercises.length)
                      TextButton(
                        onPressed: () => setState(() {
                          _questionIndex = 0;
                          _selected = null;
                          _answered = false;
                          _correct = 0;
                          _finished = false;
                        }),
                        child: const Text('Làm lại bài tập'),
                      ),
                  ],
                ),
              ),
            ),
          if (widget.completed)
            const Padding(
              padding: EdgeInsets.only(top: 8),
              child: Text('Bạn đã hoàn thành bài này trước đó.', style: TextStyle(color: Colors.green)),
            ),
        ],
      ),
    );
  }

  Widget _buildExercise(_ChineseExercise exercise) {
    return Card(
      elevation: 0,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Câu ${_questionIndex + 1}/${widget.lesson.exercises.length}',
                style: const TextStyle(color: Color(0xFF1E5A78), fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            Text(exercise.prompt, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            for (var i = 0; i < exercise.options.length; i++)
              RadioListTile<int>(
                value: i,
                groupValue: _selected,
                onChanged: _answered ? null : (value) { if (value != null) _answer(value); },
                title: Text(exercise.options[i]),
                dense: true,
              ),
            if (_answered)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Text(
                  _selected == exercise.answerIndex
                      ? 'Chính xác!'
                      : 'Chưa đúng. Đáp án: ${exercise.options[exercise.answerIndex]}',
                  style: TextStyle(
                    color: _selected == exercise.answerIndex ? Colors.green : Colors.red,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            FilledButton(
              onPressed: _answered ? _next : null,
              child: Text(_questionIndex + 1 == widget.lesson.exercises.length
                  ? 'Xem kết quả'
                  : 'Câu tiếp theo'),
            ),
          ],
        ),
      ),
    );
  }
}

class _ChineseLesson {
  final String id, level, titleVi, introduction;
  final List<_ChineseWord> vocabulary;
  final List<_ChineseExample> examples;
  final List<_ChineseExercise> exercises;


  factory _ChineseLesson.fromJson(Map<String, dynamic> json, int levelNumber) {
    return _ChineseLesson(
      id: json['id'] as String,
      level: 'HSK ' + levelNumber.toString(),
      titleVi: 'Bài ' + (int.parse((json['id'] as String).split('-').last)).toString() + ' · ' + (json['titleVi'] as String),
      introduction: (json['introduction'] as String) + '\n' + (json['grammarNotes'] as List).join('\n'),
      vocabulary: (json['vocabulary'] as List).map((item) => _ChineseWord(item['hanzi'] as String, item['pinyin'] as String, item['meaningVi'] as String)).toList(),
      examples: (json['examples'] as List).map((item) => _ChineseExample(item['hanzi'] as String, item['pinyin'] as String, item['meaningVi'] as String)).toList(),
      exercises: (json['exercises'] as List).map((item) => _ChineseExercise(item['prompt'] as String, List<String>.from(item['options'] as List), item['answerIndex'] as int)).toList(),
    );
  }

  const _ChineseLesson({
    required this.id,
    required this.level,
    required this.titleVi,
    required this.introduction,
    required this.vocabulary,
    required this.examples,
    required this.exercises,
  });
}

class _ChineseWord {
  final String hanzi, pinyin, meaningVi;
  const _ChineseWord(this.hanzi, this.pinyin, this.meaningVi);
}

class _ChineseExample {
  final String hanzi, pinyin, meaningVi;
  const _ChineseExample(this.hanzi, this.pinyin, this.meaningVi);
}

class _ChineseExercise {
  final String prompt;
  final List<String> options;
  final int answerIndex;
  const _ChineseExercise(this.prompt, this.options, this.answerIndex);
}

final _legacyLessons = <_ChineseLesson>[
  _ChineseLesson(
    id: 'zh-basic-01',
    level: 'CƠ BẢN · HSK 1',
    titleVi: 'Bài 1 · Chào hỏi',
    introduction: 'Làm quen với những lời chào và cách hỏi thăm đơn giản trong tiếng Trung phổ thông.',
    vocabulary: [
      _ChineseWord('你好', 'nǐ hǎo', 'xin chào'),
      _ChineseWord('您好', 'nín hǎo', 'xin chào (lịch sự)'),
      _ChineseWord('再见', 'zài jiàn', 'tạm biệt'),
      _ChineseWord('谢谢', 'xiè xie', 'cảm ơn'),
      _ChineseWord('不客气', 'bú kè qi', 'không có gì'),
    ],
    examples: [
      _ChineseExample('你好！', 'nǐ hǎo!', 'Xin chào!'),
      _ChineseExample('你好吗？', 'nǐ hǎo ma?', 'Bạn khỏe không?'),
      _ChineseExample('谢谢你。', 'xiè xie nǐ.', 'Cảm ơn bạn.'),
    ],
    exercises: [
      _ChineseExercise('你好 có nghĩa là gì?', ['Tạm biệt', 'Xin chào', 'Cảm ơn'], 1),
      _ChineseExercise('Pinyin nào đúng với 谢谢?', ['xiè xie', 'zài jiàn', 'nín hǎo'], 0),
      _ChineseExercise('再见 có nghĩa là gì?', ['Không có gì', 'Xin lỗi', 'Tạm biệt'], 2),
    ],
  ),
  _ChineseLesson(
    id: 'zh-basic-02',
    level: 'CƠ BẢN · HSK 1',
    titleVi: 'Bài 2 · Giới thiệu bản thân',
    introduction: 'Học cách nói tên, giới thiệu mình và hỏi tên người đối diện.',
    vocabulary: [
      _ChineseWord('我', 'wǒ', 'tôi'),
      _ChineseWord('你', 'nǐ', 'bạn'),
      _ChineseWord('他', 'tā', 'anh ấy'),
      _ChineseWord('叫', 'jiào', 'tên là / được gọi là'),
      _ChineseWord('名字', 'míng zi', 'tên'),
    ],
    examples: [
      _ChineseExample('我叫小明。', 'wǒ jiào Xiǎo Míng.', 'Tôi tên là Tiểu Minh.'),
      _ChineseExample('你叫什么名字？', 'nǐ jiào shén me míng zi?', 'Bạn tên là gì?'),
    ],
    exercises: [
      _ChineseExercise('我 có nghĩa là gì?', ['Bạn', 'Tôi', 'Anh ấy'], 1),
      _ChineseExercise('叫 mang nghĩa nào trong câu giới thiệu?', ['Tên là', 'Đi', 'Ăn'], 0),
      _ChineseExercise('Pinyin của 你 là gì?', ['wǒ', 'tā', 'nǐ'], 2),
    ],
  ),
  _ChineseLesson(
    id: 'zh-basic-03',
    level: 'CƠ BẢN · HSK 1',
    titleVi: 'Bài 3 · Số đếm cơ bản',
    introduction: 'Ghi nhớ các số từ một đến năm để sử dụng trong giao tiếp hằng ngày.',
    vocabulary: [
      _ChineseWord('一', 'yī', 'một'),
      _ChineseWord('二', 'èr', 'hai'),
      _ChineseWord('三', 'sān', 'ba'),
      _ChineseWord('四', 'sì', 'bốn'),
      _ChineseWord('五', 'wǔ', 'năm'),
    ],
    examples: [
      _ChineseExample('一个人。', 'yí ge rén.', 'Một người.'),
      _ChineseExample('三本书。', 'sān běn shū.', 'Ba quyển sách.'),
    ],
    exercises: [
      _ChineseExercise('Chữ Hán nào là số ba?', ['二', '三', '五'], 1),
      _ChineseExercise('Pinyin của 四 là gì?', ['sì', 'sān', 'èr'], 0),
      _ChineseExercise('五 có nghĩa là gì?', ['Bốn', 'Hai', 'Năm'], 2),
    ],
  ),
  _ChineseLesson(
    id: 'zh-basic-04',
    level: 'CƠ BẢN · HSK 1',
    titleVi: 'Bài 4 · Gia đình',
    introduction: 'Học những từ thân thuộc để nói về các thành viên trong gia đình.',
    vocabulary: [
      _ChineseWord('家', 'jiā', 'nhà / gia đình'),
      _ChineseWord('爸爸', 'bà ba', 'bố'),
      _ChineseWord('妈妈', 'mā ma', 'mẹ'),
      _ChineseWord('哥哥', 'gē ge', 'anh trai'),
      _ChineseWord('姐姐', 'jiě jie', 'chị gái'),
    ],
    examples: [
      _ChineseExample('我爱妈妈。', 'wǒ ài mā ma.', 'Tôi yêu mẹ.'),
      _ChineseExample('这是我爸爸。', 'zhè shì wǒ bà ba.', 'Đây là bố tôi.'),
    ],
    exercises: [
      _ChineseExercise('妈妈 có nghĩa là gì?', ['Bố', 'Mẹ', 'Chị gái'], 1),
      _ChineseExercise('Pinyin của 家 là gì?', ['jiā', 'jiě jie', 'gē ge'], 0),
      _ChineseExercise('爸爸 có nghĩa là gì?', ['Anh trai', 'Mẹ', 'Bố'], 2),
    ],
  ),
];
