import 'package:material_ui/material_ui.dart';
import '../models/dokkai_clean_item.dart';
import '../services/dokkai_loader.dart';
import '../tts_reader.dart';

class DokkaiScreen extends StatefulWidget {
  const DokkaiScreen({super.key, this.level = 'N3'});

  final String level;

  @override
  State<DokkaiScreen> createState() => _DokkaiScreenState();
}

class _DokkaiScreenState extends State<DokkaiScreen> {
  final DokkaiLoader _loader = DokkaiLoader();
  late Future<List<DokkaiCleanItem>> _futureItems;
  int _selectedIndex = 0;
  late String _selectedLevel;
  bool _showTranslation = false;
  final Map<int, int> _selectedAnswers = {};
  bool _isSubmitted = false;

  @override
  void initState() {
    super.initState();
    _selectedLevel = widget.level;
    _futureItems = _loader.loadItems(level: _selectedLevel, syncFromGithub: false);
  }

  void _changeLevel(String level) {
    if (level == _selectedLevel) return;
    setState(() {
      _selectedLevel = level;
      _selectedIndex = 0;
      _selectedAnswers.clear();
      _isSubmitted = false;
      _showTranslation = false;
      _futureItems = _loader.loadItems(level: level, syncFromGithub: false);
    });
  }

  void _refresh({bool syncFromGithub = true}) {
    setState(() {
      _selectedAnswers.clear();
      _isSubmitted = false;
      _futureItems = _loader.loadItems(level: _selectedLevel, syncFromGithub: syncFromGithub);
    });
  }

  void _selectLesson(int newIndex) {
    setState(() {
      _selectedIndex = newIndex;
      _showTranslation = false;
      _selectedAnswers.clear();
      _isSubmitted = false;
    });
  }

  bool _hasValidAnswerKey(DokkaiCleanItem item) {
    if (item.questions.isEmpty || item.answerKey.length != item.questions.length) {
      return false;
    }
    for (var i = 0; i < item.questions.length; i++) {
      final validIndexes = item.questions[i].options.map((option) => option.index).toSet();
      if (!validIndexes.contains(item.answerKey[i])) return false;
    }
    return true;
  }

  int _scoreFor(DokkaiCleanItem item) {
    var score = 0;
    for (var i = 0; i < item.questions.length; i++) {
      if (_selectedAnswers[i] == item.answerKey[i]) score++;
    }
    return score;
  }

