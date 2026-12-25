import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;

import '../tts_reader.dart';

/// Additive Japanese speaking/writing practice based on an existing reading.
class MinamiJapaneseFourSkillsScreen extends StatefulWidget {
  const MinamiJapaneseFourSkillsScreen({
    super.key,
    required this.level,
    required this.title,
    required this.passage,
    required this.translation,
  });

  final String level;
  final String title;
  final String passage;
  final String translation;

  @override
  State<MinamiJapaneseFourSkillsScreen> createState() =>
      _MinamiJapaneseFourSkillsScreenState();
}

class _MinamiJapaneseFourSkillsScreenState
    extends State<MinamiJapaneseFourSkillsScreen> {
  final stt.SpeechToText _speech = stt.SpeechToText();
  final TextEditingController _writingController = TextEditingController();
  bool _speechInitialized = false;
  bool _speechAvailable = false;
  bool _listening = false;
  bool _showTranslation = false;
  String _recognized = '';
  String? _notice;

  Future<void> _startSpeakingPractice() async {
    if (!_speechInitialized) {
      _speechInitialized = true;
      try {
        _speechAvailable = await _speech.initialize(
          onStatus: (status) {
            if (mounted) setState(() => _listening = status == 'listening');
          },
          onError: (error) {
            if (mounted) {
              setState(() {
                _listening = false;
                _notice = 'Không thể nhận diện giọng nói: ${error.errorMsg}';
              });
            }
          },
        );
      } catch (_) {
        _speechAvailable = false;
      }
    }
    if (!mounted) return;
    if (!_speechAvailable) {
      setState(() => _notice =
          'Thiết bị hoặc trình duyệt chưa hỗ trợ nhận diện tiếng Nhật. Bạn vẫn có thể nghe và luyện đọc theo bài.');
      return;
    }
    if (_listening) {
      await _speech.stop();
      if (mounted) setState(() => _listening = false);
      return;
    }
    await TtsReader.stop();
    setState(() {
      _recognized = '';
      _notice = 'Hãy đọc đoạn tiếng Nhật thành tiếng.';
      _listening = true;
    });
    try {
      await _speech.listen(
        localeId: kIsWeb ? 'ja-JP' : 'ja_JP',
        listenFor: const Duration(seconds: 30),
        pauseFor: const Duration(seconds: 4),
        onResult: (result) {
          if (mounted) setState(() => _recognized = result.recognizedWords);
        },
      );
    } catch (error) {
      if (mounted) {
        setState(() {
          _listening = false;
          _notice = 'Không khởi động được micro: $error';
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
    return Scaffold(
      appBar: AppBar(title: Text('Luyện 4 kỹ năng ${widget.level}')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(widget.title,
              style: const TextStyle(fontSize: 19, fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          const Text(
            'Luyện nghe – nói – đọc – viết từ bài đọc hiện có. '
            'Nhận diện giọng nói chỉ hỗ trợ tự luyện, không thay thế đánh giá của giáo viên.',
            style: TextStyle(height: 1.5),
          ),
          const SizedBox(height: 16),
          const Text('1. NGHE · 聴解',
              style: TextStyle(fontWeight: FontWeight.bold, letterSpacing: 0.8)),
          const SizedBox(height: 8),
          const Text('Nghe toàn bài, chú ý ngữ điệu và cách ngắt câu.'),
          FilledButton.tonalIcon(
            onPressed: () async {
              if (_listening) {
                await _speech.stop();
                if (mounted) setState(() => _listening = false);
              }
              await TtsReader.speak(
                widget.passage,
                langCode: 'ja-JP',
                keyId: 'ja_four_skills_${widget.level}_${widget.title}',
              );
            },
            icon: const Icon(Icons.volume_up_rounded),
            label: const Text('Nghe bài đọc tiếng Nhật'),
          ),
          const SizedBox(height: 16),
          const Text('2. NÓI · 会話・発話',
              style: TextStyle(fontWeight: FontWeight.bold, letterSpacing: 0.8)),
          const SizedBox(height: 8),
          const Text('Đọc lại nội dung bằng tiếng Nhật, sau đó xem phần nhận diện để tự đối chiếu.'),
          FilledButton.tonalIcon(
            onPressed: _startSpeakingPractice,
            icon: Icon(_listening ? Icons.stop : Icons.mic),
            label: Text(_listening ? 'Dừng ghi nhận' : 'Luyện nói bằng micro'),
          ),
          if (_notice != null || _recognized.isNotEmpty)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (_notice != null) Text(_notice!),
                    if (_recognized.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      const Text('Nội dung nhận diện:',
                          style: TextStyle(fontWeight: FontWeight.bold)),
                      Text(_recognized, style: const TextStyle(fontSize: 17)),
                    ],
                  ],
                ),
              ),
            ),
          const SizedBox(height: 16),
          const Text('3. ĐỌC · 読解',
              style: TextStyle(fontWeight: FontWeight.bold, letterSpacing: 0.8)),
          const SizedBox(height: 8),
          SelectableText(widget.passage,
              style: const TextStyle(fontSize: 16, height: 1.8)),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Hiện bản dịch tiếng Việt'),
            value: _showTranslation,
            onChanged: (value) => setState(() => _showTranslation = value),
          ),
          if (_showTranslation)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Text(widget.translation,
                    style: const TextStyle(height: 1.6)),
              ),
            ),
          const SizedBox(height: 16),
          const Text('4. VIẾT · 作文',
              style: TextStyle(fontWeight: FontWeight.bold, letterSpacing: 0.8)),
          const SizedBox(height: 8),
          const Text('Viết tóm tắt bài đọc hoặc nêu ý kiến của bạn bằng tiếng Nhật.'),
          TextField(
            controller: _writingController,
            minLines: 4,
            maxLines: 8,
            decoration: const InputDecoration(
              border: OutlineInputBorder(),
              hintText: '日本語で書いてみましょう…',
            ),
          ),
          const SizedBox(height: 10),
          const Text(
            'Bản đầu tiên cung cấp môi trường luyện tập. Chấm phát âm, chấm bài viết theo rubric JLPT và đề thi nói/viết chuyên sâu sẽ được bổ sung ở các giai đoạn tiếp theo.',
            style: TextStyle(fontSize: 12, color: Colors.black54, height: 1.5),
          ),
        ],
      ),
    );
  }
}
