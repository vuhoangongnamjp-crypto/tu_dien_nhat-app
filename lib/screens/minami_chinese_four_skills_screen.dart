import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;

import '../tts_reader.dart';

/// Additive practice surface: existing lesson vocabulary, examples and quiz
/// remain untouched. Speech recognition is optional and never blocks study.
class MinamiChineseFourSkillsScreen extends StatefulWidget {
  const MinamiChineseFourSkillsScreen({
    super.key,
    required this.lessonTitle,
    required this.vocabulary,
    required this.examples,
  });

  final String lessonTitle;
  final List<Map<String, String>> vocabulary;
  final List<Map<String, String>> examples;

  @override
  State<MinamiChineseFourSkillsScreen> createState() =>
      _MinamiChineseFourSkillsScreenState();
}

class _MinamiChineseFourSkillsScreenState
    extends State<MinamiChineseFourSkillsScreen> {
  final stt.SpeechToText _speech = stt.SpeechToText();
  final TextEditingController _writingController = TextEditingController();
  bool _speechAvailable = false;
  bool _speechInitialized = false;
  String _activeTarget = '';
  bool _listening = false;
  bool _showReadingMeaning = false;
  String _recognized = '';
  String? _speechMessage;

  Future<void> _initializeSpeech() async {
    _speechInitialized = true;
    try {
      final available = await _speech.initialize(
        onStatus: (status) {
          if (!mounted) return;
          setState(() => _listening = status == 'listening');
        },
        onError: (error) {
          if (!mounted) return;
          setState(() {
            _listening = false;
            _speechMessage = 'Không thể nhận diện giọng nói: ${error.errorMsg}';
          });
        },
      );
      if (mounted) setState(() => _speechAvailable = available);
    } catch (_) {
      if (mounted) setState(() => _speechAvailable = false);
    }
  }

  Future<void> _toggleSpeakingPractice(String target) async {
    if (!_speechInitialized) await _initializeSpeech();
    if (!mounted) return;
    if (!_speechAvailable) {
      setState(() => _speechMessage =
          'Thiết bị hoặc trình duyệt chưa hỗ trợ nhận diện giọng nói. Bạn vẫn có thể luyện nghe, đọc và viết.');
      return;
    }
    if (_listening) {
      await _speech.stop();
      if (mounted) setState(() => _listening = false);
      return;
    }
    await TtsReader.stop();
    setState(() {
      _activeTarget = target;
      _recognized = '';
      _speechMessage = 'Hãy đọc câu tiếng Trung thành tiếng.';
      _listening = true;
    });
    try {
      await _speech.listen(
        localeId: kIsWeb ? 'zh-CN' : 'zh_CN',
        listenFor: const Duration(seconds: 20),
        pauseFor: const Duration(seconds: 3),
        onResult: (result) {
          if (mounted) setState(() => _recognized = result.recognizedWords);
        },
      );
    } catch (error) {
      if (mounted) {
        setState(() {
          _listening = false;
          _speechMessage = 'Không khởi động được micro: $error';
        });
      }
    }
  }

  @override
  void dispose() {
    _speech.cancel();
    _writingController.dispose();
    TtsReader.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final examples = widget.examples;
    final firstExample = examples.isEmpty ? null : examples.first;
    return Scaffold(
      appBar: AppBar(title: const Text('Luyện 4 kỹ năng tiếng Trung')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(widget.lessonTitle,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          const Text(
            'Luyện nghe – nói – đọc – viết dựa trên nội dung bài học. '
            'Phần nhận diện giọng nói hỗ trợ tự luyện, không thay thế giám khảo.',
            style: TextStyle(height: 1.5),
          ),
          const SizedBox(height: 16),
          _sectionTitle('1. NGHE · 听力'),
          const Text('Nghe mẫu câu, chú ý thanh điệu và nhịp câu.'),
          for (var i = 0; i < examples.length; i++)
            Card(
              child: ListTile(
                title: Text(examples[i]['hanzi'] ?? '',
                    style: const TextStyle(fontSize: 21, fontWeight: FontWeight.bold)),
                subtitle: Text(examples[i]['meaningVi'] ?? ''),
                trailing: IconButton(
                  tooltip: 'Nghe câu mẫu',
                  icon: const Icon(Icons.volume_up_rounded),
                  onPressed: () async {
                    if (_listening) {
                      await _speech.stop();
                      if (mounted) setState(() => _listening = false);
                    }
                    await TtsReader.speakChinese(
                      examples[i]['hanzi'] ?? '',
                      keyId: 'four_skills_listen_$i',
                    );
                  },
                ),
              ),
            ),
          const SizedBox(height: 12),
          _sectionTitle('2. NÓI · 口语'),
          const Text('Chọn câu và đọc thành tiếng. So sánh bản nhận diện với câu mẫu; kết quả nhận diện chỉ mang tính tham khảo.'),
          for (var i = 0; i < examples.length; i++)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(examples[i]['hanzi'] ?? '',
                        style: const TextStyle(fontSize: 21, fontWeight: FontWeight.bold)),
                    Text(examples[i]['pinyin'] ?? ''),
                    Text(examples[i]['meaningVi'] ?? ''),
                    Align(
                      alignment: Alignment.centerRight,
                      child: FilledButton.tonalIcon(
                        onPressed: () => _toggleSpeakingPractice(examples[i]['hanzi'] ?? ''),
                        icon: Icon(_listening ? Icons.stop : Icons.mic),
                        label: Text(_listening ? 'Dừng ghi nhận' : 'Luyện nói câu này'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          if (_speechMessage != null || _recognized.isNotEmpty)
            Card(
              color: Theme.of(context).colorScheme.surfaceContainerHighest,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (_speechMessage != null) Text(_speechMessage!),
                    if (_recognized.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      const Text('Nội dung nhận diện được:',
                          style: TextStyle(fontWeight: FontWeight.bold)),
                      Text(_recognized, style: const TextStyle(fontSize: 20)),
                      if (_activeTarget.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Text('Câu mẫu để đối chiếu: $_activeTarget'),
                      ],
                    ],
                    if (!_speechAvailable)
                      const Text('Bạn có thể tiếp tục luyện bằng cách nghe và đọc theo mẫu.'),
                  ],
                ),
              ),
            ),
          const SizedBox(height: 12),
          _sectionTitle('3. ĐỌC · 阅读'),
          const Text('Đọc chữ Hán, sau đó tự kiểm tra cách hiểu bằng bản dịch.'),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Hiện nghĩa tiếng Việt'),
            value: _showReadingMeaning,
            onChanged: (value) => setState(() => _showReadingMeaning = value),
          ),
          for (final example in examples)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(example['hanzi'] ?? '',
                        style: const TextStyle(fontSize: 23, fontWeight: FontWeight.bold)),
                    Text(example['pinyin'] ?? '',
                        style: const TextStyle(color: Color(0xFF1E5A78))),
                    if (_showReadingMeaning) Text(example['meaningVi'] ?? ''),
                  ],
                ),
              ),
            ),
          const SizedBox(height: 12),
          _sectionTitle('4. VIẾT · 写作'),
          const Text('Viết một câu mới sử dụng từ vựng của bài. Tự kiểm tra trật tự từ, lượng từ và dấu câu.'),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: widget.vocabulary.take(8).map((word) => Chip(
              label: Text(word['hanzi'] ?? ''),
            )).toList(),
          ),
          TextField(
            controller: _writingController,
            minLines: 2,
            maxLines: 5,
            decoration: const InputDecoration(
              border: OutlineInputBorder(),
              hintText: 'Nhập câu tiếng Trung bạn tự viết…',
            ),
          ),
          const SizedBox(height: 8),
          if (firstExample != null)
            OutlinedButton.icon(
              onPressed: () => setState(() {
                _writingController.text = firstExample['hanzi'] ?? '';
              }),
              icon: const Icon(Icons.lightbulb_outline),
              label: const Text('Xem câu mẫu để đối chiếu'),
            ),
          const SizedBox(height: 12),
          const Text(
            'Lưu ý: phiên bản đầu tiên hỗ trợ luyện tập và tự đối chiếu. '
            'Chấm điểm phát âm, chấm bài viết theo tiêu chí và đề thi 4 kỹ năng '
            'sẽ được phát triển thành các mô-đun riêng sau khi có bộ dữ liệu chuẩn.',
            style: TextStyle(fontSize: 12, color: Colors.black54, height: 1.5),
          ),
        ],
      ),
    );
  }

  Widget _sectionTitle(String text) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text(text,
            style: const TextStyle(fontWeight: FontWeight.bold, letterSpacing: 0.8)),
      );
}
