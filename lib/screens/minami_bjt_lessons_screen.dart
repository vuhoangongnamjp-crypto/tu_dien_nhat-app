import 'dart:async';
import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../services/minami_ui_copy.dart';
import '../widgets/minami_language_switcher.dart';
import '../widgets/minami_logo_mark.dart';

const String _bjtProgressKey = 'minami_bjt_lessons_completed_v1';

class MinamiBjtLessonsScreen extends StatefulWidget {
  const MinamiBjtLessonsScreen({super.key});

  @override
  State<MinamiBjtLessonsScreen> createState() => _MinamiBjtLessonsScreenState();
}

class _MinamiBjtLessonsScreenState extends State<MinamiBjtLessonsScreen> {
  late Future<List<_BjtLesson>> _lessonsFuture;
  Set<String> _completed = <String>{};

  @override
  void initState() {
    super.initState();
    _lessonsFuture = _loadLessons();
    _loadProgress();
  }

  Future<List<_BjtLesson>> _loadLessons() async {
    final raw = await rootBundle.loadString('assets/bjt/business_japanese_lessons.json');
    final json = jsonDecode(raw) as Map<String, dynamic>;
    return (json['lessons'] as List<dynamic>)
        .map((item) => _BjtLesson.fromJson(item as Map<String, dynamic>))
        .toList();
  }

