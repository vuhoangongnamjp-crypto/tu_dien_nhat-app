import 'dart:async';
import 'package:flutter/foundation.dart'
    show ValueListenable, ValueNotifier, kIsWeb;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_tts/flutter_tts.dart';

class TtsPlaybackState {
  final bool isSpeaking;
  final String? activeKey;
  final String? langCode;

  const TtsPlaybackState({
    required this.isSpeaking,
    this.activeKey,
    this.langCode,
  });

  const TtsPlaybackState.idle()
      : isSpeaking = false,
        activeKey = null,
        langCode = null;
}

class TtsReader {
  static final FlutterTts _tts = FlutterTts();
  static final ValueNotifier<TtsPlaybackState> _stateNotifier =
      ValueNotifier<TtsPlaybackState>(const TtsPlaybackState.idle());

  static ValueListenable<TtsPlaybackState> get state => _stateNotifier;

  static bool _initialized = false;
  static bool _voiceListKnown = false;
  static final Set<String> _voiceLocales = <String>{};
  static bool get hasVoiceWarning {
    if (!_voiceListKnown) return false;
    final hasChinese = _voiceLocales.any((v) =>
        v == 'zh-cn' || v.startsWith('zh-cn-') ||
        v == 'zh-tw' || v.startsWith('zh-tw-') ||
        v == 'zh-hans' || v.startsWith('zh-hans-') ||
        v == 'zh-hant' || v.startsWith('zh-hant-'));
    final hasVietnamese = _voiceLocales.any(
        (v) => v == 'vi-vn' || v.startsWith('vi-vn-'));
    return !hasChinese || !hasVietnamese;
  }
  static int _sessionId = 0;
  static Completer<void>? _activeWaiter;

  static void _completeActiveWaiter() {
    final waiter = _activeWaiter;
    _activeWaiter = null;
    if (waiter != null && !waiter.isCompleted) {
      waiter.complete();
    }
  }

  static Future<void> _ensureInit() async {
    if (_initialized) return;
    _initialized = true;
    try {
      if (!kIsWeb) {
        await _tts.awaitSpeakCompletion(true);
      }
      _tts.setCompletionHandler(_completeActiveWaiter);
      _tts.setCancelHandler(_completeActiveWaiter);
      _tts.setErrorHandler((_) => _completeActiveWaiter());

      try {
        final voices = await _tts.getVoices;
        if (voices is List) {
          for (final voice in voices) {
            if (voice is Map) {
              final locale = (voice['locale'] ?? voice['language'] ?? '')
                  .toString()
                  .toLowerCase()
                  .replaceAll('_', '-');
              if (locale.isNotEmpty) _voiceLocales.add(locale);
            }
          }
          _voiceListKnown = true;
        }
      } catch (_) {
        // Some browser engines do not expose their voice list. Playback still
        // gets a chance with the platform's language fallback below.
      }
    } catch (_) {}
  }

  static Future<bool> checkVoiceAvailability() async {
    await _ensureInit();
    return hasVoiceWarning;
  }

  static Future<void> _safeNativeStop() async {
    try {
      await _tts.stop();
    } catch (_) {}
  }

  static Future<void> stop() async {
    _sessionId++;
    _completeActiveWaiter();
    _stateNotifier.value = const TtsPlaybackState.idle();
    await _safeNativeStop();
  }

