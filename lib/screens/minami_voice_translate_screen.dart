import 'dart:async';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart' show Clipboard, ClipboardData;
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;

import '../services/minami_translation_service.dart';
import '../tts_reader.dart';

enum VoiceInterpreterPair {
  viJa,
  viZh,
}

extension VoiceInterpreterPairX on VoiceInterpreterPair {
  String get partnerLocale =>
      this == VoiceInterpreterPair.viJa ? 'ja-JP' : 'zh-CN';

  String get partnerSttLocale =>
      this == VoiceInterpreterPair.viJa ? 'ja_JP' : 'zh_CN';

  String get partnerShortLabel =>
      this == VoiceInterpreterPair.viJa ? 'Nhật' : 'Trung';

  String get partnerLabel =>
      this == VoiceInterpreterPair.viJa ? 'Tiếng Nhật' : 'Tiếng Trung';

  String get partnerFlag =>
      this == VoiceInterpreterPair.viJa ? '🇯🇵' : '🇨🇳';

  String get title =>
      this == VoiceInterpreterPair.viJa ? 'Việt ⇄ Nhật' : 'Việt ⇄ Trung';

  Color get accentColor => this == VoiceInterpreterPair.viJa
      ? const Color(0xFF963D43)
      : const Color(0xFF1E5A78);
}

/// Abstracted speech recognizer so both production devices/browsers and unit
/// tests can share the same UI and TTS loop-prevention logic.
abstract class InterpreterSpeechController {
  bool get isListening;

  Future<bool> initialize({
    required void Function(String status) onStatus,
    required void Function(String message) onError,
  });

  Future<void> listen({
    required String localeId,
    required void Function(String recognizedText, bool isFinal) onResult,
  });

  Future<void> stop();
  Future<void> cancel();
}

class _DeviceSpeechController implements InterpreterSpeechController {
  final stt.SpeechToText _speech = stt.SpeechToText();

  // Use the identifiers actually exposed by the device/browser. Safari and
  // native platforms do not necessarily use the same separator or casing.
  final Map<String, String> _availableLocales = {};

  @override
  bool get isListening => _speech.isListening;

  @override
  Future<bool> initialize({
    required void Function(String status) onStatus,
    required void Function(String message) onError,
  }) async {
    try {
      final available = await _speech
          .initialize(
            onStatus: onStatus,
            onError: (err) => onError(err.errorMsg),
            debugLogging: false,
          )
          .timeout(const Duration(seconds: 15), onTimeout: () => false);
      if (available) {
        try {
          final locales = await _speech.locales()
              .timeout(const Duration(seconds: 5));
          _availableLocales.clear();
          for (final locale in locales) {
            _availableLocales[_localeKey(locale.localeId)] = locale.localeId;
          }
        } catch (_) {
          // Some browsers cannot enumerate locales; retain the requested ID.
        }
      }
      return available;
    } catch (_) {
      return false;
    }
  }

  static String _localeKey(String id) => id.toLowerCase().replaceAll('_', '-');

  @override
  Future<void> listen({
    required String localeId,
    required void Function(String recognizedText, bool isFinal) onResult,
  }) async {
    final key = _localeKey(localeId);
    final language = key.split('-').first;
    final resolved = _availableLocales[key] ??
        _availableLocales[language] ??
        _availableLocales.entries
            .where((e) => e.key.split('-').first == language)
            .map((e) => e.value)
            .firstOrNull ?? localeId;
    await _speech.listen(
      onResult: (res) => onResult(res.recognizedWords, res.finalResult),
      listenOptions: stt.SpeechListenOptions(
        localeId: resolved,
        listenFor: const Duration(minutes: 1),
        pauseFor: const Duration(seconds: 3),
        partialResults: true,
        cancelOnError: false,
        listenMode: stt.ListenMode.dictation,
      ),
    );
  }

  @override
  Future<void> stop() async {
    try {
      await _speech.stop();
    } catch (_) {}
  }

  @override
  Future<void> cancel() async {
    try {
      await _speech.cancel();
    } catch (_) {}
  }
}

class _ConversationTurn {
  final String id;
  final String sourceLocale;
  final String targetLocale;
  final String sourceText;
  final String translatedText;
  final String provider;
  final DateTime createdAt;

  const _ConversationTurn({
    required this.id,
    required this.sourceLocale,
    required this.targetLocale,
    required this.sourceText,
    required this.translatedText,
    required this.provider,
    required this.createdAt,
  });
}

/// Detects whether text is most likely Vietnamese or the active partner
/// language (Japanese or Chinese). Returns `'vi-VN'`, `'ja-JP'`, or `'zh-CN'`.
String detectInterpreterSourceLocale(
  String text, {
  required VoiceInterpreterPair pair,
  required String fallbackLocale,
}) {
  final trimmed = text.trim();
  if (trimmed.isEmpty) return fallbackLocale;

  final hasKana = RegExp(r'[\u3040-\u30FF]').hasMatch(trimmed);
  if (hasKana) return 'ja-JP';

  final hasCjk = RegExp(r'[\u3400-\u9FFF]').hasMatch(trimmed);
  if (hasCjk) return pair.partnerLocale;

  final hasVietnameseDiacritics = RegExp(
    r'[ăâđêôơưĂÂĐÊÔƠƯàáạảãầấậẩẫằắặẳẵèéẹẻẽềếệểễìíịỉĩòóọỏõồốộổỗờớợởỡùúụủũừứựửữỳýỵỷỹ]',
  ).hasMatch(trimmed);
  if (hasVietnameseDiacritics) return 'vi-VN';

  return fallbackLocale;
}

class MinamiVoiceTranslateScreen extends StatefulWidget {
  final VoiceInterpreterPair initialPair;
  final InterpreterSpeechController? speechController;
  final http.Client? httpClient;
  final Future<void> Function(String text, String langCode, String keyId)?
      speakHandler;
  final Future<void> Function()? stopSpeakHandler;

