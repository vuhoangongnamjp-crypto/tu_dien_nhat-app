import 'dart:convert';
import 'dart:math';
import 'package:flutter/services.dart' show rootBundle;
import 'package:material_ui/material_ui.dart';

class _PracticeOption {
  final String id;
  final String text;
  const _PracticeOption(this.id, this.text);
  factory _PracticeOption.fromJson(Map<String, dynamic> j) =>
      _PracticeOption((j['id'] ?? '').toString(), (j['text'] ?? '').toString());
}

class _PracticeQuestion {
  final String id, question, answerId, explanation;
  final List<_PracticeOption> options;
  const _PracticeQuestion(this.id, this.question, this.answerId, this.explanation, this.options);
  factory _PracticeQuestion.fromJson(Map<String, dynamic> j) => _PracticeQuestion(
    (j['id'] ?? '').toString(),
    (j['question'] ?? '').toString(),
    (j['answer_id'] ?? '').toString(),
    (j['explanation'] ?? '').toString(),
    (j['options'] as List<dynamic>? ?? []).whereType<Map>()
      .map((e) => _PracticeOption.fromJson(Map<String, dynamic>.from(e))).toList(),
  );
}

class _PracticeExam {
  final String id, level, title;
  final List<_PracticeQuestion> questions;
  const _PracticeExam(this.id, this.level, this.title, this.questions);
  factory _PracticeExam.fromJson(Map<String, dynamic> j) => _PracticeExam(
    (j['id'] ?? '').toString(),
    (j['level'] ?? '').toString().toUpperCase(),
    (j['title'] ?? 'Đề luyện tập').toString(),
    (j['questions'] as List<dynamic>? ?? []).whereType<Map>()
      .map((e) => _PracticeQuestion.fromJson(Map<String, dynamic>.from(e))).toList(),
  );
}

class JlptPracticeScreen extends StatefulWidget {
  const JlptPracticeScreen({super.key});
  @override
  State<JlptPracticeScreen> createState() => _JlptPracticeScreenState();
}

class _JlptPracticeScreenState extends State<JlptPracticeScreen> {
  static const levels = ['N5', 'N4', 'N3', 'N2', 'N1'];
  String level = 'N5';
  bool loading = true, submitted = false;
  String? error;
  List<_PracticeExam> exams = [];
  _PracticeExam? active;
  List<_PracticeQuestion> session = [];
  final Map<String, String> answers = {};

  @override
  void initState() { super.initState(); load(); }

  Future<void> load() async {
    try {
      final raw = await rootBundle.loadString('assets/jlpt_quiz.json');
      final data = jsonDecode(raw);
      if (data is! List) throw const FormatException('Ngân hàng đề phải là danh sách.');
      final result = data.whereType<Map>()
        .map((e) => _PracticeExam.fromJson(Map<String, dynamic>.from(e)))
        .where((e) => levels.contains(e.level) && e.questions.isNotEmpty).toList();
      if (!mounted) return;
      setState(() { exams = result; loading = false; });
    } catch (e) {
      if (!mounted) return;
      setState(() { error = e.toString(); loading = false; });
    }
  }

  bool valid(_PracticeQuestion q) => q.id.isNotEmpty && q.question.trim().isNotEmpty &&
    q.options.length >= 2 && q.answerId.isNotEmpty &&
    q.options.any((o) => o.id == q.answerId) &&
    q.options.every((o) => o.id.isNotEmpty && o.text.trim().isNotEmpty);

  void start(_PracticeExam exam) {
    final random = Random();
    final shuffled = List<_PracticeQuestion>.from(exam.questions)..shuffle(random);
    setState(() {
      active = exam;
      session = shuffled.map((q) {
        final options = List<_PracticeOption>.from(q.options)..shuffle(random);
        return _PracticeQuestion(q.id, q.question, q.answerId, q.explanation, options);
      }).toList();
      answers.clear();
      submitted = false;
    });
  }

  int get score => session.where((q) => answers[q.id] == q.answerId).length;