  static String cleanTextForSpeech(String text) {
    return text
        .replaceAll(RegExp(r'\b(On|Kun)\s*:\s*', caseSensitive: false), '')
        .replaceAll('〜', '')
        .replaceAll('～', '')
        .replaceAll('|', '、')
        .replaceAll('・', '、')
        .replaceAll('\n', ', ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  static double _defaultRateFor(String langCode) {
    if (kIsWeb) {
      return langCode.startsWith('ja') ? 0.9 : 0.95;
    }
    return langCode.startsWith('ja') ? 0.48 : 0.52;
  }

  static Future<bool> _speakSegment({
    required String text,
    required String langCode,
    required int session,
    double? rate,
  }) async {
    final cleaned = cleanTextForSpeech(text);
    if (cleaned.isEmpty || session != _sessionId) return false;

    await _ensureInit();
    if (session != _sessionId) return false;

    _completeActiveWaiter();
    final waiter = Completer<void>();
    _activeWaiter = waiter;
    final sw = Stopwatch()..start();

    try {
      await _tts.setLanguage(langCode);
      if (session != _sessionId) return false;
      await _tts.setSpeechRate(rate ?? _defaultRateFor(langCode));
      if (session != _sessionId) return false;
      await _tts.setPitch(1.0);
      if (session != _sessionId) return false;

      unawaited(
        _tts.speak(cleaned).then((res) {
          if (session != _sessionId) {
            if (!waiter.isCompleted) waiter.complete();
            return;
          }
          if (res == 0 || sw.elapsedMilliseconds >= 250) {
            Future<void>.delayed(const Duration(milliseconds: 120), () {
              if (!waiter.isCompleted) waiter.complete();
            });
          }
        }).catchError((_) {
          if (!waiter.isCompleted) waiter.complete();
        }),
      );

      final timeoutMs = (cleaned.length * 260).clamp(4000, 20000);
      await waiter.future.timeout(
        Duration(milliseconds: timeoutMs),
        onTimeout: () {},
      );
      // A timeout is not a completed utterance: report failure so Mandarin
      // playback can try the zh-TW voice rather than silently skipping it.
      return waiter.isCompleted && session == _sessionId;
    } catch (_) {
      return false;
    } finally {
      if (identical(_activeWaiter, waiter)) {
        _activeWaiter = null;
      }
      if (!waiter.isCompleted) {
        waiter.complete();
      }
    }
  }

  static Future<void> speak(
    String text, {
    required String langCode,
    double? rate,
    String? keyId,
  }) async {
    final cleaned = cleanTextForSpeech(text);
    if (cleaned.isEmpty) return;

    final current = _stateNotifier.value;
    if (keyId != null && current.isSpeaking && current.activeKey == keyId) {
      await stop();
      return;
    }

    final session = ++_sessionId;
    _completeActiveWaiter();
    _stateNotifier.value = TtsPlaybackState(
      isSpeaking: true,
      activeKey: keyId,
      langCode: langCode,
    );

    try {
      await _safeNativeStop();
      if (session != _sessionId) return;
      await Future<void>.delayed(const Duration(milliseconds: 40));
      if (session != _sessionId) return;

      await _speakSegment(
        text: cleaned,
        langCode: langCode,
        session: session,
        rate: rate,
      );
    } finally {
      if (session == _sessionId) {
        _stateNotifier.value = const TtsPlaybackState.idle();
      }
    }
  }

  static Future<void> speakJapanese(String text, {String? keyId}) =>
      speak(text, langCode: 'ja-JP', keyId: keyId);

  static Future<void> speakVietnamese(String text, {String? keyId}) =>
      speak(text, langCode: 'vi-VN', keyId: keyId);

  static Future<void> speakChinese(String text, {String? keyId}) =>
      speak(text, langCode: 'zh-CN', keyId: keyId);

  /// Reads Mandarin first, then its Vietnamese translation in one session.
  static Future<void> speakChineseVietnamese({
    required String chineseText,
    required String vietnameseText,
    String? keyId,
  }) async {
    final zh = cleanTextForSpeech(chineseText);
    final vi = cleanTextForSpeech(vietnameseText);
    if (zh.isEmpty && vi.isEmpty) return;

    final current = _stateNotifier.value;
    if (keyId != null && current.isSpeaking && current.activeKey == keyId) {
      await stop();
      return;
    }

    final session = ++_sessionId;
    _completeActiveWaiter();
    _stateNotifier.value = TtsPlaybackState(
      isSpeaking: true,
      activeKey: keyId,
      langCode: zh.isNotEmpty ? 'zh-CN' : 'vi-VN',
    );

    try {
      await _safeNativeStop();
      if (session != _sessionId) return;
      await Future<void>.delayed(const Duration(milliseconds: 40));
      if (session != _sessionId) return;

      await _ensureInit();
      final hasSimplifiedVoice = _voiceLocales.any((v) =>
          v == 'zh-cn' || v.startsWith('zh-cn-') ||
          v == 'zh-hans' || v.startsWith('zh-hans-'));
      final hasTraditionalVoice = _voiceLocales.any((v) =>
          v == 'zh-tw' || v.startsWith('zh-tw-') ||
          v == 'zh-hant' || v.startsWith('zh-hant-'));
      var chineseLocale = hasSimplifiedVoice
          ? 'zh-CN'
          : (hasTraditionalVoice ? 'zh-TW' : 'zh-CN');
      if (zh.isNotEmpty) {
        var spoken = await _speakSegment(
          text: zh,
          langCode: chineseLocale,
          session: session,
        );
        if (!spoken && session == _sessionId && chineseLocale == 'zh-CN') {
          chineseLocale = 'zh-TW';
          spoken = await _speakSegment(
            text: zh,
            langCode: chineseLocale,
            session: session,
          );
        }
      }

      if (session != _sessionId) return;

      if (vi.isNotEmpty) {
        if (zh.isNotEmpty) {
          await Future<void>.delayed(const Duration(milliseconds: 180));
          if (session != _sessionId) return;
        }
        _stateNotifier.value = TtsPlaybackState(
          isSpeaking: true,
          activeKey: keyId,
          langCode: 'vi-VN',
        );
        await _speakSegment(
          text: vi,
          langCode: 'vi-VN',
          session: session,
        );
      }
    } finally {
      if (session == _sessionId) {
        _stateNotifier.value = const TtsPlaybackState.idle();
      }
    }
  }

  static Future<void> speakBilingual({
    required String japaneseText,
    required String vietnameseText,
    String? keyId,
  }) async {
    final ja = cleanTextForSpeech(japaneseText);
    final vi = cleanTextForSpeech(vietnameseText);
    if (ja.isEmpty && vi.isEmpty) return;

    final current = _stateNotifier.value;
    if (keyId != null && current.isSpeaking && current.activeKey == keyId) {
      await stop();
      return;
    }

    final session = ++_sessionId;
    _completeActiveWaiter();
    _stateNotifier.value = TtsPlaybackState(
      isSpeaking: true,
      activeKey: keyId,
      langCode: ja.isNotEmpty ? 'ja-JP' : 'vi-VN',
    );

    try {
      await _safeNativeStop();
      if (session != _sessionId) return;
      await Future<void>.delayed(const Duration(milliseconds: 40));
      if (session != _sessionId) return;

      if (ja.isNotEmpty) {
        await _speakSegment(
          text: ja,
          langCode: 'ja-JP',
          session: session,
        );
      }

      if (session != _sessionId) return;

      if (vi.isNotEmpty) {
        if (ja.isNotEmpty) {
          await Future<void>.delayed(const Duration(milliseconds: 140));
          if (session != _sessionId) return;
        }
        _stateNotifier.value = TtsPlaybackState(
          isSpeaking: true,
          activeKey: keyId,
          langCode: 'vi-VN',
        );
        await _speakSegment(
          text: vi,
          langCode: 'vi-VN',
          session: session,
        );
      }
    } finally {
      if (session == _sessionId) {
        _stateNotifier.value = const TtsPlaybackState.idle();
      }
    }
  }
}

class TtsControlsBar extends StatelessWidget {
  final String japaneseText;
  final String vietnameseText;
  final String? exampleJapanese;
  final String? exampleVietnamese;
  final String? keyPrefix;

