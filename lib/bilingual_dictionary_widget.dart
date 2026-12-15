import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_tts/flutter_tts.dart';

class BilingualEntry {
  final String level;
  final String category; // 'kanji' | 'vocab'
  final String japanese;
  final String reading;
  final String vietnamese;
  final String? exampleJa;
  final String? exampleVi;

  const BilingualEntry({
    this.level = 'ALL',
    this.category = 'vocab',
    required this.japanese,
    required this.reading,
    required this.vietnamese,
    this.exampleJa,
    this.exampleVi,
  });
}

class BilingualDictionaryWidget extends StatefulWidget {
  final List<BilingualEntry> entries;
  final String? initialLevel;
  final String? initialCategory;
  final String title;

  const BilingualDictionaryWidget({
    super.key,
    required this.entries,
    this.initialLevel,
    this.initialCategory,
    this.title = 'Đọc Song Ngữ Nhật - Việt (Kanji & Từ vựng)',
  });

  @override
  State<BilingualDictionaryWidget> createState() =>
      _BilingualDictionaryWidgetState();
}

class _BilingualDictionaryWidgetState extends State<BilingualDictionaryWidget> {
  final FlutterTts _flutterTts = FlutterTts();

  String _selectedLevel = 'ALL';
  String _selectedCategory = 'all'; // 'all' | 'kanji' | 'vocab'
  String? _activeKey;
  bool _isSpeaking = false;

  static const List<String> _levels = ['ALL', 'N5', 'N4', 'N3', 'N2', 'N1'];

  @override
  void initState() {
    super.initState();
    if (widget.initialLevel != null &&
        _levels.contains(widget.initialLevel!.toUpperCase())) {
      _selectedLevel = widget.initialLevel!.toUpperCase();
    }
    if (widget.initialCategory != null &&
        ['all', 'kanji', 'vocab'].contains(widget.initialCategory!.toLowerCase())) {
      _selectedCategory = widget.initialCategory!.toLowerCase();
    }
    _setupTts();
  }

  Future<void> _setupTts() async {
    try {
      if (!kIsWeb) {
        await _flutterTts.awaitSpeakCompletion(true);
      }

      _flutterTts.setStartHandler(() {
        if (!mounted) return;
        setState(() => _isSpeaking = true);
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
    } catch (_) {}
  }

  Future<void> _speakText({
    required String text,
    required String langCode,
    required String keyId,
  }) async {
    final cleaned = text.trim();
    if (cleaned.isEmpty) return;

    if (_isSpeaking && _activeKey == keyId) {
      await _stopAll();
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

  Future<void> _speakBilingual(BilingualEntry item, int index) async {
    final comboKey = 'combo_$index';
    if (_isSpeaking && _activeKey == comboKey) {
      await _stopAll();
      return;
    }

    try {
      await _flutterTts.stop();
    } catch (_) {}

    if (!mounted) return;
    setState(() {
      _activeKey = comboKey;
      _isSpeaking = true;
    });

    try {
      await _flutterTts.setLanguage('ja-JP');
      await _flutterTts.setSpeechRate(0.85);
      await _flutterTts.setPitch(1.0);
      await _flutterTts.speak(item.japanese.trim());

      if (!kIsWeb && item.vietnamese.trim().isNotEmpty) {
        await _flutterTts.setLanguage('vi-VN');
        await _flutterTts.setSpeechRate(0.95);
        await _flutterTts.speak(item.vietnamese.trim());
      }
    } catch (_) {}

    if (kIsWeb && mounted) {
      setState(() {
        _isSpeaking = false;
        _activeKey = null;
      });
    }
  }

  Future<void> _stopAll() async {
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

  List<BilingualEntry> get _filteredEntries {
    return widget.entries.where((e) {
      final matchLevel = _selectedLevel == 'ALL' ||
          e.level.toUpperCase() == _selectedLevel;
      final matchCat = _selectedCategory == 'all' ||
          e.category.toLowerCase() == _selectedCategory;
      return matchLevel && matchCat;
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final items = _filteredEntries;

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
                onPressed: _stopAll,
                icon: const Icon(Icons.stop, size: 18),
                label: const Text('Dừng'),
              ),
          ],
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final lvl in _levels)
              ChoiceChip(
                label: Text(lvl == 'ALL' ? 'Tất cả cấp' : lvl),
                selected: _selectedLevel == lvl,
                onSelected: (_) {
                  _stopAll();
                  setState(() => _selectedLevel = lvl);
                },
              ),
          ],
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            ChoiceChip(
              label: const Text('Kanji & Từ vựng'),
              selected: _selectedCategory == 'all',
              onSelected: (_) {
                _stopAll();
                setState(() => _selectedCategory = 'all');
              },
            ),
            ChoiceChip(
              label: const Text('Kanji'),
              selected: _selectedCategory == 'kanji',
              onSelected: (_) {
                _stopAll();
                setState(() => _selectedCategory = 'kanji');
              },
            ),
            ChoiceChip(
              label: const Text('Từ vựng'),
              selected: _selectedCategory == 'vocab',
              onSelected: (_) {
                _stopAll();
                setState(() => _selectedCategory = 'vocab');
              },
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (items.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 20),
            child: Center(child: Text('Không có dữ liệu phù hợp bộ lọc.')),
          )
        else
          ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: items.length,
            separatorBuilder: (_, __) => const SizedBox(height: 10),
            itemBuilder: (context, index) {
              final item = items[index];
              final jaKey = 'ja_$index';
              final viKey = 'vi_$index';
              final comboKey = 'combo_$index';
              final isPlayingJa = _isSpeaking && _activeKey == jaKey;
              final isPlayingVi = _isSpeaking && _activeKey == viKey;
              final isPlayingCombo = _isSpeaking && _activeKey == comboKey;

              return Card(
                elevation: 1,
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Chip(
                            visualDensity: VisualDensity.compact,
                            label: Text(item.level.toUpperCase()),
                          ),
                          const SizedBox(width: 6),
                          Chip(
                            visualDensity: VisualDensity.compact,
                            label: Text(
                              item.category.toLowerCase() == 'kanji'
                                  ? 'Kanji'
                                  : 'Từ vựng',
                            ),
                          ),
                          const Spacer(),
                          IconButton(
                            tooltip: 'Đọc song ngữ Nhật - Việt',
                            onPressed: () => _speakBilingual(item, index),
                            icon: Icon(
                              isPlayingCombo ? Icons.stop : Icons.record_voice_over,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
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
                            tooltip: 'Đọc tiếng Nhật',
                            onPressed: () => _speakText(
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
                            tooltip: 'Đọc tiếng Việt',
                            onPressed: () => _speakText(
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
