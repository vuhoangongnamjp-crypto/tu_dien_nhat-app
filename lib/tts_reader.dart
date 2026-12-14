import 'package:flutter/material.dart';
import 'package:flutter_tts/flutter_tts.dart';

class TtsReader {
  static final FlutterTts _tts = FlutterTts();

  static Future<void> stop() async {
    try { await _tts.stop(); } catch (_) {}
  }

  static Future<void> speak(String text, {required String langCode, double rate = 0.5}) async {
    final t = text.trim();
    if (t.isEmpty) return;
    try {
      await _tts.stop();
      await _tts.setLanguage(langCode);
      await _tts.setSpeechRate(rate);
      await _tts.speak(t);
    } catch (_) {}
  }

  static Future<void> speakJapanese(String text) => speak(text, langCode: 'ja-JP', rate: 0.48);
  static Future<void> speakVietnamese(String text) => speak(text, langCode: 'vi-VN', rate: 0.52);
}

class TtsControlsBar extends StatelessWidget {
  final String japaneseText;
  final String vietnameseText;
  final String? exampleJapanese;
  final String? exampleVietnamese;

  const TtsControlsBar({
    super.key,
    required this.japaneseText,
    required this.vietnameseText,
    this.exampleJapanese,
    this.exampleVietnamese,
  });

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        OutlinedButton.icon(
          onPressed: () => TtsReader.speakJapanese(japaneseText),
          icon: const Icon(Icons.volume_up, size: 18),
          label: const Text('Đọc từ/Kanji (JP)'),
        ),
        OutlinedButton.icon(
          onPressed: () => TtsReader.speakVietnamese(vietnameseText),
          icon: const Icon(Icons.record_voice_over, size: 18),
          label: const Text('Đọc nghĩa (VI)'),
        ),
        if (exampleJapanese != null && exampleJapanese!.trim().isNotEmpty)
          OutlinedButton.icon(
            onPressed: () => TtsReader.speakJapanese(exampleJapanese!),
            icon: const Icon(Icons.translate, size: 18),
            label: const Text('Ví dụ (JP)'),
          ),
        if (exampleVietnamese != null && exampleVietnamese!.trim().isNotEmpty)
          OutlinedButton.icon(
            onPressed: () => TtsReader.speakVietnamese(exampleVietnamese!),
            icon: const Icon(Icons.subtitles, size: 18),
            label: const Text('Ví dụ (VI)'),
          ),
        IconButton(
          tooltip: 'Dừng đọc',
          onPressed: () { TtsReader.stop(); },
          icon: const Icon(Icons.stop_circle_outlined),
        ),
      ],
    );
  }
}