  void _submitAnswers(DokkaiCleanItem item) {
    if (_selectedAnswers.length != item.questions.length) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Bạn hãy trả lời tất cả câu hỏi trước khi nộp bài.')),
      );
      return;
    }
    if (!_hasValidAnswerKey(item)) return;
    setState(() => _isSubmitted = true);
  }

  void _resetAnswers() {
    setState(() {
      _selectedAnswers.clear();
      _isSubmitted = false;
    });
  }


  Widget _buildSpeakingPractice(DokkaiCleanItem item) {
    final practice = item.speakingPractice!;
    return Card(
      elevation: 0,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              children: [
                Icon(Icons.record_voice_over_rounded),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Luyện giao tiếp N3 · Tình huống thực tế',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(practice.scenarioVi, style: const TextStyle(height: 1.5)),
            const SizedBox(height: 12),
            const Text('Hội thoại mẫu', style: TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 6),
            SelectableText(
              practice.dialogueJp,
              style: const TextStyle(fontSize: 16, height: 1.8),
            ),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: () => TtsReader.speakJapanese(
                  practice.dialogueJp.replaceAll(RegExp(r'[AB]：'), ''),
                  keyId: 'n3_speaking_${item.id}',
                ),
                icon: const Icon(Icons.volume_up_rounded),
                label: const Text('Nghe hội thoại'),
              ),
            ),
            ExpansionTile(
              tilePadding: EdgeInsets.zero,
              title: const Text('Xem bản dịch và cụm từ hữu ích'),
              children: [
                Align(
                  alignment: Alignment.centerLeft,
                  child: Text(practice.dialogueVi, style: const TextStyle(height: 1.6)),
                ),
                const SizedBox(height: 10),
                for (final phrase in practice.keyPhrases)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(phrase.japanese, style: const TextStyle(fontWeight: FontWeight.w600)),
                    subtitle: Text('${phrase.reading}\\n${phrase.meaningVi}'),
                  ),
              ],
            ),
            const Divider(),
            const Text('Đến lượt bạn', style: TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 4),
            Text(practice.challengeVi, style: const TextStyle(height: 1.5)),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Đọc hiểu $_selectedLevel (Dokkai)'),
        actions: [
          IconButton(
            tooltip: 'Bật/tắt bản dịch tiếng Việt',
            icon: Icon(
              _showTranslation ? Icons.translate : Icons.translate_outlined,
            ),
            onPressed: () =>
                setState(() => _showTranslation = !_showTranslation),
          ),
          IconButton(
            tooltip: 'Đồng bộ dữ liệu từ GitHub',
            icon: const Icon(Icons.sync),
            onPressed: () => _refresh(syncFromGithub: true),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    'Chọn cấp độ đọc hiểu',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: ['N1', 'N2', 'N3'].map((level) {
                    return ChoiceChip(
                      label: Text('JLPT $level'),
                      selected: _selectedLevel == level,
                      onSelected: (_) => _changeLevel(level),
                    );
                  }).toList(),
                ),
                const Text(
                  'Hiện có kho bài đọc N1, N2 và N3. Các cấp N4–N5 sẽ được hiển thị khi dữ liệu được bổ sung.',
                  style: TextStyle(fontSize: 11, color: Colors.black54),
                ),
              ],
            ),
          ),
          Expanded(
            child: FutureBuilder<List<DokkaiCleanItem>>(
              future: _futureItems,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text('Lỗi tải dữ liệu: ${snapshot.error}'),
                    const SizedBox(height: 12),
                    ElevatedButton(
                      onPressed: () => _refresh(syncFromGithub: false),
                      child: const Text('Thử đọc dữ liệu offline'),
                    ),
                  ],
                ),
              ),
            );
          }

          final items = snapshot.data ?? [];
          if (items.isEmpty) {
            return const Center(child: Text('Chưa có bài đọc hiểu nào.'));
          }

          final safeIndex = _selectedIndex.clamp(0, items.length - 1);
          final current = items[safeIndex];

          return Column(
            children: [
              SizedBox(
                height: 52,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  itemCount: items.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 8),
                  itemBuilder: (context, idx) {
                    final item = items[idx];
                    final isSelected = idx == safeIndex;
                    return ChoiceChip(
                      label: Text('${item.id}. ${item.title}'),
                      selected: isSelected,
                      onSelected: (_) => _selectLesson(idx),
                    );
                  },
                ),
              ),
              const Divider(height: 1),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    Text(
                      'Bài ${current.id} — ${current.title}',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(height: 12),
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: SelectableText(
                          current.passageJp,
                          style: const TextStyle(fontSize: 16, height: 1.7),
                        ),
                      ),
                    ),
                    if (_showTranslation &&
                        current.translationVi.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      Card(
                        color: Theme.of(context)
                            .colorScheme
                            .surfaceContainerHighest,
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Bản dịch tiếng Việt',
                                style: TextStyle(fontWeight: FontWeight.bold),
                              ),
                              const SizedBox(height: 6),
                              SelectableText(
                                current.translationVi,
                                style:
                                    const TextStyle(fontSize: 15, height: 1.6),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 16),
                    if (current.notesVi.trim().isNotEmpty) ...[
                      const SizedBox(height: 16),
                      Card(
                        elevation: 0,
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Từ vựng và ngữ pháp trọng tâm N3',
                                style: TextStyle(fontWeight: FontWeight.bold),
                              ),
                              const SizedBox(height: 8),
                              SelectableText(
                                current.notesVi.replaceAll('**', ''),
                                style: const TextStyle(height: 1.65),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                    if (current.speakingPractice != null) ...[
                      const SizedBox(height: 16),
                      _buildSpeakingPractice(current),
                    ],
                    const SizedBox(height: 16),
                    ...List.generate(current.questions.length, (qIdx) {
                      final q = current.questions[qIdx];
                      final picked = _selectedAnswers[qIdx];
                      return Card(
                        margin: const EdgeInsets.only(bottom: 12),
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: RadioGroup<int>(
                            groupValue: picked,
                            onChanged: (val) {
                              if (val != null && !_isSubmitted) {
                                setState(() => _selectedAnswers[qIdx] = val);
                              }
                            },
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  q.question,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 15,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                ...q.options.map((opt) {
                                  final isPicked = picked == opt.index;
                                  final isCorrectOption = _isSubmitted &&
                                      current.answerKey.length == current.questions.length &&
                                      current.answerKey[qIdx] == opt.index;
                                  final isWrongPick = _isSubmitted && isPicked && !isCorrectOption;
                                  return ListTile(
                                    dense: true,
                                    contentPadding: EdgeInsets.zero,
                                    leading: Radio<int>(value: opt.index),
                                    title: Text('${opt.index}. ${opt.text}'),
                                    tileColor: isCorrectOption
                                        ? Colors.green.withValues(alpha: 0.12)
                                        : isWrongPick
                                            ? Colors.red.withValues(alpha: 0.12)
                                            : isPicked
                                                ? Theme.of(context).colorScheme.primaryContainer.withValues(alpha: 0.35)
                                                : null,
                                    onTap: _isSubmitted
                                        ? null
                                        : () => setState(() => _selectedAnswers[qIdx] = opt.index),
                                  );
                                }),
                                if (_isSubmitted && q.explanationVi.isNotEmpty) ...[
                                  const SizedBox(height: 8),
                                  Container(
                                    width: double.infinity,
                                    padding: const EdgeInsets.all(10),
                                    decoration: BoxDecoration(
                                      color: Theme.of(context).colorScheme.surfaceContainerHighest,
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Text('Giải thích: ${q.explanationVi}'),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                      );
                    }),
                    if (current.questions.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      if (!_hasValidAnswerKey(current))
                        Card(
                          child: const Padding(
                            padding: EdgeInsets.all(14),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Icon(Icons.info_outline, color: Colors.orange),
                                SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    'Đáp án chuẩn của bài này đang được kiểm tra. Bạn vẫn có thể luyện đọc và chọn đáp án, nhưng chức năng chấm điểm sẽ mở khi dữ liệu được xác minh.',
                                  ),
                                ),
                              ],
                            ),
                          ),
                        )
                      else ...[
                        if (_isSubmitted)
                          Card(
                            child: Padding(
                              padding: const EdgeInsets.all(14),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Kết quả: ${_scoreFor(current)}/${current.questions.length} câu đúng',
                                    style: Theme.of(context).textTheme.titleMedium,
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    'Tỷ lệ đúng: ${(_scoreFor(current) * 100 / current.questions.length).round()}%',
                                  ),
                                ],
                              ),
                            ),
                          ),
                        Row(
                          children: [
                            Expanded(
                              child: ElevatedButton.icon(
                                onPressed: _isSubmitted ||
                                        _selectedAnswers.length != current.questions.length
                                    ? null
                                    : () => _submitAnswers(current),
                                icon: const Icon(Icons.check_circle_outline),
                                label: const Text('Nộp bài và chấm điểm'),
                              ),
                            ),
                            if (_isSubmitted) ...[
                              const SizedBox(width: 8),
                              IconButton(
                                tooltip: 'Làm lại bài',
                                onPressed: _resetAnswers,
                                icon: const Icon(Icons.refresh),
                              ),
                            ],
                          ],
                        ),
                      ],
                    ],
                  ],
                ),
              ),
            ],
          );
            },
          ),
        ),
      ],
      ),
    );
  }
}
