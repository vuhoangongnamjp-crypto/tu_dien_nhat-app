import 'dart:async';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:web/web.dart' as web;

class BilingualTtsHelper {
  static final FlutterTts _tts = FlutterTts();
  static bool _isSpeaking = false;

  static Future<void> speakJaVi({
    required String japaneseText,
    required String vietnameseText,
  }) async {
    if (_isSpeaking) {
      await stop();
      return;
    }

    _isSpeaking = true;
    final cleanVi = vietnameseText
        .replaceAll(RegExp(r'\(.*?\)'), '')
        .replaceAll('Nghĩa:', '')
        .trim();

    if (kIsWeb) {
      await _speakWeb(japaneseText.trim(), cleanVi);
    } else {
      try {
        if (japaneseText.trim().isNotEmpty) {
          await _tts.setLanguage('ja-JP');
          await _tts.setSpeechRate(0.45);
          await _tts.awaitSpeakCompletion(true);
          await _tts.speak(japaneseText.trim());
        }
        if (_isSpeaking && cleanVi.isNotEmpty) {
          await Future.delayed(const Duration(milliseconds: 350));
          await _tts.setLanguage('vi-VN');
          await _tts.setSpeechRate(0.5);
          await _tts.awaitSpeakCompletion(true);
          await _tts.speak(cleanVi);
        }
      } finally {
        _isSpeaking = false;
      }
    }
  }

  static Future<void> _speakWeb(String jaText, String viText) async {
    final synth = web.window.speechSynthesis;
    synth.cancel();

    final voices = synth.getVoices().toDart;
    web.SpeechSynthesisVoice? jaVoice;
    web.SpeechSynthesisVoice? viVoice;

    for (final v in voices) {
      final lang = v.lang.toLowerCase();
      if (jaVoice == null && lang.startsWith('ja')) jaVoice = v;
      if (viVoice == null && lang.startsWith('vi')) viVoice = v;
    }

    Future<void> speakUtterance(
      String text,
      String langCode,
      web.SpeechSynthesisVoice? voice,
      double rate,
    ) {
      if (text.isEmpty || !_isSpeaking) return Future.value();
      final completer = Completer<void>();
      final utter = web.SpeechSynthesisUtterance(text);
      utter.lang = langCode;
      utter.rate = rate;
      if (voice != null) utter.voice = voice;

      utter.onend = ((web.Event _) {
        if (!completer.isCompleted) completer.complete();
      }).toJS;

      utter.onerror = ((web.Event _) {
        if (!completer.isCompleted) completer.complete();
      }).toJS;

      synth.speak(utter);
      return completer.future;
    }

    try {
      await speakUtterance(jaText, 'ja-JP', jaVoice, 0.9);
      if (_isSpeaking && viText.isNotEmpty) {
        await Future.delayed(const Duration(milliseconds: 350));
        await speakUtterance(viText, 'vi-VN', viVoice, 0.95);
      }
    } finally {
      _isSpeaking = false;
    }
  }

  static Future<void> stop() async {
    _isSpeaking = false;
    if (kIsWeb) {
      web.window.speechSynthesis.cancel();
    } else {
      await _tts.stop();
    }
  }
}

class DictionaryItemCard extends StatelessWidget {
  final String level;
  final String category;
  final String furigana;
  final String word;
  final String meaning;
  final VoidCallback onAccountTap;
  final VoidCallback onAdminTap;

  const DictionaryItemCard({
    super.key,
    required this.level,
    required this.category,
    required this.furigana,
    required this.word,
    required this.meaning,
    required this.onAccountTap,
    required this.onAdminTap,
  });

  @override
  Widget build(BuildContext context) {
    final bool isJapanLife = category.toLowerCase().contains('cuộc sống nhật bản') ||
        level.toLowerCase().contains('cuộc sống nhật bản');
    final bool isKanjiOrVocab = category.toLowerCase().contains('từ vựng') ||
        category.toLowerCase().contains('kanji');

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      elevation: 0.5,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: BorderSide(color: Colors.grey.shade200),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      _buildTag(level, Colors.red.shade600, Colors.white),
                      const SizedBox(width: 6),
                      _buildTag(category, Colors.orange.shade50, Colors.orange.shade800),
                    ],
                  ),
                  const SizedBox(height: 8),
                  if (furigana.isNotEmpty)
                    Text(furigana, style: TextStyle(fontSize: 12, color: Colors.red.shade700)),
                  Text(word, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 4),
                  Text('Nghĩa: $meaning', style: TextStyle(fontSize: 14, color: Colors.grey.shade800)),
                ],
              ),
            ),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (isKanjiOrVocab)
                  Tooltip(
                    message: 'Đọc song ngữ Nhật - Việt',
                    child: IconButton(
                      icon: Icon(Icons.volume_up, color: Colors.red.shade600),
                      onPressed: () {
                        final textToReadJa = furigana.isNotEmpty ? furigana : word;
                        BilingualTtsHelper.speakJaVi(
                          japaneseText: textToReadJa,
                          vietnameseText: meaning,
                        );
                      },
                    ),
                  ),
                if (isJapanLife) ...[
                  const SizedBox(width: 4),
                  OutlinedButton.icon(
                    onPressed: onAccountTap,
                    icon: const Icon(Icons.account_circle, size: 16),
                    label: const Text('Tài khoản', style: TextStyle(fontSize: 12)),
                  ),
                  const SizedBox(width: 6),
                  OutlinedButton.icon(
                    onPressed: onAdminTap,
                    icon: const Icon(Icons.support_agent, size: 16),
                    label: const Text('Liên hệ với Admin', style: TextStyle(fontSize: 12)),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTag(String text, Color bgColor, Color textColor) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(color: bgColor, borderRadius: BorderRadius.circular(4)),
      child: Text(text, style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: textColor)),
    );
  }
}
