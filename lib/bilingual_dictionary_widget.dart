import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_tts/flutter_tts.dart';

class BilingualEntry {
  final String japanese;
  final String reading;
  final String vietnamese;
  final String? exampleJa;
  final String? exampleVi;

  const BilingualEntry({
    required this.japanese,
    required this.reading,
    required this.vietnamese,
    this.exampleJa,
    this.exampleVi,
  });
}

class BilingualDictionaryWidget extends StatefulWidget {
  final List<BilingualEntry> entries;
  final String title;

  const BilingualDictionaryWidget({
    super.key,
    required this.entries,
    this.title = 'Đọc Song Ngữ Nhật - Việt',
  });

  @override
  State<BilingualDictionaryWidget> createState() =>
      _BilingualDictionaryWidgetState();
}

class _BilingualDictionaryWidgetState extends State<BilingualDictionaryWidget> {
  final FlutterTts _flutterTts = FlutterTts();

  String? _activeKey;
  bool _isSpeaking = false;
  bool _ttsReady = false;

  @override
  void initState() {
    super.initState();
    _initTts();
  }

  Future<void> _initTts() async {
    try {
      if (!kIsWeb) {
        await _flutterTts.awaitSpeakCompletion(true);
      }

      _flutterTts.setStartHandler(() {
        if (!mounted) return;
        setState(() {
          _isSpeaking = true;
        });
      });

      _flutterTts.setCompletionHandler(() {
        if (!mounted) return;
        setState(() {
          _isSpeaking = false;
          _activeKey = null;
        });
      });

      _flutterTts.setCancelHandler(() {
        if (!mounted) return;
        setState(() {
          _isSpeaking = false;
          _activeKey = null;
        });
      });

      _flutterTts.setErrorHandler((_) {
        if (!mounted) return;
        setState(() {
          _isSpeaking = false;
          _activeKey = null;
        });
      });

      if (kIsWeb) {
        try {
          await _flutterTts.getVoices;
        } catch (_) {}
      }

      if (mounted) {
        setState(() {
          _ttsReady = true;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _ttsReady = true;
        });
      }
    }
  }

  Future<void> _speak({
    required String text,
    required String langCode,
    required String keyId,
  }) async {
    final cleaned = text.trim();
    if (cleaned.isEmpty) return;

    if (_isSpeaking && _activeKey == keyId) {
      await _stopSpeaking();
      return;
    }

    try {
      await _flutterTts.stop();
    } catch (_) {}

    if (!mounted) return;
    setState(() {
      _activeKey = keyId;
      _isSpeaking = true;
    });

    try {
      await _flutterTts.setLanguage(langCode);
      await _flutterTts.setSpeechRate(langCode.startsWith('ja') ? 0.85 : 0.95);
      await _flutterTts.setPitch(1.0);
      await _flutterTts.speak(cleaned);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isSpeaking = false;
        _activeKey = null;
      });
    }
  }

  Future<void> _stopSpeaking() async {
    try {
      await _flutterTts.stop();
    } catch (_) {}
    if (!mounted) return;
    setState(() {
      _isSpeaking = false;
      _activeKey = null;
    });
  }

  @override
  void dispose() {
    _flutterTts.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            const Icon(Icons.translate, size: 20),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                widget.title,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            if (_isSpeaking)
              TextButton.icon(
                onPressed: _stopSpeaking,
                icon: const Icon(Icons.stop, size: 18),
                label: const Text('Dừng'),
              ),
          ],
        ),
        const SizedBox(height: 12),
        if (!_ttsReady)
          const Padding(
            padding: EdgeInsets.only(bottom: 8),
            child: LinearProgressIndicator(minHeight: 2),
          ),
        ListView.separated(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: widget.entries.length,
          separatorBuilder: (_, __) => const SizedBox(height: 10),
          itemBuilder: (context, index) {
            final item = widget.entries[index];
            final jaKey = 'ja_$index';
            final viKey = 'vi_$index';
            final isPlayingJa = _isSpeaking && _activeKey == jaKey;
            final isPlayingVi = _isSpeaking && _activeKey == viKey;

            return Card(
              elevation: 1,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                item.japanese,
                                style: theme.textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              if (item.reading.trim().isNotEmpty) ...[
                                const SizedBox(height: 2),
                                Text(
                                  item.reading,
                                  style: theme.textTheme.bodySmall,
                                ),
                              ],
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: isPlayingJa ? 'Dừng đọc tiếng Nhật' : 'Nghe tiếng Nhật',
                          onPressed: () => _speak(
                            text: item.japanese,
                            langCode: 'ja-JP',
                            keyId: jaKey,
                          ),
                          icon: Icon(
                            isPlayingJa ? Icons.stop : Icons.volume_up,
                          ),
                        ),
                      ],
                    ),
                    const Divider(height: 14),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Expanded(
                          child: Text(
                            item.vietnamese,
                            style: theme.textTheme.bodyMedium,
                          ),
                        ),
                        IconButton(
                          tooltip: isPlayingVi ? 'Dừng đọc tiếng Việt' : 'Nghe tiếng Việt',
                          onPressed: () => _speak(
                            text: item.vietnamese,
                            langCode: 'vi-VN',
                            keyId: viKey,
                          ),
                          icon: Icon(
                            isPlayingVi ? Icons.stop : Icons.volume_up,
                          ),
                        ),
                      ],
                    ),
                    if (item.exampleJa != null &&
                        item.exampleJa!.trim().isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: theme.colorScheme.surfaceContainerHighest,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              item.exampleJa!,
                              style: theme.textTheme.bodySmall?.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            if (item.exampleVi != null &&
                                item.exampleVi!.trim().isNotEmpty) ...[
                              const SizedBox(height: 2),
                              Text(
                                item.exampleVi!,
                                style: theme.textTheme.bodySmall,
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            );
          },
        ),
      ],
    );
  }
}