  Future<void> _loadProgress() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _completed = (prefs.getStringList(_bjtProgressKey) ?? <String>[]).toSet();
    });
  }

  Future<void> _markCompleted(String id) async {
    final prefs = await SharedPreferences.getInstance();
    _completed.add(id);
    await prefs.setStringList(_bjtProgressKey, _completed.toList()..sort());
    if (mounted) setState(() {});
  }

  void _openLesson(_BjtLesson lesson) {
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => _BjtLessonDetailScreen(
        lesson: lesson,
        initiallyCompleted: _completed.contains(lesson.id),
        onCompleted: () => _markCompleted(lesson.id),
      ),
    ));
  }

  @override
  Widget build(BuildContext context) {
    Localizations.localeOf(context); // rebuild immediately on language switch
    return Scaffold(
      backgroundColor: const Color(0xFFFAF8F6),
      appBar: AppBar(
        title: MinamiAppBarTitle(minamiTr('BJT · Tiếng Nhật thương mại'), style: const TextStyle(fontWeight: FontWeight.w800)),
        actions: const [MinamiLanguageSwitcher()],
        backgroundColor: const Color(0xFFFAF8F6),
        surfaceTintColor: Colors.transparent,
      ),
      body: FutureBuilder<List<_BjtLesson>>(
        future: _lessonsFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError || !snapshot.hasData) {
            return Center(child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(minamiTrf('Chưa tải được dữ liệu BJT. Vui lòng thử tải lại.\n{error}', {'error': snapshot.error ?? ''}), textAlign: TextAlign.center),
            ));
          }
          final lessons = snapshot.data!;
          final groups = <String, List<_BjtLesson>>{};
          for (final lesson in lessons) {
            groups.putIfAbsent(lesson.stage, () => <_BjtLesson>[]).add(lesson);
          }
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
            children: [
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(22),
                  gradient: const LinearGradient(
                    colors: [Color(0xFF3D5368), Color(0xFF253746)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('MINAMI BUSINESS JAPANESE', style: TextStyle(color: Colors.white70, fontSize: 11, letterSpacing: 1.2, fontWeight: FontWeight.w800)),
                    SizedBox(height: 10),
                    Text(minamiTr('Tiếng Nhật dùng được\nngay tại nơi làm việc.'), style: const TextStyle(color: Colors.white, fontSize: 25, height: 1.2, fontWeight: FontWeight.w800)),
                    SizedBox(height: 10),
                    Text(minamiTr('Học từ vựng · kính ngữ · hội thoại · xử lý tình huống · luyện nghe và đọc'), style: const TextStyle(color: Colors.white, height: 1.45)),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              _BjtInfoCard(completed: _completed.length, total: lessons.length),
              const SizedBox(height: 9),
              Container(
                padding: const EdgeInsets.all(13),
                decoration: BoxDecoration(color: const Color(0xFFFFF6E7), borderRadius: BorderRadius.circular(13), border: Border.all(color: const Color(0xFFF0E1C4))),
                child: Text(minamiTr('Thang điểm hiện hành: 0–800, xếp hạng J5–J1+. Từ 01/04/2027, BJT đổi sang thang 100–1.000 điểm; cấu trúc và năng lực đánh giá giữ nguyên. Ngưỡng điểm mới sẽ được công bố khoảng tháng 03/2027.'), style: const TextStyle(fontSize: 11.5, height: 1.45, color: Color(0xFF72552B))),
              ),
              const SizedBox(height: 16),
              Text(minamiTr('BA KỸ NĂNG THEO ĐỊNH DẠNG BJT'), style: const TextStyle(fontSize: 11, letterSpacing: 1, fontWeight: FontWeight.w800, color: Color(0xFF77716E))),
              const SizedBox(height: 8),
              _BjtSectionTile(icon: Icons.headphones_rounded, title: minamiTr('聴解 · Nghe hiểu'), subtitle: minamiTr('Nắm tình huống và ý định của người nói')),
              _BjtSectionTile(icon: Icons.chrome_reader_mode_rounded, title: minamiTr('聴読解 · Nghe kết hợp đọc'), subtitle: minamiTr('Kết hợp hội thoại với email, lịch và tài liệu')),
              _BjtSectionTile(icon: Icons.menu_book_rounded, title: minamiTr('読解 · Đọc hiểu'), subtitle: minamiTr('Từ vựng, ngữ pháp và văn bản công việc')),
              const SizedBox(height: 18),
              for (final entry in groups.entries) ...[
                Text(entry.key.toUpperCase(), style: const TextStyle(fontSize: 11, letterSpacing: 1, fontWeight: FontWeight.w800, color: Color(0xFF77716E))),
                const SizedBox(height: 8),
                for (final lesson in entry.value)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 9),
                    child: Material(
                      color: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                        side: const BorderSide(color: Color(0xFFE8E5E2)),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: ListTile(
                      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                      leading: CircleAvatar(
                        backgroundColor: _completed.contains(lesson.id) ? const Color(0xFFE3F1E8) : const Color(0xFFE8EDF1),
                        child: Icon(_completed.contains(lesson.id) ? Icons.check_rounded : Icons.business_center_rounded,
                          color: _completed.contains(lesson.id) ? const Color(0xFF267447) : const Color(0xFF3D5368)),
                      ),
                      title: Text(lesson.title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
                      subtitle: Text(minamiTr('20 từ vựng · 3 cấu trúc · nghe/đọc/tình huống'), style: const TextStyle(fontSize: 11.5)),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () => _openLesson(lesson),
                      ),
                    ),
                  ),
                const SizedBox(height: 10),
              ],
              Text(minamiTr('Lưu ý: Bài học MINAMI được biên soạn mới để rèn năng lực giao tiếp công việc và làm quen dạng bài; không sao chép câu hỏi thi có bản quyền.'), style: const TextStyle(fontSize: 11, color: Color(0xFF77716E), height: 1.4)),
            ],
          );
        },
      ),
    );
  }
}

class _BjtInfoCard extends StatelessWidget {
  const _BjtInfoCard({required this.completed, required this.total});
  final int completed;
  final int total;

  @override
  Widget build(BuildContext context) {
    final progress = total == 0 ? 0.0 : completed / total;
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: const Color(0xFFE8E5E2))),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text(minamiTr('Tiến độ học BJT'), style: const TextStyle(fontWeight: FontWeight.w700))),
          Text(minamiTrf('{completed}/{total} bài', {'completed': completed, 'total': total}), style: const TextStyle(fontWeight: FontWeight.w800, color: Color(0xFF3D5368))),
        ]),
        const SizedBox(height: 9),
        ClipRRect(borderRadius: BorderRadius.circular(8), child: LinearProgressIndicator(value: progress, minHeight: 7, backgroundColor: const Color(0xFFECEFF1), color: const Color(0xFF3D5368))),
        const SizedBox(height: 8),
        Text(minamiTr('BJT đánh giá năng lực sử dụng tiếng Nhật trong bối cảnh kinh doanh; không phải kỳ thi đỗ/trượt.'), style: const TextStyle(fontSize: 11, color: Color(0xFF77716E))),
      ]),
    );
  }
}