  const TtsControlsBar({
    super.key,
    required this.japaneseText,
    required this.vietnameseText,
    this.exampleJapanese,
    this.exampleVietnamese,
    this.keyPrefix,
  });

  @override
  Widget build(BuildContext context) {
    final prefix = keyPrefix ?? '${japaneseText}_$vietnameseText';
    final jaKey = '${prefix}_ja';
    final viKey = '${prefix}_vi';
    final comboKey = '${prefix}_bilingual';
    final exJaKey = '${prefix}_ex_ja';
    final exViKey = '${prefix}_ex_vi';

    return ValueListenableBuilder<TtsPlaybackState>(
      valueListenable: TtsReader.state,
      builder: (context, playback, _) {
        final isJa = playback.isSpeaking && playback.activeKey == jaKey;
        final isVi = playback.isSpeaking && playback.activeKey == viKey;
        final isCombo = playback.isSpeaking && playback.activeKey == comboKey;
        final isExJa = playback.isSpeaking && playback.activeKey == exJaKey;
        final isExVi = playback.isSpeaking && playback.activeKey == exViKey;

        return Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            FilledButton.tonalIcon(
              onPressed: () => TtsReader.speakBilingual(
                japaneseText: japaneseText,
                vietnameseText: vietnameseText,
                keyId: comboKey,
              ),
              icon: Icon(
                isCombo ? Icons.stop : Icons.record_voice_over,
                size: 18,
              ),
              label: Text(isCombo ? 'Dừng song ngữ' : 'Đọc song ngữ (JP + VI)'),
            ),
            OutlinedButton.icon(
              onPressed: () =>
                  TtsReader.speakJapanese(japaneseText, keyId: jaKey),
              icon: Icon(isJa ? Icons.stop : Icons.volume_up, size: 18),
              label: const Text('Đọc Nhật (JP)'),
            ),
            OutlinedButton.icon(
              onPressed: () =>
                  TtsReader.speakVietnamese(vietnameseText, keyId: viKey),
              icon: Icon(isVi ? Icons.stop : Icons.subtitles, size: 18),
              label: const Text('Đọc Việt (VI)'),
            ),
            if (exampleJapanese != null && exampleJapanese!.trim().isNotEmpty)
              OutlinedButton.icon(
                onPressed: () =>
                    TtsReader.speakJapanese(exampleJapanese!, keyId: exJaKey),
                icon: Icon(isExJa ? Icons.stop : Icons.translate, size: 18),
                label: const Text('Ví dụ (JP)'),
              ),
            if (exampleVietnamese != null &&
                exampleVietnamese!.trim().isNotEmpty)
              OutlinedButton.icon(
                onPressed: () => TtsReader.speakVietnamese(exampleVietnamese!,
                    keyId: exViKey),
                icon: Icon(isExVi ? Icons.stop : Icons.subtitles, size: 18),
                label: const Text('Ví dụ (VI)'),
              ),
            if (playback.isSpeaking)
              IconButton(
                tooltip: 'Dừng đọc',
                onPressed: TtsReader.stop,
                icon: const Icon(Icons.stop_circle_outlined,
                    color: Colors.redAccent),
              ),
          ],
        );
      },
    );
  }
}