  const MinamiVoiceTranslateScreen({
    super.key,
    this.initialPair = VoiceInterpreterPair.viJa,
    this.speechController,
    this.httpClient,
    this.speakHandler,
    this.stopSpeakHandler,
  });

  @override
  State<MinamiVoiceTranslateScreen> createState() =>
      _MinamiVoiceTranslateScreenState();
}

class _MinamiVoiceTranslateScreenState
    extends State<MinamiVoiceTranslateScreen> {
  static const _viLocale = 'vi-VN';
  static const _viSttLocale = 'vi_VN';

  late final InterpreterSpeechController _speech;
  final TextEditingController _inputController = TextEditingController();
  final ScrollController _historyScroll = ScrollController();

  late VoiceInterpreterPair _pair;
  String _manualSourceLocale = _viLocale;
  String? _activeMicLocale; // 'vi-VN' or partner locale ('ja-JP' / 'zh-CN')

  bool _speechInitializing = true;
  bool _speechAvailable = false;
  bool _listening = false;
  bool _translating = false;
  bool _speaking = false;
  bool _autoDetectDirection = true;
  bool _autoSpeak = true;

  int _sessionToken = 0;
  String _lastProcessedUtterance = '';
  DateTime? _lastProcessedAt;

  String _status = 'Đang kiểm tra micro và nhận diện giọng nói…';
  String? _speechNotice;
  String? _error;

  final List<_ConversationTurn> _turns = [];

  @override
  void initState() {
    super.initState();
    _pair = widget.initialPair;
    _speech = widget.speechController ?? _DeviceSpeechController();
    _initSpeech();
  }

  @override
  void dispose() {
    _sessionToken++;
    _inputController.dispose();
    _historyScroll.dispose();
    _speech.cancel();
    _stopSpeakingSafely();
    super.dispose();
  }

  Future<void> _stopSpeakingSafely() async {
    try {
      if (widget.stopSpeakHandler != null) {
        await widget.stopSpeakHandler!();
      } else {
        await TtsReader.stop();
      }
    } catch (_) {}
  }

  Future<void> _speakSafely(String text, String langCode, String keyId) async {
    if (text.trim().isEmpty) return;
    // Always stop STT before TTS playback to prevent microphone feedback loops.
    if (_listening || _speech.isListening) {
      await _speech.stop();
      if (mounted) {
        setState(() {
          _listening = false;
          _activeMicLocale = null;
        });
      }
    }
    if (mounted) {
      setState(() => _speaking = true);
    }
    try {
      if (widget.speakHandler != null) {
        await widget.speakHandler!(text, langCode, keyId);
      } else {
        await TtsReader.speak(text, langCode: langCode, keyId: keyId);
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = 'Thiết bị không phát được giọng đọc ($langCode). Bạn vẫn có thể đọc bản dịch trực tiếp trên màn hình.';
        });
      }
    } finally {
      if (mounted) {
        setState(() => _speaking = false);
      }
    }
  }

  Future<void> _initSpeech({bool userTriggered = false}) async {
    if (mounted) {
      setState(() {
        _speechInitializing = true;
        if (userTriggered) _error = null;
      });
    }
    bool available = false;
    try {
      available = await _speech.initialize(
        onStatus: _handleSpeechStatus,
        onError: _handleSpeechError,
      );
    } catch (_) {
      available = false;
    }
    if (!mounted) return;
    setState(() {
      _speechInitializing = false;
      _speechAvailable = available;
      if (available) {
        _speechNotice = null;
        _status = 'Chọn nút micro của người nói để bắt đầu hội thoại 2 chiều.';
      } else {
        _speechNotice = kIsWeb
            ? 'Trình duyệt hiện tại chưa hỗ trợ micro/STT (Web Speech API), chưa cấp quyền micro hoặc trang chưa chạy qua HTTPS. Bạn vẫn có thể nhập văn bản bên dưới để dịch và nghe TTS.'
            : 'Thiết bị chưa hỗ trợ nhận diện giọng nói hoặc chưa cấp quyền micro. Bạn vẫn có thể nhập văn bản bên dưới để dịch và nghe đọc.';
        _status = 'Chế độ nhập văn bản thay thế đang sẵn sàng.';
      }
    });
  }

  void _handleSpeechStatus(String status) {
    if (!mounted) return;
    final lower = status.toLowerCase();
    if (lower == 'listening') {
      setState(() {
        _listening = true;
        final label = _activeMicLocale == _viLocale
            ? 'Tiếng Việt'
            : _pair.partnerLabel;
        _status = 'Đang nghe $label… Nói xong sẽ tự động dịch.';
      });
    } else if (lower == 'notlistening' || lower == 'done') {
      setState(() {
        _listening = false;
        _activeMicLocale = null;
        if (!_translating && !_speaking) {
          _status = 'Đã dừng nghe. Nhấn micro để nói lượt tiếp theo.';
        }
      });
    }
  }

  void _handleSpeechError(String errorMsg) {
    if (!mounted) return;
    final normalized = errorMsg.toLowerCase();
    String friendly;
    if (normalized.contains('permission') ||
        normalized.contains('not-allowed') ||
        normalized.contains('notallowed')) {
      friendly =
          'Chưa có quyền truy cập micro. Hãy cho phép micro trong trình duyệt/cài đặt máy, hoặc dùng ô nhập văn bản bên dưới.';
    } else if (normalized.contains('no-speech') ||
        normalized.contains('no_match') ||
        normalized.contains('error_no_match')) {
      friendly = 'Chưa nghe rõ lời nói. Bạn hãy nói lại gần micro hơn.';
    } else if (normalized.contains('network')) {
      friendly = 'Nhận diện giọng nói gặp lỗi mạng. Vui lòng kiểm tra kết nối.';
    } else {
      friendly =
          'Không nhận diện được giọng nói ($errorMsg). Bạn vẫn có thể gõ văn bản bên dưới.';
    }
    setState(() {
      _listening = false;
      _activeMicLocale = null;
      _error = friendly;
      _status = 'Micro tạm dừng. Bạn có thể thử lại hoặc nhập chữ.';
    });
  }

  void _switchPair(VoiceInterpreterPair nextPair) {
    if (_pair == nextPair) return;
    _sessionToken++;
    _speech.stop();
    _stopSpeakingSafely();
    setState(() {
      _pair = nextPair;
      _listening = false;
      _speaking = false;
      _translating = false;
      _activeMicLocale = null;
      if (_manualSourceLocale != _viLocale) {
        _manualSourceLocale = nextPair.partnerLocale;
      }
      _error = null;
      _status = 'Đã chuyển sang cặp ${_pair.title}.';
    });
  }

  void _swapManualDirection() {
    setState(() {
      _manualSourceLocale = _manualSourceLocale == _viLocale
          ? _pair.partnerLocale
          : _viLocale;
      _status = _manualSourceLocale == _viLocale
          ? 'Chiều mặc định: Việt → ${_pair.partnerShortLabel}.'
          : 'Chiều mặc định: ${_pair.partnerShortLabel} → Việt.';
    });
  }

  Future<void> _toggleMic(String sourceLocale) async {
    if (_listening && _activeMicLocale == sourceLocale) {
      await _stopListening();
      return;
    }

    if (!_speechAvailable) {
      await _initSpeech(userTriggered: true);
      if (!_speechAvailable) return;
    }

    // Stop any active TTS and previous STT session first to avoid echo/TTS loop.
    final token = ++_sessionToken;
    await _stopSpeakingSafely();
    await _speech.stop();
    await Future<void>.delayed(const Duration(milliseconds: 120));
    if (!mounted || token != _sessionToken) return;

    final sttLocale =
        sourceLocale == _viLocale ? _viSttLocale : _pair.partnerSttLocale;
    final label =
        sourceLocale == _viLocale ? 'Tiếng Việt' : _pair.partnerLabel;

    setState(() {
      _error = null;
      _speaking = false;
      _manualSourceLocale = sourceLocale;
      _activeMicLocale = sourceLocale;
      _listening = true;
      _status = 'Đang nghe $label… Hãy nói rõ ràng.';
    });

    try {
      await _speech.listen(
        localeId: sttLocale,
        onResult: (recognizedText, isFinal) {
          if (!mounted || token != _sessionToken) return;
          final cleaned = recognizedText.trim();
          setState(() {
            _inputController.text = cleaned;
            _inputController.selection =
                TextSelection.collapsed(offset: cleaned.length);
          });
          if (isFinal && cleaned.isNotEmpty) {
            final now = DateTime.now();
            final isDuplicate = cleaned == _lastProcessedUtterance &&
                _lastProcessedAt != null &&
                now.difference(_lastProcessedAt!) < const Duration(seconds: 2);
            if (!isDuplicate) {
              _lastProcessedUtterance = cleaned;
              _lastProcessedAt = now;
              _translateAndSpeak(
                cleaned,
                explicitSourceLocale: sourceLocale,
              );
            }
          }
        },
      );
    } catch (e) {
      if (!mounted || token != _sessionToken) return;
      setState(() {
        _listening = false;
        _activeMicLocale = null;
        _error =
            'Không bật được micro. Vui lòng kiểm tra quyền truy cập hoặc nhập văn bản bên dưới.';
        _status = 'Chưa bật được micro.';
      });
    }
  }

  Future<void> _stopListening() async {
    _sessionToken++;
    await _speech.stop();
    if (!mounted) return;
    setState(() {
      _listening = false;
      _activeMicLocale = null;
      _status = 'Đã dừng nghe.';
    });
  }

  String _localeDisplay(String locale) {
    if (locale == _viLocale) return '🇻🇳 Việt';
    if (locale == 'ja-JP') return '🇯🇵 Nhật';
    return '🇨🇳 Trung';
  }

  String _targetForSource(String sourceLocale) {
    return sourceLocale == _viLocale ? _pair.partnerLocale : _viLocale;
  }

  Future<void> _translateAndSpeak(
    String rawText, {
    String? explicitSourceLocale,
  }) async {
    final text = rawText.trim();
    if (text.isEmpty) {
      setState(() {
        _error = 'Hãy nói hoặc nhập nội dung cần phiên dịch trước.';
      });
      return;
    }

    // Invalidate earlier requests before awaiting audio shutdown, so a slow
    // previous request cannot overwrite a newer translation or pair switch.
    final token = ++_sessionToken;
    // Stop listening before translating/speaking to prevent any TTS feedback loop.
    if (_listening || _speech.isListening) {
      await _speech.stop();
    }
    await _stopSpeakingSafely();

    if (!mounted || token != _sessionToken) return;
    final sourceLocale = explicitSourceLocale ??
        (_autoDetectDirection
            ? detectInterpreterSourceLocale(
                text,
                pair: _pair,
                fallbackLocale: _manualSourceLocale,
              )
            : _manualSourceLocale);
    final targetLocale = _targetForSource(sourceLocale);

    if (!mounted) return;
    setState(() {
      _listening = false;
      _activeMicLocale = null;
      _translating = true;
      _error = null;
      _status =
          'Đang dịch ${_localeDisplay(sourceLocale)} → ${_localeDisplay(targetLocale)}…';
    });

    try {
      // Common standalone greetings have a predictable standard equivalent.
      // Do not apply this to longer sentences or other translation directions.
      final greeting = text.toLowerCase()
          .replaceAll(RegExp(r'[!！?？。.,，\\s]+
      if (!mounted || token != _sessionToken) return;
      if (result.text.isEmpty) {
        throw const MinamiTranslationException(
          'Chưa nhận được bản dịch. Vui lòng thử lại.',
        );
      }

      final turn = _ConversationTurn(
        id: '${DateTime.now().microsecondsSinceEpoch}',
        sourceLocale: sourceLocale,
        targetLocale: targetLocale,
        sourceText: text,
        translatedText: result.text,
        provider: result.provider,
        createdAt: DateTime.now(),
      );

      setState(() {
        _translating = false;
        _turns.insert(0, turn);
        _status = result.usedFallback
            ? 'Đã dịch qua nguồn dự phòng. Sẵn sàng cho lượt nói tiếp theo.'
            : 'Dịch hoàn tất. Sẵn sàng cho lượt nói tiếp theo.';
      });

      if (_historyScroll.hasClients) {
        _historyScroll.animateTo(
          0,
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut,
        );
      }

      if (_autoSpeak) {
        await _speakSafely(
          turn.translatedText,
          turn.targetLocale,
          'interp_${turn.id}',
        );
      }
    } catch (e) {
      if (!mounted || token != _sessionToken) return;
      setState(() {
        _translating = false;
        _error = MinamiTranslationService.describeNetworkError(
          e,
          targetName: 'dịch vụ phiên dịch',
        );
        _status = 'Chưa dịch được. Kiểm tra kết nối rồi thử lại.';
      });
    }
  }

  Future<void> _copyText(String value) async {
    try {
      await Clipboard.setData(ClipboardData(text: value));
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Đã sao chép bản dịch.')),
      );
    } catch (_) {}
  }

  void _clearHistory() {
    _sessionToken++;
    _stopSpeakingSafely();
    _speech.stop();
    setState(() {
      _turns.clear();
      _error = null;
      _listening = false;
      _activeMicLocale = null;
      _inputController.clear();
      _status = 'Đã xóa lịch sử hội thoại.';
    });
  }

  @override
  Widget build(BuildContext context) {
    final accent = _pair.accentColor;
    final viListening = _listening && _activeMicLocale == _viLocale;
    final partnerListening =
        _listening && _activeMicLocale == _pair.partnerLocale;

    return Scaffold(
      backgroundColor: const Color(0xFFFAF8F6),
      appBar: AppBar(
        leading: Navigator.canPop(context)
            ? IconButton(
                tooltip: 'Quay lại',
                icon: const Icon(Icons.arrow_back),
                onPressed: () => Navigator.of(context).maybePop(),
              )
            : null,
        title: const Text(
          'Máy phiên dịch 2 chiều',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        backgroundColor: accent,
        foregroundColor: Colors.white,
        actions: [
          if (_speaking)
            IconButton(
              tooltip: 'Dừng đọc',
              icon: const Icon(Icons.stop_circle_outlined),
              onPressed: _stopSpeakingSafely,
            ),
          if (_turns.isNotEmpty)
            IconButton(
              tooltip: 'Xóa lịch sử',
              icon: const Icon(Icons.delete_outline),
              onPressed: _clearHistory,
            ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            // Top controls: quick pair switch & toggles
            Container(
              color: Colors.white,
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: _PairChipButton(
                          selected: _pair == VoiceInterpreterPair.viJa,
                          accent: const Color(0xFF963D43),
                          label: '🇻🇳 Việt ⇄ 🇯🇵 Nhật',
                          onTap: () => _switchPair(VoiceInterpreterPair.viJa),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _PairChipButton(
                          selected: _pair == VoiceInterpreterPair.viZh,
                          accent: const Color(0xFF1E5A78),
                          label: '🇻🇳 Việt ⇄ 🇨🇳 Trung',
                          onTap: () => _switchPair(VoiceInterpreterPair.viZh),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      FilterChip(
                        avatar: Icon(
                          Icons.auto_awesome_rounded,
                          size: 16,
                          color: _autoDetectDirection ? Colors.white : accent,
                        ),
                        label: const Text('Tự chọn chiều dịch'),
                        selected: _autoDetectDirection,
                        selectedColor: accent,
                        labelStyle: TextStyle(
                          fontSize: 12,
                          color: _autoDetectDirection
                              ? Colors.white
                              : Colors.black87,
                          fontWeight: FontWeight.w600,
                        ),
                        checkmarkColor: Colors.white,
                        onSelected: (v) =>
                            setState(() => _autoDetectDirection = v),
                      ),
                      FilterChip(
                        avatar: Icon(
                          Icons.volume_up_rounded,
                          size: 16,
                          color: _autoSpeak ? Colors.white : accent,
                        ),
                        label: const Text('Tự đọc bản dịch'),
                        selected: _autoSpeak,
                        selectedColor: accent,
                        labelStyle: TextStyle(
                          fontSize: 12,
                          color: _autoSpeak ? Colors.white : Colors.black87,
                          fontWeight: FontWeight.w600,
                        ),
                        checkmarkColor: Colors.white,
                        onSelected: (v) => setState(() => _autoSpeak = v),
                      ),
                      ActionChip(
                        avatar: Icon(Icons.swap_horiz_rounded,
                            size: 16, color: accent),
                        label: Text(
                          _manualSourceLocale == _viLocale
                              ? 'Việt → ${_pair.partnerShortLabel}'
                              : '${_pair.partnerShortLabel} → Việt',
                          style: const TextStyle(fontSize: 12),
                        ),
                        onPressed: _swapManualDirection,
                      ),
                    ],
                  ),
                  if (_speechNotice != null) ...[
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFF4E5),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: const Color(0xFFF5D0A9)),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(
                            Icons.mic_off_rounded,
                            size: 18,
                            color: Color(0xFF9A3412),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              _speechNotice!,
                              style: const TextStyle(
                                fontSize: 12,
                                color: Color(0xFF7C2D12),
                                height: 1.35,
                              ),
                            ),
                          ),
                          TextButton(
                            onPressed: () => _initSpeech(userTriggered: true),
                            child: const Text('Thử lại'),
                          ),
                        ],
                      ),
                    ),
                  ],
                  if (_error != null) ...[
                    const SizedBox(height: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 8),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFEBEE),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.error_outline,
                              size: 18, color: Colors.redAccent),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              _error!,
                              style: const TextStyle(
                                fontSize: 12,
                                color: Color(0xFFB71C1C),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      if (_speechInitializing || _translating || _speaking)
                        const Padding(
                          padding: EdgeInsets.only(right: 8),
                          child: SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                        )
                      else
                        Icon(
                          _listening
                              ? Icons.graphic_eq_rounded
                              : Icons.info_outline,
                          size: 15,
                          color: _listening ? Colors.redAccent : accent,
                        ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          _speaking
                              ? 'Đang đọc bản dịch (micro tự tạm dừng để tránh vọng âm)…'
                              : _status,
                          style: const TextStyle(
                            fontSize: 12,
                            color: Colors.black54,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const Divider(height: 1),

            // Conversation turns list
            Expanded(
              child: _turns.isEmpty
                  ? Center(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.interpreter_mode_rounded,
                              size: 52,
                              color: accent.withValues(alpha: 0.45),
                            ),
                            const SizedBox(height: 12),
                            Text(
                              'Hội thoại 2 chiều ${_pair.title}',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                                color: accent,
                              ),
                            ),
                            const SizedBox(height: 8),
                            const Text(
                              'Nhấn nút micro của từng người để nói qua lại, hoặc gõ văn bản ở ô bên dưới để dịch và nghe phát âm.',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 13.5,
                                color: Colors.black54,
                                height: 1.45,
                              ),
                            ),
                            const SizedBox(height: 14),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              alignment: WrapAlignment.center,
                              children: _pair == VoiceInterpreterPair.viJa
                                  ? [
                                      _quickSample('Xin chào, rất vui được gặp bạn.'),
                                      _quickSample('すみません、駅はどこですか？'),
                                      _quickSample('Cái này giá bao nhiêu?'),
                                    ]
                                  : [
                                      _quickSample('Xin chào, bạn khỏe không?'),
                                      _quickSample('你好，请问洗手间在哪里？'),
                                      _quickSample('Tính tiền giúp tôi nhé.'),
                                    ],
                            ),
                          ],
                        ),
                      ),
                    )
                  : ListView.separated(
                      controller: _historyScroll,
                      padding: const EdgeInsets.all(14),
                      itemCount: _turns.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 10),
                      itemBuilder: (context, index) {
                        final turn = _turns[index];
                        final isFromVi = turn.sourceLocale == _viLocale;
                        return Card(
                          margin: EdgeInsets.zero,
                          elevation: 0,
                          color: isFromVi
                              ? Colors.white
                              : const Color(0xFFF1F6F9),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                            side: BorderSide(
                              color: isFromVi
                                  ? const Color(0xFFECE4E1)
                                  : const Color(0xFFD0E1EB),
                            ),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(14),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 8, vertical: 3),
                                      decoration: BoxDecoration(
                                        color: accent.withValues(alpha: 0.12),
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: Text(
                                        '${_localeDisplay(turn.sourceLocale)} → ${_localeDisplay(turn.targetLocale)}',
                                        style: TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.bold,
                                          color: accent,
                                        ),
                                      ),
                                    ),
                                    const Spacer(),
                                    IconButton(
                                      visualDensity: VisualDensity.compact,
                                      tooltip: 'Sao chép bản dịch',
                                      icon: const Icon(Icons.copy_rounded,
                                          size: 18),
                                      onPressed: () =>
                                          _copyText(turn.translatedText),
                                    ),
                                    IconButton(
                                      visualDensity: VisualDensity.compact,
                                      tooltip: 'Nghe bản dịch',
                                      icon: Icon(
                                        Icons.volume_up_rounded,
                                        size: 20,
                                        color: accent,
                                      ),
                                      onPressed: () => _speakSafely(
                                        turn.translatedText,
                                        turn.targetLocale,
                                        'interp_${turn.id}',
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                SelectableText(
                                  turn.sourceText,
                                  style: const TextStyle(
                                    fontSize: 14,
                                    color: Colors.black54,
                                    height: 1.4,
                                  ),
                                ),
                                const Divider(height: 16),
                                SelectableText(
                                  turn.translatedText,
                                  style: const TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.w600,
                                    color: Colors.black87,
                                    height: 1.45,
                                  ),
                                ),
                                if (turn.provider == 'mymemory')
                                  const Padding(
                                    padding: EdgeInsets.only(top: 6),
                                    child: Text(
                                      'Nguồn dịch dự phòng: MyMemory',
                                      style: TextStyle(
                                        fontSize: 10,
                                        color: Colors.black45,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
            ),

            // Bottom control bar: text input fallback + 2 dedicated mic buttons
            Container(
              decoration: const BoxDecoration(
                color: Colors.white,
                border: Border(top: BorderSide(color: Color(0xFFECE4E1))),
              ),
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Expanded(
                        child: TextField(
                          key: const Key('interpreter_text_input'),
                          controller: _inputController,
                          minLines: 1,
                          maxLines: 3,
                          textInputAction: TextInputAction.send,
                          onSubmitted: (value) => _translateAndSpeak(value),
                          decoration: InputDecoration(
                            hintText: _speechAvailable
                                ? 'Hoặc gõ câu cần dịch tại đây…'
                                : 'Nhập văn bản cần dịch (fallback khi không có micro)…',
                            filled: true,
                            fillColor: const Color(0xFFFAF8F6),
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 10,
                            ),
                            suffixIcon: _inputController.text.isEmpty
                                ? null
                                : IconButton(
                                    tooltip: 'Xóa',
                                    icon: const Icon(Icons.close, size: 18),
                                    onPressed: () {
                                      _inputController.clear();
                                      setState(() {});
                                    },
                                  ),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                              borderSide: BorderSide.none,
                            ),
                          ),
                          onChanged: (_) => setState(() {}),
                        ),
                      ),
                      const SizedBox(width: 8),
                      FilledButton.icon(
                        key: const Key('interpreter_translate_button'),
                        onPressed: _translating
                            ? null
                            : () => _translateAndSpeak(_inputController.text),
                        style: FilledButton.styleFrom(
                          backgroundColor: accent,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(
                              horizontal: 14, vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        icon: const Icon(Icons.send_rounded, size: 18),
                        label: const Text('Dịch'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: _MicButton(
                          key: const Key('interpreter_mic_vi'),
                          flag: '🇻🇳',
                          label: viListening ? 'Đang nghe Việt…' : 'Nói tiếng Việt',
                          sublabel: '→ ${_pair.partnerShortLabel}',
                          active: viListening,
                          enabled: !_translating,
                          color: const Color(0xFF963D43),
                          onPressed: () => _toggleMic(_viLocale),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _MicButton(
                          key: const Key('interpreter_mic_partner'),
                          flag: _pair.partnerFlag,
                          label: partnerListening
                              ? 'Đang nghe ${_pair.partnerShortLabel}…'
                              : 'Nói ${_pair.partnerLabel}',
                          sublabel: '→ Việt',
                          active: partnerListening,
                          enabled: !_translating,
                          color: _pair == VoiceInterpreterPair.viJa
                              ? const Color(0xFF592D35)
                              : const Color(0xFF1E5A78),
                          onPressed: () => _toggleMic(_pair.partnerLocale),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _quickSample(String text) {
    return ActionChip(
      label: Text(text, style: const TextStyle(fontSize: 12)),
      onPressed: () {
        _inputController.text = text;
        _translateAndSpeak(text);
      },
    );
  }
}

class _PairChipButton extends StatelessWidget {
  final bool selected;
  final Color accent;
  final String label;
  final VoidCallback onTap;

  const _PairChipButton({
    required this.selected,
    required this.accent,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? accent : const Color(0xFFFAF8F6),
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: selected ? accent : const Color(0xFFDFD6D3),
            ),
          ),
          child: Text(
            label,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: selected ? Colors.white : Colors.black87,
              fontWeight: FontWeight.bold,
              fontSize: 13.5,
            ),
          ),
        ),
      ),
    );
  }
}

class _MicButton extends StatelessWidget {
  final String flag;
  final String label;
  final String sublabel;
  final bool active;
  final bool enabled;
  final Color color;
  final VoidCallback onPressed;

  const _MicButton({
    super.key,
    required this.flag,
    required this.label,
    required this.sublabel,
    required this.active,
    required this.enabled,
    required this.color,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    final bg = active ? Colors.red.shade700 : color;
    return FilledButton(
      onPressed: enabled ? onPressed : null,
      style: FilledButton.styleFrom(
        backgroundColor: bg,
        foregroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 10),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            active ? Icons.stop_rounded : Icons.mic_rounded,
            size: 22,
          ),
          const SizedBox(width: 6),
          Flexible(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '$flag $label',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Text(
                  active ? 'Nhấn để dừng' : sublabel,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 10.5,
                    color: Colors.white70,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
), '');
      final standardGreeting = sourceLocale == _viLocale &&
          (greeting == 'xin chào' || greeting == 'xin chao');
      final result = standardGreeting
          ? MinamiTranslationResult(
              text: targetLocale == 'ja-JP' ? 'こんにちは' : '你好',
              provider: 'minami',
            )
          : await MinamiTranslationService.translate(
              text,
              from: sourceLocale,
              to: targetLocale,
              client: widget.httpClient,
            );
      if (!mounted || token != _sessionToken) return;
      if (result.text.isEmpty) {
        throw const MinamiTranslationException(
          'Chưa nhận được bản dịch. Vui lòng thử lại.',
        );
      }

      final turn = _ConversationTurn(
        id: '${DateTime.now().microsecondsSinceEpoch}',
        sourceLocale: sourceLocale,
        targetLocale: targetLocale,
        sourceText: text,
        translatedText: result.text,
        provider: result.provider,
        createdAt: DateTime.now(),
      );

      setState(() {
        _translating = false;
        _turns.insert(0, turn);
        _status = result.usedFallback
            ? 'Đã dịch qua nguồn dự phòng. Sẵn sàng cho lượt nói tiếp theo.'
            : 'Dịch hoàn tất. Sẵn sàng cho lượt nói tiếp theo.';
      });

      if (_historyScroll.hasClients) {
        _historyScroll.animateTo(
          0,
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut,
        );
      }

      if (_autoSpeak) {
        await _speakSafely(
          turn.translatedText,
          turn.targetLocale,
          'interp_${turn.id}',
        );
      }
    } catch (e) {
      if (!mounted || token != _sessionToken) return;
      setState(() {
        _translating = false;
        _error = MinamiTranslationService.describeNetworkError(
          e,
          targetName: 'dịch vụ phiên dịch',
        );
        _status = 'Chưa dịch được. Kiểm tra kết nối rồi thử lại.';
      });
    }
  }

  Future<void> _copyText(String value) async {
    try {
      await Clipboard.setData(ClipboardData(text: value));
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Đã sao chép bản dịch.')),
      );
    } catch (_) {}
  }

  void _clearHistory() {
    _sessionToken++;
    _stopSpeakingSafely();
    _speech.stop();
    setState(() {
      _turns.clear();
      _error = null;
      _listening = false;
      _activeMicLocale = null;
      _inputController.clear();
      _status = 'Đã xóa lịch sử hội thoại.';
    });
  }

  @override
  Widget build(BuildContext context) {
    final accent = _pair.accentColor;
    final viListening = _listening && _activeMicLocale == _viLocale;
    final partnerListening =
        _listening && _activeMicLocale == _pair.partnerLocale;

    return Scaffold(
      backgroundColor: const Color(0xFFFAF8F6),
      appBar: AppBar(
        leading: Navigator.canPop(context)
            ? IconButton(
                tooltip: 'Quay lại',
                icon: const Icon(Icons.arrow_back),
                onPressed: () => Navigator.of(context).maybePop(),
              )
            : null,
        title: const Text(
          'Máy phiên dịch 2 chiều',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        backgroundColor: accent,
        foregroundColor: Colors.white,
        actions: [
          if (_speaking)
            IconButton(
              tooltip: 'Dừng đọc',
              icon: const Icon(Icons.stop_circle_outlined),
              onPressed: _stopSpeakingSafely,
            ),
          if (_turns.isNotEmpty)
            IconButton(
              tooltip: 'Xóa lịch sử',
              icon: const Icon(Icons.delete_outline),
              onPressed: _clearHistory,
            ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            // Top controls: quick pair switch & toggles
            Container(
              color: Colors.white,
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: _PairChipButton(
                          selected: _pair == VoiceInterpreterPair.viJa,
                          accent: const Color(0xFF963D43),
                          label: '🇻🇳 Việt ⇄ 🇯🇵 Nhật',
                          onTap: () => _switchPair(VoiceInterpreterPair.viJa),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _PairChipButton(
                          selected: _pair == VoiceInterpreterPair.viZh,
                          accent: const Color(0xFF1E5A78),
                          label: '🇻🇳 Việt ⇄ 🇨🇳 Trung',
                          onTap: () => _switchPair(VoiceInterpreterPair.viZh),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      FilterChip(
                        avatar: Icon(
                          Icons.auto_awesome_rounded,
                          size: 16,
                          color: _autoDetectDirection ? Colors.white : accent,
                        ),
                        label: const Text('Tự chọn chiều dịch'),
                        selected: _autoDetectDirection,
                        selectedColor: accent,
                        labelStyle: TextStyle(
                          fontSize: 12,
                          color: _autoDetectDirection
                              ? Colors.white
                              : Colors.black87,
                          fontWeight: FontWeight.w600,
                        ),
                        checkmarkColor: Colors.white,
                        onSelected: (v) =>
                            setState(() => _autoDetectDirection = v),
                      ),
                      FilterChip(
                        avatar: Icon(
                          Icons.volume_up_rounded,
                          size: 16,
                          color: _autoSpeak ? Colors.white : accent,
                        ),
                        label: const Text('Tự đọc bản dịch'),
                        selected: _autoSpeak,
                        selectedColor: accent,
                        labelStyle: TextStyle(
                          fontSize: 12,
                          color: _autoSpeak ? Colors.white : Colors.black87,
                          fontWeight: FontWeight.w600,
                        ),
                        checkmarkColor: Colors.white,
                        onSelected: (v) => setState(() => _autoSpeak = v),
                      ),
                      ActionChip(
                        avatar: Icon(Icons.swap_horiz_rounded,
                            size: 16, color: accent),
                        label: Text(
                          _manualSourceLocale == _viLocale
                              ? 'Việt → ${_pair.partnerShortLabel}'
                              : '${_pair.partnerShortLabel} → Việt',
                          style: const TextStyle(fontSize: 12),
                        ),
                        onPressed: _swapManualDirection,
                      ),
                    ],
                  ),
                  if (_speechNotice != null) ...[
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFF4E5),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: const Color(0xFFF5D0A9)),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(
                            Icons.mic_off_rounded,
                            size: 18,
                            color: Color(0xFF9A3412),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              _speechNotice!,
                              style: const TextStyle(
                                fontSize: 12,
                                color: Color(0xFF7C2D12),
                                height: 1.35,
                              ),
                            ),
                          ),
                          TextButton(
                            onPressed: () => _initSpeech(userTriggered: true),
                            child: const Text('Thử lại'),
                          ),
                        ],
                      ),
                    ),
                  ],
                  if (_error != null) ...[
                    const SizedBox(height: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 8),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFEBEE),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.error_outline,
                              size: 18, color: Colors.redAccent),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              _error!,
                              style: const TextStyle(
                                fontSize: 12,
                                color: Color(0xFFB71C1C),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      if (_speechInitializing || _translating || _speaking)
                        const Padding(
                          padding: EdgeInsets.only(right: 8),
                          child: SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                        )
                      else
                        Icon(
                          _listening
                              ? Icons.graphic_eq_rounded
                              : Icons.info_outline,
                          size: 15,
                          color: _listening ? Colors.redAccent : accent,
                        ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          _speaking
                              ? 'Đang đọc bản dịch (micro tự tạm dừng để tránh vọng âm)…'
                              : _status,
                          style: const TextStyle(
                            fontSize: 12,
                            color: Colors.black54,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const Divider(height: 1),

            // Conversation turns list
            Expanded(
              child: _turns.isEmpty
                  ? Center(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.interpreter_mode_rounded,
                              size: 52,
                              color: accent.withValues(alpha: 0.45),
                            ),
                            const SizedBox(height: 12),
                            Text(
                              'Hội thoại 2 chiều ${_pair.title}',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                                color: accent,
                              ),
                            ),
                            const SizedBox(height: 8),
                            const Text(
                              'Nhấn nút micro của từng người để nói qua lại, hoặc gõ văn bản ở ô bên dưới để dịch và nghe phát âm.',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 13.5,
                                color: Colors.black54,
                                height: 1.45,
                              ),
                            ),
                            const SizedBox(height: 14),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              alignment: WrapAlignment.center,
                              children: _pair == VoiceInterpreterPair.viJa
                                  ? [
                                      _quickSample('Xin chào, rất vui được gặp bạn.'),
                                      _quickSample('すみません、駅はどこですか？'),
                                      _quickSample('Cái này giá bao nhiêu?'),
                                    ]
                                  : [
                                      _quickSample('Xin chào, bạn khỏe không?'),
                                      _quickSample('你好，请问洗手间在哪里？'),
                                      _quickSample('Tính tiền giúp tôi nhé.'),
                                    ],
                            ),
                          ],
                        ),
                      ),
                    )
                  : ListView.separated(
                      controller: _historyScroll,
                      padding: const EdgeInsets.all(14),
                      itemCount: _turns.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 10),
                      itemBuilder: (context, index) {
                        final turn = _turns[index];
                        final isFromVi = turn.sourceLocale == _viLocale;
                        return Card(
                          margin: EdgeInsets.zero,
                          elevation: 0,
                          color: isFromVi
                              ? Colors.white
                              : const Color(0xFFF1F6F9),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                            side: BorderSide(
                              color: isFromVi
                                  ? const Color(0xFFECE4E1)
                                  : const Color(0xFFD0E1EB),
                            ),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(14),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 8, vertical: 3),
                                      decoration: BoxDecoration(
                                        color: accent.withValues(alpha: 0.12),
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: Text(
                                        '${_localeDisplay(turn.sourceLocale)} → ${_localeDisplay(turn.targetLocale)}',
                                        style: TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.bold,
                                          color: accent,
                                        ),
                                      ),
                                    ),
                                    const Spacer(),
                                    IconButton(
                                      visualDensity: VisualDensity.compact,
                                      tooltip: 'Sao chép bản dịch',
                                      icon: const Icon(Icons.copy_rounded,
                                          size: 18),
                                      onPressed: () =>
                                          _copyText(turn.translatedText),
                                    ),
                                    IconButton(
                                      visualDensity: VisualDensity.compact,
                                      tooltip: 'Nghe bản dịch',
                                      icon: Icon(
                                        Icons.volume_up_rounded,
                                        size: 20,
                                        color: accent,
                                      ),
                                      onPressed: () => _speakSafely(
                                        turn.translatedText,
                                        turn.targetLocale,
                                        'interp_${turn.id}',
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                SelectableText(
                                  turn.sourceText,
                                  style: const TextStyle(
                                    fontSize: 14,
                                    color: Colors.black54,
                                    height: 1.4,
                                  ),
                                ),
                                const Divider(height: 16),
                                SelectableText(
                                  turn.translatedText,
                                  style: const TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.w600,
                                    color: Colors.black87,
                                    height: 1.45,
                                  ),
                                ),
                                if (turn.provider == 'mymemory')
                                  const Padding(
                                    padding: EdgeInsets.only(top: 6),
                                    child: Text(
                                      'Nguồn dịch dự phòng: MyMemory',
                                      style: TextStyle(
                                        fontSize: 10,
                                        color: Colors.black45,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
            ),

            // Bottom control bar: text input fallback + 2 dedicated mic buttons
            Container(
              decoration: const BoxDecoration(
                color: Colors.white,
                border: Border(top: BorderSide(color: Color(0xFFECE4E1))),
              ),
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Expanded(
                        child: TextField(
                          key: const Key('interpreter_text_input'),
                          controller: _inputController,
                          minLines: 1,
                          maxLines: 3,
                          textInputAction: TextInputAction.send,
                          onSubmitted: (value) => _translateAndSpeak(value),
                          decoration: InputDecoration(
                            hintText: _speechAvailable
                                ? 'Hoặc gõ câu cần dịch tại đây…'
                                : 'Nhập văn bản cần dịch (fallback khi không có micro)…',
                            filled: true,
                            fillColor: const Color(0xFFFAF8F6),
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 10,
                            ),
                            suffixIcon: _inputController.text.isEmpty
                                ? null
                                : IconButton(
                                    tooltip: 'Xóa',
                                    icon: const Icon(Icons.close, size: 18),
                                    onPressed: () {
                                      _inputController.clear();
                                      setState(() {});
                                    },
                                  ),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                              borderSide: BorderSide.none,
                            ),
                          ),
                          onChanged: (_) => setState(() {}),
                        ),
                      ),
                      const SizedBox(width: 8),
                      FilledButton.icon(
                        key: const Key('interpreter_translate_button'),
                        onPressed: _translating
                            ? null
                            : () => _translateAndSpeak(_inputController.text),
                        style: FilledButton.styleFrom(
                          backgroundColor: accent,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(
                              horizontal: 14, vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        icon: const Icon(Icons.send_rounded, size: 18),
                        label: const Text('Dịch'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: _MicButton(
                          key: const Key('interpreter_mic_vi'),
                          flag: '🇻🇳',
                          label: viListening ? 'Đang nghe Việt…' : 'Nói tiếng Việt',
                          sublabel: '→ ${_pair.partnerShortLabel}',
                          active: viListening,
                          enabled: !_translating,
                          color: const Color(0xFF963D43),
                          onPressed: () => _toggleMic(_viLocale),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _MicButton(
                          key: const Key('interpreter_mic_partner'),
                          flag: _pair.partnerFlag,
                          label: partnerListening
                              ? 'Đang nghe ${_pair.partnerShortLabel}…'
                              : 'Nói ${_pair.partnerLabel}',
                          sublabel: '→ Việt',
                          active: partnerListening,
                          enabled: !_translating,
                          color: _pair == VoiceInterpreterPair.viJa
                              ? const Color(0xFF592D35)
                              : const Color(0xFF1E5A78),
                          onPressed: () => _toggleMic(_pair.partnerLocale),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _quickSample(String text) {
    return ActionChip(
      label: Text(text, style: const TextStyle(fontSize: 12)),
      onPressed: () {
        _inputController.text = text;
        _translateAndSpeak(text);
      },
    );
  }
}

class _PairChipButton extends StatelessWidget {
  final bool selected;
  final Color accent;
  final String label;
  final VoidCallback onTap;

  const _PairChipButton({
    required this.selected,
    required this.accent,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? accent : const Color(0xFFFAF8F6),
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: selected ? accent : const Color(0xFFDFD6D3),
            ),
          ),
          child: Text(
            label,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: selected ? Colors.white : Colors.black87,
              fontWeight: FontWeight.bold,
              fontSize: 13.5,
            ),
          ),
        ),
      ),
    );
  }
}

class _MicButton extends StatelessWidget {
  final String flag;
  final String label;
  final String sublabel;
  final bool active;
  final bool enabled;
  final Color color;
  final VoidCallback onPressed;

  const _MicButton({
    super.key,
    required this.flag,
    required this.label,
    required this.sublabel,
    required this.active,
    required this.enabled,
    required this.color,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    final bg = active ? Colors.red.shade700 : color;
    return FilledButton(
      onPressed: enabled ? onPressed : null,
      style: FilledButton.styleFrom(
        backgroundColor: bg,
        foregroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 10),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            active ? Icons.stop_rounded : Icons.mic_rounded,
            size: 22,
          ),
          const SizedBox(width: 6),
          Flexible(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '$flag $label',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Text(
                  active ? 'Nhấn để dừng' : sublabel,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 10.5,
                    color: Colors.white70,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