class _BjtSectionTile extends StatelessWidget {
  const _BjtSectionTile({required this.icon, required this.title, required this.subtitle});
  final IconData icon;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(bottom: 7),
    padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(13), border: Border.all(color: const Color(0xFFE8E5E2))),
    child: Row(children: [
      Icon(icon, color: const Color(0xFF3D5368)),
      const SizedBox(width: 10),
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
        Text(subtitle, style: const TextStyle(fontSize: 11, color: Color(0xFF77716E))),
      ])),
    ]),
  );
}

class _BjtLessonDetailScreen extends StatefulWidget {
  const _BjtLessonDetailScreen({required this.lesson, required this.initiallyCompleted, required this.onCompleted});
  final _BjtLesson lesson;
  final bool initiallyCompleted;
  final Future<void> Function() onCompleted;

  @override
  State<_BjtLessonDetailScreen> createState() => _BjtLessonDetailScreenState();
}

class _BjtLessonDetailScreenState extends State<_BjtLessonDetailScreen> {
  final FlutterTts _tts = FlutterTts();
  final Map<int, int> _answers = <int, int>{};
  bool _submitted = false;
  bool _completed = false;

  @override
  void initState() {
    super.initState();
    _completed = widget.initiallyCompleted;
    unawaited(_configureTts());
  }

  @override
  void dispose() {
    // TTS is optional on web and may be unavailable in test or embedded
    // browser environments. Never let cleanup throw during route disposal.
    unawaited(_stopTtsSafely());
    super.dispose();
  }

  Future<void> _stopTtsSafely() async {
    try {
      await _tts.stop();
    } catch (_) {
      // Ignore missing platform TTS implementations during cleanup.
    }
  }

  Future<void> _configureTts() async {
    try {
      await _tts.setLanguage('ja-JP');
      await _tts.setSpeechRate(0.88);
    } catch (_) {
      // Text-to-speech may be unavailable in widget tests or unsupported browsers.
    }
  }

