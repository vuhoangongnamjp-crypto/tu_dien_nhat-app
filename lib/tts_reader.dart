import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'dart:js_interop' if (dart.library.io) 'package:flutter/material.dart';

@JS('window.speechSynthesis')
external JSObject? get _speechSynthesis;

@JS('SpeechSynthesisUtterance')
external JSObject _createUtterance(JSString text);

@JS()
extension type _SynthExt(JSObject _) implements JSObject {
  external void speak(JSObject utterance);
  external void cancel();
}

@JS()
extension type _UtteranceExt(JSObject _) implements JSObject {
  external set lang(JSString value);
  external set rate(JSNumber value);
}

class TtsReader {
  static void stop() {
    if (!kIsWeb) return;
    try {
      final synth = _speechSynthesis;
      if (synth != null) {
        _SynthExt(synth).cancel();
      }
    } catch (_) {}
  }

  static void speak(String text, {required String langCode, double rate = 0.95}) {
    if (!kIsWeb || text.trim().isEmpty) return;
    try {
      final synth = _speechSynthesis;
      if (synth == null) return;
      final s = _SynthExt(synth);
      s.cancel();
      final utter = _UtteranceExt(_createUtterance(text.toJS));
      utter.lang = langCode.toJS;
      utter.rate = rate.toJS;
      s.speak(utter);
    } catch (_) {}
  }

  static void speakJapanese(String text) => speak(text, langCode: 'ja-JP', rate: 0.92);
  static void speakVietnamese(String text) => speak(text, langCode: 'vi-VN', rate: 1.0);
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
          onPressed: TtsReader.stop,
          icon: const Icon(Icons.stop_circle_outlined),
        ),
      ],
    );
  }
}
