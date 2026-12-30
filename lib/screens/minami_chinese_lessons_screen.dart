import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../tts_reader.dart';
import '../data/minami_chinese_hsk_loader.dart';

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
    _loadHskLevel(widget.initialLevel.clamp(1, 9).toInt());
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
              const Text('Lộ trình tiếng Trung HSK 1–9', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
              const SizedBox(height: 6),
              Text(_selectedLevel >= 7
                  ? 'HSK 7–9 là dải nâng cao chung; các chặng 7/8/9 là lộ trình nội bộ MINAMI.'
                  : 'HSK 1–6 · Chữ Hán giản thể · Giải thích tiếng Việt'),
              if (_selectedLevel >= 7) ...[
                const SizedBox(height: 6),
                const Text('Bản đầu tiên: 20 bài × 25 từ mỗi chặng (500 từ/chặng). Nội dung đang cập nhật, chưa bao phủ toàn bộ 5.600 từ mới.', style: TextStyle(color: Colors.black54, fontSize: 12)),
              ],
              const SizedBox(height: 14),
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (var level = 1; level <= 9; level++)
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
                subtitle: Text(lesson.level + ' · ' + lesson.vocabulary.length.toString() + ' từ mới' + (lesson.checkpointTitle == null ? '' : ' · Có kiểm tra tổng hợp')),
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
          if (lesson.grammarNotes.isNotEmpty) ...[
            const SizedBox(height: 16),
            const Text('NGỮ PHÁP TRỌNG TÂM',
                style: TextStyle(fontWeight: FontWeight.bold, letterSpacing: 1)),
            const SizedBox(height: 8),
            for (final note in lesson.grammarNotes)
              Card(
                elevation: 0,
                color: const Color(0xFFEAF3F7),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Text(note, style: const TextStyle(height: 1.5)),
                ),
              ),
          ],
          if (lesson.listeningText != null && lesson.listeningText!.isNotEmpty) ...[
            const SizedBox(height: 16),
            const Text('NGHE MẪU', style: TextStyle(fontWeight: FontWeight.bold, letterSpacing: 1)),
            Card(elevation: 0, child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(child: Text(lesson.listeningText!, style: const TextStyle(fontSize: 18, height: 1.6))),
                IconButton(tooltip: 'Nghe câu tiếng Trung', onPressed: () => TtsReader.speakChinese(lesson.listeningText!, keyId: 'lesson_listening_${lesson.id}'), icon: const Icon(Icons.volume_up_rounded)),
              ]),
            )),
          ],
          if (lesson.readingText != null && lesson.readingText!.isNotEmpty) ...[
            const SizedBox(height: 16),
            const Text('ĐỌC HIỂU NGẮN', style: TextStyle(fontWeight: FontWeight.bold, letterSpacing: 1)),
            Card(elevation: 0, child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(lesson.readingText!, style: const TextStyle(fontSize: 18, height: 1.8)),
                const SizedBox(height: 8),
                const Text('Câu đọc trích từ ví dụ ngữ pháp trong đề cương HSK 3.0; pinyin và bản dịch tiếng Việt đang chờ giáo viên rà soát.', style: TextStyle(color: Colors.black54, fontSize: 12)),
              ]),
            )),
          ],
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
                    if (example.pinyin.isNotEmpty)
                      Text(example.pinyin, style: const TextStyle(color: Color(0xFF1E5A78))),
                    if (example.meaningVi.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(example.meaningVi),
                    ],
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
            if (widget.lesson.checkpointStartIndex == _questionIndex) ...[
              Text(widget.lesson.checkpointTitle ?? 'KIỂM TRA TỔNG HỢP SAU 5 BÀI',
                  style: const TextStyle(color: Color(0xFF1E5A78), fontWeight: FontWeight.bold, letterSpacing: 0.5)),
              const SizedBox(height: 8),
            ],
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
  final String? listeningText, readingText, checkpointTitle;
  final int? checkpointStartIndex;
  final List<String> grammarNotes;
  final List<_ChineseWord> vocabulary;
  final List<_ChineseExample> examples;
  final List<_ChineseExercise> exercises;


  factory _ChineseLesson.fromJson(Map<String, dynamic> json, int levelNumber) {
    return _ChineseLesson(
      id: json['id'] as String,
      level: 'HSK ' + levelNumber.toString(),
      titleVi: 'Bài ' + (int.parse((json['id'] as String).split('-').last)).toString() + ' · ' + (json['titleVi'] as String),
      introduction: json['introduction'] as String,
      grammarNotes: List<String>.from(json['grammarNotes'] as List? ?? const []),
      vocabulary: (json['vocabulary'] as List).map((item) => _ChineseWord(item['hanzi'] as String, item['pinyin'] as String, item['meaningVi'] as String)).toList(),
      examples: (json['examples'] as List).map((item) => _ChineseExample(item['hanzi'] as String, item['pinyin'] as String? ?? '', item['meaningVi'] as String? ?? '')).toList(),
      listeningText: json['listeningText'] as String?,
      readingText: json['readingText'] as String?,
      checkpointStartIndex: json['checkpointStartIndex'] as int?,
      checkpointTitle: json['checkpointTitle'] as String?,
      exercises: (json['exercises'] as List).map((item) => _ChineseExercise(item['prompt'] as String, List<String>.from(item['options'] as List), item['answerIndex'] as int)).toList(),
    );
  }

  const _ChineseLesson({
    required this.id,
    required this.level,
    required this.titleVi,
    required this.introduction,
    this.listeningText,
    this.readingText,
    this.checkpointStartIndex,
    this.checkpointTitle,
    this.grammarNotes = const [],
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
    grammarNotes: [
      '你好 / 您好: chào thân mật và lịch sự. Ví dụ: 您好，老师！(Em chào thầy/cô ạ.)',
      '吗 đặt cuối câu để tạo câu hỏi có/không. Ví dụ: 你好吗？(Bạn khỏe không?)',
      '不 + tính từ/động từ: tạo nghĩa phủ định. Ví dụ: 不客气。(Không có gì.)',
    ],
    vocabulary: [
      _ChineseWord('你好', 'nǐ hǎo', 'xin chào'),
      _ChineseWord('您好', 'nín hǎo', 'xin chào (lịch sự)'),
      _ChineseWord('再见', 'zài jiàn', 'tạm biệt'),
      _ChineseWord('谢谢', 'xiè xie', 'cảm ơn'),
      _ChineseWord('不客气', 'bú kè qi', 'không có gì'),

      _ChineseWord('早上好', 'zǎoshang hǎo', 'chào buổi sáng'),
      _ChineseWord('晚上好', 'wǎnshang hǎo', 'chào buổi tối'),
      _ChineseWord('对不起', 'duìbuqǐ', 'xin lỗi'),
      _ChineseWord('没关系', 'méi guānxi', 'không sao'),
      _ChineseWord('请', 'qǐng', 'mời / xin vui lòng'),
      _ChineseWord('欢迎', 'huānyíng', 'hoan nghênh'),
      _ChineseWord('认识', 'rènshi', 'quen biết'),
      _ChineseWord('高兴', 'gāoxìng', 'vui mừng'),
      _ChineseWord('再', 'zài', 'lại / lần nữa'),
      _ChineseWord('老师', 'lǎoshī', 'giáo viên'),
            _ChineseWord('辛苦了', 'xīnkǔ le', 'vất vả rồi'),
      _ChineseWord('慢走', 'màn zǒu', 'đi thong thả nhé'),
      _ChineseWord('请进', 'qǐng jìn', 'mời vào'),
      _ChineseWord('请坐', 'qǐng zuò', 'mời ngồi'),
      _ChineseWord('打扰了', 'dǎrǎo le', 'xin phép làm phiền'),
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
      _ChineseExercise('Chọn nghĩa đúng của 辛苦了.', ['vất vả rồi', 'đi thong thả nhé', 'mời vào'], 0),
      _ChineseExercise('Chọn nghĩa đúng của 慢走.', ['vất vả rồi', 'mời vào', 'đi thong thả nhé'], 2),
      _ChineseExercise('Chọn nghĩa đúng của 请进.', ['đi thong thả nhé', 'mời vào', 'vất vả rồi'], 1),
      _ChineseExercise('Chọn nghĩa đúng của 请坐.', ['mời ngồi', 'vất vả rồi', 'đi thong thả nhé'], 0),
      _ChineseExercise('Chọn nghĩa đúng của 打扰了.', ['vất vả rồi', 'đi thong thả nhé', 'xin phép làm phiền'], 2),

    ],
  ),
  _ChineseLesson(
    id: 'zh-basic-02',
    level: 'CƠ BẢN · HSK 1',
    titleVi: 'Bài 2 · Giới thiệu bản thân',
    introduction: 'Học cách nói tên, giới thiệu mình và hỏi tên người đối diện.',
    grammarNotes: [
      '我叫…: giới thiệu tên. Ví dụ: 我叫安。(Tôi tên An.)',
      '你叫什么名字？: hỏi tên người đối diện. Có thể trả lời bằng 我叫…',
      '是 + danh từ: nói mình là ai. Ví dụ: 我是越南人。(Tôi là người Việt Nam.)',
    ],
    vocabulary: [
      _ChineseWord('我', 'wǒ', 'tôi'),
      _ChineseWord('你', 'nǐ', 'bạn'),
      _ChineseWord('他', 'tā', 'anh ấy'),
      _ChineseWord('叫', 'jiào', 'tên là / được gọi là'),
      _ChineseWord('名字', 'míng zi', 'tên'),

      _ChineseWord('姓', 'xìng', 'họ'),
      _ChineseWord('今年', 'jīnnián', 'năm nay'),
      _ChineseWord('岁', 'suì', 'tuổi'),
      _ChineseWord('来自', 'láizì', 'đến từ'),
      _ChineseWord('国家', 'guójiā', 'quốc gia'),
      _ChineseWord('工作', 'gōngzuò', 'làm việc / công việc'),
      _ChineseWord('公司', 'gōngsī', 'công ty'),
      _ChineseWord('学习', 'xuéxí', 'học tập'),
      _ChineseWord('中文', 'Zhōngwén', 'tiếng Trung'),
      _ChineseWord('也', 'yě', 'cũng'),
            _ChineseWord('年龄', 'niánlíng', 'tuổi tác'),
      _ChineseWord('职业', 'zhíyè', 'nghề nghiệp'),
      _ChineseWord('员工', 'yuángōng', 'nhân viên'),
      _ChineseWord('经理', 'jīnglǐ', 'quản lý'),
      _ChineseWord('兴趣', 'xìngqù', 'sở thích'),
    ],
    examples: [
      _ChineseExample('我叫小明。', 'wǒ jiào Xiǎo Míng.', 'Tôi tên là Tiểu Minh.'),
      _ChineseExample('你叫什么名字？', 'nǐ jiào shén me míng zi?', 'Bạn tên là gì?'),
    ],
    exercises: [
      _ChineseExercise('我 có nghĩa là gì?', ['Bạn', 'Tôi', 'Anh ấy'], 1),
      _ChineseExercise('叫 mang nghĩa nào trong câu giới thiệu?', ['Tên là', 'Đi', 'Ăn'], 0),
      _ChineseExercise('Pinyin của 你 là gì?', ['wǒ', 'tā', 'nǐ'], 2),
      _ChineseExercise('Chọn nghĩa đúng của 年龄.', ['tuổi tác', 'nghề nghiệp', 'nhân viên'], 0),
      _ChineseExercise('Chọn nghĩa đúng của 职业.', ['tuổi tác', 'nhân viên', 'nghề nghiệp'], 2),
      _ChineseExercise('Chọn nghĩa đúng của 员工.', ['nghề nghiệp', 'nhân viên', 'tuổi tác'], 1),
      _ChineseExercise('Chọn nghĩa đúng của 经理.', ['quản lý', 'tuổi tác', 'nghề nghiệp'], 0),
      _ChineseExercise('Chọn nghĩa đúng của 兴趣.', ['tuổi tác', 'nghề nghiệp', 'sở thích'], 2),

    ],
  ),
  _ChineseLesson(
    id: 'zh-basic-03',
    level: 'CƠ BẢN · HSK 1',
    titleVi: 'Bài 3 · Số đếm cơ bản',
    introduction: 'Ghi nhớ các số từ một đến năm để sử dụng trong giao tiếp hằng ngày.',
    grammarNotes: [
      'Số + 个 + danh từ: lượng từ phổ biến. Ví dụ: 三个人。(Ba người.)',
      '几 + danh từ: hỏi số lượng nhỏ. Ví dụ: 你几岁？(Bạn mấy tuổi?)',
      'Số + 岁: nói tuổi. Ví dụ: 我十岁。(Tôi mười tuổi.)',
    ],
    vocabulary: [
      _ChineseWord('一', 'yī', 'một'),
      _ChineseWord('二', 'èr', 'hai'),
      _ChineseWord('三', 'sān', 'ba'),
      _ChineseWord('四', 'sì', 'bốn'),
      _ChineseWord('五', 'wǔ', 'năm'),

      _ChineseWord('六', 'liù', 'sáu'),
      _ChineseWord('七', 'qī', 'bảy'),
      _ChineseWord('八', 'bā', 'tám'),
      _ChineseWord('九', 'jiǔ', 'chín'),
      _ChineseWord('十', 'shí', 'mười'),
      _ChineseWord('百', 'bǎi', 'trăm'),
      _ChineseWord('个', 'gè', 'lượng từ phổ biến'),
      _ChineseWord('岁', 'suì', 'tuổi'),
      _ChineseWord('电话', 'diànhuà', 'điện thoại'),
      _ChineseWord('多少', 'duōshao', 'bao nhiêu'),
            _ChineseWord('零', 'líng', 'số không'),
      _ChineseWord('两', 'liǎng', 'hai (dùng trước lượng từ)'),
      _ChineseWord('千', 'qiān', 'một nghìn'),
      _ChineseWord('万', 'wàn', 'mười nghìn'),
      _ChineseWord('号码', 'hàomǎ', 'con số / số hiệu'),
    ],
    examples: [
      _ChineseExample('一个人。', 'yí ge rén.', 'Một người.'),
      _ChineseExample('三本书。', 'sān běn shū.', 'Ba quyển sách.'),
    ],
    exercises: [
      _ChineseExercise('Chữ Hán nào là số ba?', ['二', '三', '五'], 1),
      _ChineseExercise('Pinyin của 四 là gì?', ['sì', 'sān', 'èr'], 0),
      _ChineseExercise('五 có nghĩa là gì?', ['Bốn', 'Hai', 'Năm'], 2),
      _ChineseExercise('Chọn nghĩa đúng của 零.', ['số không', 'hai (dùng trước lượng từ)', 'một nghìn'], 0),
      _ChineseExercise('Chọn nghĩa đúng của 两.', ['số không', 'một nghìn', 'hai (dùng trước lượng từ)'], 2),
      _ChineseExercise('Chọn nghĩa đúng của 千.', ['hai (dùng trước lượng từ)', 'một nghìn', 'số không'], 1),
      _ChineseExercise('Chọn nghĩa đúng của 万.', ['mười nghìn', 'số không', 'hai (dùng trước lượng từ)'], 0),
      _ChineseExercise('Chọn nghĩa đúng của 号码.', ['số không', 'hai (dùng trước lượng từ)', 'con số / số hiệu'], 2),

    ],
  ),
  _ChineseLesson(
    id: 'zh-basic-04',
    level: 'CƠ BẢN · HSK 1',
    titleVi: 'Bài 4 · Gia đình',
    introduction: 'Học những từ thân thuộc để nói về các thành viên trong gia đình.',
    grammarNotes: [
      '这是…: giới thiệu người/vật. Ví dụ: 这是我妈妈。(Đây là mẹ tôi.)',
      '的: biểu thị sở hữu. Ví dụ: 我的家。(Gia đình của tôi.)',
      '有 + số lượng + danh từ: nói gia đình có bao nhiêu người. Ví dụ: 我家有四口人。(Nhà tôi có bốn người.)',
    ],
    vocabulary: [
      _ChineseWord('家', 'jiā', 'nhà / gia đình'),
      _ChineseWord('爸爸', 'bà ba', 'bố'),
      _ChineseWord('妈妈', 'mā ma', 'mẹ'),
      _ChineseWord('哥哥', 'gē ge', 'anh trai'),
      _ChineseWord('姐姐', 'jiě jie', 'chị gái'),

      _ChineseWord('弟弟', 'dì di', 'em trai'),
      _ChineseWord('妹妹', 'mèi mei', 'em gái'),
      _ChineseWord('爷爷', 'yé ye', 'ông nội'),
      _ChineseWord('奶奶', 'nǎi nai', 'bà nội'),
      _ChineseWord('儿子', 'ér zi', 'con trai'),
      _ChineseWord('女儿', 'nǚ ér', 'con gái'),
      _ChineseWord('父母', 'fùmǔ', 'cha mẹ'),
      _ChineseWord('家庭', 'jiātíng', 'gia đình'),
      _ChineseWord('口', 'kǒu', 'lượng từ người trong gia đình'),
      _ChineseWord('爱', 'ài', 'yêu'),
            _ChineseWord('叔叔', 'shūshu', 'chú / bác trai'),
      _ChineseWord('阿姨', 'āyí', 'cô / dì'),
      _ChineseWord('舅舅', 'jiùjiu', 'cậu'),
      _ChineseWord('姑姑', 'gūgu', 'cô (em/chị của bố)'),
      _ChineseWord('亲戚', 'qīnqi', 'họ hàng'),
    ],
    examples: [
      _ChineseExample('我爱妈妈。', 'wǒ ài mā ma.', 'Tôi yêu mẹ.'),
      _ChineseExample('这是我爸爸。', 'zhè shì wǒ bà ba.', 'Đây là bố tôi.'),
    ],
    exercises: [
      _ChineseExercise('妈妈 có nghĩa là gì?', ['Bố', 'Mẹ', 'Chị gái'], 1),
      _ChineseExercise('Pinyin của 家 là gì?', ['jiā', 'jiě jie', 'gē ge'], 0),
      _ChineseExercise('爸爸 có nghĩa là gì?', ['Anh trai', 'Mẹ', 'Bố'], 2),
      _ChineseExercise('Chọn nghĩa đúng của 叔叔.', ['chú / bác trai', 'cô / dì', 'cậu'], 0),
      _ChineseExercise('Chọn nghĩa đúng của 阿姨.', ['chú / bác trai', 'cậu', 'cô / dì'], 2),
      _ChineseExercise('Chọn nghĩa đúng của 舅舅.', ['cô / dì', 'cậu', 'chú / bác trai'], 1),
      _ChineseExercise('Chọn nghĩa đúng của 姑姑.', ['cô (em/chị của bố)', 'chú / bác trai', 'cô / dì'], 0),
      _ChineseExercise('Chọn nghĩa đúng của 亲戚.', ['chú / bác trai', 'cô / dì', 'họ hàng'], 2),

    ],
  ),
];