  Future<void> _speak(String text) async {
    try {
      await _tts.stop();
      await _tts.speak(text);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(minamiTr('Thiết bị hiện chưa hỗ trợ phát âm tiếng Nhật.'))));
      }
    }
  }

  Future<void> _submit() async {
    if (_answers.length != widget.lesson.questions.length) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(minamiTr('Bạn hãy trả lời tất cả câu hỏi trước nhé.'))));
      return;
    }
    setState(() => _submitted = true);
    final correct = widget.lesson.questions.asMap().entries.where((entry) => _answers[entry.key] == entry.value.answer).length;
    if (correct == widget.lesson.questions.length && !_completed) {
      await widget.onCompleted();
      if (mounted) setState(() => _completed = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    Localizations.localeOf(context); // rebuild immediately on language switch
    final lesson = widget.lesson;
    final correct = lesson.questions.asMap().entries.where((entry) => _answers[entry.key] == entry.value.answer).length;
    return Scaffold(
      backgroundColor: const Color(0xFFFAF8F6),
      appBar: AppBar(title: Text(lesson.title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)), backgroundColor: const Color(0xFFFAF8F6), surfaceTintColor: Colors.transparent),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 28),
        children: [
          Text(lesson.goal, style: const TextStyle(fontSize: 14, height: 1.5)),
          const SizedBox(height: 16),
          _sectionTitle(minamiTrf('TỪ VỰNG TRỌNG TÂM · {count} TỪ', {'count': lesson.vocabulary.length})),
          ...lesson.vocabulary.map((word) => Container(
            margin: const EdgeInsets.only(bottom: 6),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(11), border: Border.all(color: const Color(0xFFECE8E4))),
            child: Row(children: [
              SizedBox(width: 76, child: Text(word.word, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: Color(0xFF34495A)))),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(word.reading, style: const TextStyle(fontSize: 11, color: Color(0xFF77716E))),
                Text(word.meaning, style: const TextStyle(fontSize: 12.5)),
              ])),
              IconButton(visualDensity: VisualDensity.compact, tooltip: minamiTr('Nghe phát âm'), onPressed: () => _speak(word.word), icon: const Icon(Icons.volume_up_rounded, size: 19)),
            ]),
          )),
          const SizedBox(height: 14),
          _sectionTitle(minamiTr('NGỮ PHÁP VÀ KÍNH NGỮ')),
          ...lesson.grammar.asMap().entries.map((entry) => _noteTile(entry.key + 1, entry.value)),
          const SizedBox(height: 14),
          _sectionTitle(minamiTr('HỘI THOẠI CÔNG SỞ')),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(15), border: Border.all(color: const Color(0xFFE8E5E2))),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              for (final line in lesson.dialogue) Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Container(width: 54, padding: const EdgeInsets.symmetric(vertical: 4), decoration: BoxDecoration(color: const Color(0xFFE8EDF1), borderRadius: BorderRadius.circular(7)), child: Text(line.speaker, textAlign: TextAlign.center, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700))),
                  const SizedBox(width: 8),
                  Expanded(child: Text(line.text, style: const TextStyle(fontSize: 13, height: 1.55))),
                  IconButton(visualDensity: VisualDensity.compact, onPressed: () => _speak(line.text), icon: const Icon(Icons.volume_up_rounded, size: 18)),
                ]),
              ),
              Align(alignment: Alignment.centerRight, child: TextButton.icon(onPressed: () => _speak(lesson.dialogue.map((line) => line.text).join('。')), icon: const Icon(Icons.play_arrow_rounded), label: Text(minamiTr('Nghe toàn bộ hội thoại')))),
            ]),
          ),
          const SizedBox(height: 14),
          _sectionTitle(minamiTr('ĐỌC HIỂU · VĂN BẢN CÔNG VIỆC')),
          _textPanel(lesson.reading),
          const SizedBox(height: 7),
          _textPanel(lesson.readingVi, muted: true),
          const SizedBox(height: 14),
          _sectionTitle(minamiTr('LUYỆN TẬP THEO 3 PHẦN BJT')),
          for (var i = 0; i < lesson.questions.length; i++) _questionCard(i, lesson.questions[i]),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: _submitted ? null : _submit,
            icon: const Icon(Icons.task_alt_rounded),
            label: Text(_submitted ? minamiTrf('Đã chấm: {correct}/{total}', {'correct': correct, 'total': lesson.questions.length}) : minamiTr('Nộp bài và xem kết quả')),
            style: FilledButton.styleFrom(backgroundColor: const Color(0xFF34495A), padding: const EdgeInsets.symmetric(vertical: 14)),
          ),
          if (_submitted) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(color: const Color(0xFFEAF2ED), borderRadius: BorderRadius.circular(13)),
              child: Text(correct == lesson.questions.length ? minamiTr('Xuất sắc! Bạn đã hoàn thành bài học.') : minamiTrf('Bạn trả lời đúng {correct}/{total} câu. Hãy xem giải thích và ôn lại nhé.', {'correct': correct, 'total': lesson.questions.length}), style: const TextStyle(fontWeight: FontWeight.w700, height: 1.4)),
            ),
            if (correct == lesson.questions.length) Padding(padding: const EdgeInsets.only(top: 8), child: Text(minamiTr('Đã lưu tiến độ hoàn thành bài học.'), style: const TextStyle(color: Color(0xFF267447), fontSize: 12))),
          ],
        ],
      ),
    );
  }

  Widget _sectionTitle(String text) => Padding(
    padding: const EdgeInsets.only(bottom: 9),
    child: Text(text, style: const TextStyle(fontSize: 11, letterSpacing: .8, fontWeight: FontWeight.w800, color: Color(0xFF77716E))),
  );

  Widget _noteTile(int number, String text) => Container(
    margin: const EdgeInsets.only(bottom: 7),
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(11), border: Border.all(color: const Color(0xFFECE8E4))),
    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      CircleAvatar(radius: 12, backgroundColor: const Color(0xFFE8EDF1), child: Text('$number', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: Color(0xFF34495A)))),
      const SizedBox(width: 9),
      Expanded(child: Text(text, style: const TextStyle(fontSize: 12.5, height: 1.5))),
    ]),
  );

  Widget _textPanel(String text, {bool muted = false}) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(13),
    decoration: BoxDecoration(color: muted ? const Color(0xFFF1EFEC) : Colors.white, borderRadius: BorderRadius.circular(12), border: Border.all(color: const Color(0xFFE8E5E2))),
    child: Text(text, style: TextStyle(fontSize: 13, height: 1.65, color: muted ? const Color(0xFF686868) : const Color(0xFF292929))),
  );

  Widget _questionCard(int index, _BjtQuestion question) {
    final selected = _answers[index];
    final isCorrect = selected == question.answer;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(13), border: Border.all(color: const Color(0xFFE8E5E2))),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(question.section, style: const TextStyle(fontSize: 10, letterSpacing: .8, color: Color(0xFF687B8B), fontWeight: FontWeight.w800)),
        const SizedBox(height: 5),
        Text('${index + 1}. ${question.question}', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, height: 1.45)),
        const SizedBox(height: 5),
        for (var option = 0; option < question.options.length; option++)
          Material(
            color: Colors.transparent,
            child: RadioListTile<int>(
            value: option,
            groupValue: selected,
            onChanged: _submitted ? null : (value) => setState(() => _answers[index] = value!),
            dense: true,
            contentPadding: EdgeInsets.zero,
            visualDensity: VisualDensity.compact,
            title: Text(question.options[option], style: const TextStyle(fontSize: 12.5)),
            ),
          ),
        if (_submitted) Container(
          width: double.infinity,
          padding: const EdgeInsets.all(9),
          decoration: BoxDecoration(color: isCorrect ? const Color(0xFFEAF2ED) : const Color(0xFFF8ECEA), borderRadius: BorderRadius.circular(9)),
          child: Text('${isCorrect ? minamiTr('Chính xác') : minamiTrf('Đáp án: {answer}', {'answer': question.options[question.answer]})} · ${question.explanation}', style: const TextStyle(fontSize: 11.5, height: 1.4)),
        ),
      ]),
    );
  }
}