  @override
  Widget build(BuildContext context) {
    if (loading) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    if (error != null) return Scaffold(
      appBar: AppBar(title: const Text('Luyện đề JLPT')),
      body: Center(child: Padding(padding: const EdgeInsets.all(20), child: Text('Lỗi tải ngân hàng đề: ' + error!))),
    );
    if (active != null) return buildExam();
    final available = exams.where((e) => e.level == level).toList();
    return Scaffold(
      appBar: AppBar(title: const Text('Luyện đề JLPT')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        Text('Chọn cấp độ', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 10),
        Wrap(spacing: 8, children: levels.map((v) => ChoiceChip(
          label: Text(v), selected: level == v,
          onSelected: (_) => setState(() => level = v),
        )).toList()),
        const SizedBox(height: 20),
        Text('Đề luyện tập ' + level, style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 10),
        if (available.isEmpty) Card(child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(children: [
            const Icon(Icons.library_add, size: 38),
            const SizedBox(height: 10),
            Text('Chưa có đề ' + level, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 6),
            const Text('Khu vực đã sẵn sàng. Đề tự biên soạn hoặc được cấp phép sẽ xuất hiện tại đây khi được bổ sung.'),
          ]),
        )) else ...available.map((e) => Card(child: ListTile(
          leading: const Icon(Icons.assignment_outlined),
          title: Text(e.title), subtitle: Text(e.questions.length.toString() + ' câu hỏi'),
          trailing: const Icon(Icons.chevron_right), onTap: () => start(e),
        ))),
      ]),
    );
  }

  Widget buildExam() {
    final exam = active!;
    final allValid = session.every(valid);
    return Scaffold(
      appBar: AppBar(
        title: Text(exam.level + ' · ' + exam.title),
        leading: IconButton(icon: const Icon(Icons.arrow_back), onPressed: () => setState(() {
          active = null; session = []; answers.clear(); submitted = false;
        })),
      ),
      body: Column(children: [
        if (submitted) Padding(padding: const EdgeInsets.all(12), child: Card(child: ListTile(
          leading: const Icon(Icons.emoji_events_outlined),
          title: Text('Kết quả: ' + score.toString() + ' / ' + session.length.toString() + ' câu đúng'),
          subtitle: Text('Tỷ lệ: ' + (score * 100 / session.length).round().toString() + '%'),
        ))),
        Expanded(child: ListView.builder(
          padding: const EdgeInsets.all(12), itemCount: session.length,
          itemBuilder: (context, i) {
            final q = session[i];
            final picked = answers[q.id];
            return Card(margin: const EdgeInsets.only(bottom: 12), child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Câu ' + (i + 1).toString() + '. ' + q.question,
                  style: const TextStyle(fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                ...q.options.map((o) {
                  final correct = submitted && o.id == q.answerId;
                  final wrong = submitted && picked == o.id && !correct;
                  return RadioListTile<String>(
                    value: o.id, groupValue: picked, contentPadding: EdgeInsets.zero,
                    title: Text(o.text),
                    tileColor: correct ? Colors.green.withValues(alpha: 0.12)
                      : wrong ? Colors.red.withValues(alpha: 0.12) : null,
                    onChanged: submitted ? null : (v) {
                      if (v != null) setState(() => answers[q.id] = v);
                    },
                  );
                }),
                if (submitted && q.explanation.isNotEmpty)
                  Padding(padding: const EdgeInsets.only(top: 8), child: Text('Giải thích: ' + q.explanation)),
              ]),
            ));
          },
        )),
        SafeArea(child: Padding(padding: const EdgeInsets.all(12), child: SizedBox(
          width: double.infinity,
          child: submitted
            ? OutlinedButton.icon(onPressed: () => setState(() {
                active = null; session = []; answers.clear(); submitted = false;
              }), icon: const Icon(Icons.list_alt), label: const Text('Về danh sách đề'))
            : ElevatedButton.icon(
                onPressed: !allValid || answers.length != session.length
                  ? null : () => setState(() => submitted = true),
                icon: const Icon(Icons.check_circle_outline),
                label: const Text('Nộp bài và chấm điểm'),
              ),
        ))),
      ]),
    );
  }
}