class _BjtLesson {
  const _BjtLesson({required this.id, required this.title, required this.stage, required this.goal, required this.vocabulary, required this.grammar, required this.dialogue, required this.reading, required this.readingVi, required this.questions});

  final String id, title, stage, goal, reading, readingVi;
  final List<_BjtWord> vocabulary;
  final List<String> grammar;
  final List<_BjtDialogueLine> dialogue;
  final List<_BjtQuestion> questions;

  factory _BjtLesson.fromJson(Map<String, dynamic> json) => _BjtLesson(
    id: json['id'] as String,
    title: json['title'] as String,
    stage: json['stage'] as String,
    goal: json['goal'] as String,
    vocabulary: (json['vocabulary'] as List<dynamic>).map((item) => _BjtWord.fromJson(item as Map<String, dynamic>)).toList(),
    grammar: (json['grammar'] as List<dynamic>).cast<String>(),
    dialogue: (json['dialogue'] as List<dynamic>).map((item) => _BjtDialogueLine.fromJson(item as Map<String, dynamic>)).toList(),
    reading: json['reading'] as String,
    readingVi: json['readingVi'] as String,
    questions: (json['questions'] as List<dynamic>).map((item) => _BjtQuestion.fromJson(item as Map<String, dynamic>)).toList(),
  );
}

class _BjtWord {
  const _BjtWord({required this.word, required this.reading, required this.meaning});
  final String word, reading, meaning;
  factory _BjtWord.fromJson(Map<String, dynamic> json) => _BjtWord(word: json['word'] as String, reading: json['reading'] as String, meaning: json['meaning'] as String);
}

class _BjtDialogueLine {
  const _BjtDialogueLine({required this.speaker, required this.text});
  final String speaker, text;
  factory _BjtDialogueLine.fromJson(Map<String, dynamic> json) => _BjtDialogueLine(speaker: json['speaker'] as String, text: json['text'] as String);
}

class _BjtQuestion {
  const _BjtQuestion({required this.section, required this.question, required this.options, required this.answer, required this.explanation});
  final String section, question, explanation;
  final List<String> options;
  final int answer;
  factory _BjtQuestion.fromJson(Map<String, dynamic> json) => _BjtQuestion(section: json['section'] as String, question: json['question'] as String, options: (json['options'] as List<dynamic>).cast<String>(), answer: json['answer'] as int, explanation: json['explanation'] as String);
}
