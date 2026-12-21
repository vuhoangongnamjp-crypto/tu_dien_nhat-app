import 'package:material_ui/material_ui.dart';
import 'tts_reader.dart';

class BilingualEntry {
  final String level;
  final String category; // 'kanji' | 'vocab'
  final String japanese;
  final String reading;
  final String romaji;
  final String vietnamese;
  final String? exampleJa;
  final String? exampleVi;

  const BilingualEntry({
    this.level = 'ALL',
    this.category = 'vocab',
    required this.japanese,
    required this.reading,
    this.romaji = '',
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
  final bool shrinkWrap;

  const BilingualDictionaryWidget({
    super.key,
    required this.entries,
    this.initialLevel,
    this.initialCategory,
    this.title = 'Đọc Song Ngữ Nhật - Việt (Kanji & Từ vựng)',
    this.shrinkWrap = true,
  });

  @override
  State<BilingualDictionaryWidget> createState() =>
      _BilingualDictionaryWidgetState();
}

class _BilingualDictionaryWidgetState extends State<BilingualDictionaryWidget> {
  String _selectedLevel = 'ALL';
  String _selectedCategory = 'all'; // 'all' | 'kanji' | 'vocab'
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';

  static const List<String> _levels = ['ALL', 'N5', 'N4', 'N3', 'N2', 'N1'];

  @override
  void initState() {
    super.initState();
    if (widget.initialLevel != null &&
        _levels.contains(widget.initialLevel!.toUpperCase())) {
      _selectedLevel = widget.initialLevel!.toUpperCase();
    }
    if (widget.initialCategory != null &&
        ['all', 'kanji', 'vocab']
            .contains(widget.initialCategory!.toLowerCase())) {
      _selectedCategory = widget.initialCategory!.toLowerCase();
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    TtsReader.stop();
    super.dispose();
  }

  String _normalizeSearchText(String value) =>
      value.toLowerCase().replaceAll(RegExp(r'\\s+'), ' ').trim();

  List<BilingualEntry> get _filteredEntries {
    final keywords = _normalizeSearchText(_searchQuery)
        .split(' ')
        .where((word) => word.isNotEmpty)
        .toList();

    return widget.entries.where((e) {
      final matchLevel =
          _selectedLevel == 'ALL' || e.level.toUpperCase() == _selectedLevel;
      final matchCat = _selectedCategory == 'all' ||
          e.category.toLowerCase() == _selectedCategory;

      // Search every field together so a multi-word query can match across
      // Japanese, kana, romaji, Vietnamese meaning, and example sentences.
      final searchableText = _normalizeSearchText([
        e.japanese,
        e.reading,
        e.romaji,
        e.vietnamese,
        e.exampleJa ?? '',
        e.exampleVi ?? '',
      ].join(' '));
      final matchSearch = keywords.isEmpty ||
          keywords.every(searchableText.contains);

      return matchLevel && matchCat && matchSearch;
    }).toList();
  }

  String _japaneseSpeechFor(BilingualEntry item) {
    final reading = item.reading.trim();
    return reading.isNotEmpty ? reading : item.japanese;
  }

  Widget _buildList(
      ThemeData theme, List<BilingualEntry> items, TtsPlaybackState playback) {
    if (items.isEmpty) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 20),
        child: Center(child: Text('Không có dữ liệu phù hợp bộ lọc.')),
      );
    }

    return ListView.separated(
      shrinkWrap: widget.shrinkWrap,
      physics: widget.shrinkWrap ? const NeverScrollableScrollPhysics() : null,
      itemCount: items.length,
      separatorBuilder: (_, __) => const SizedBox(height: 10),
      itemBuilder: (context, index) {
        final item = items[index];
        final keyPrefix = 'bd_${_selectedLevel}_${_selectedCategory}_$index';
        final jaKey = '${keyPrefix}_ja';
        final viKey = '${keyPrefix}_vi';
        final comboKey = '${keyPrefix}_combo';
        final isPlayingJa = playback.isSpeaking && playback.activeKey == jaKey;
        final isPlayingVi = playback.isSpeaking && playback.activeKey == viKey;
        final isPlayingCombo =
            playback.isSpeaking && playback.activeKey == comboKey;
        final jaSpeech = _japaneseSpeechFor(item);

        return Card(
          color: Colors.white,
          surfaceTintColor: Colors.transparent,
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
                    FilledButton.tonalIcon(
                      onPressed: () => TtsReader.speakBilingual(
                        japaneseText: jaSpeech,
                        vietnameseText: item.vietnamese,
                        keyId: comboKey,
                      ),
                      icon: Icon(
                        isPlayingCombo ? Icons.stop : Icons.record_voice_over,
                        size: 18,
                      ),
                      label: Text(isPlayingCombo ? 'Dừng' : 'Song ngữ'),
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
                      tooltip: 'Đọc tiếng Nhật (ja-JP)',
                      onPressed: () => TtsReader.speakJapanese(
                        jaSpeech,
                        keyId: jaKey,
                      ),
                      icon: Icon(
                        isPlayingJa ? Icons.stop : Icons.volume_up,
                        color: isPlayingJa ? Colors.redAccent : null,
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
                      tooltip: 'Đọc tiếng Việt (vi-VN)',
                      onPressed: () => TtsReader.speakVietnamese(
                        item.vietnamese,
                        keyId: viKey,
                      ),
                      icon: Icon(
                        isPlayingVi ? Icons.stop : Icons.volume_up,
                        color: isPlayingVi ? Colors.blueAccent : null,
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
                      color: const Color(0xFFF3F5F8),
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
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final items = _filteredEntries;

    return ValueListenableBuilder<TtsPlaybackState>(
      valueListenable: TtsReader.state,
      builder: (context, playback, _) {
        final header = Column(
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
                if (playback.isSpeaking)
                  TextButton.icon(
                    onPressed: TtsReader.stop,
                    icon: const Icon(Icons.stop, size: 18),
                    label: const Text('Dừng'),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _searchController,
              onChanged: (value) {
                TtsReader.stop();
                setState(() => _searchQuery = value);
              },
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                hintText: 'Tìm Kanji, Hiragana, Romaji hoặc nghĩa tiếng Việt...',
                hintStyle: const TextStyle(color: Color(0xFF858B96), fontSize: 14),
                prefixIcon: const Icon(Icons.search, color: Color(0xFF963D43)),
                suffixIcon: _searchQuery.isEmpty
                    ? null
                    : IconButton(
                        tooltip: 'Xóa tìm kiếm',
                        onPressed: () {
                          _searchController.clear();
                          setState(() => _searchQuery = '');
                        },
                        icon: const Icon(Icons.close),
                      ),
                filled: true,
                fillColor: Colors.white,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 14,
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: const BorderSide(color: Color(0xFFE2E5EA)),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: const BorderSide(color: Color(0xFFE2E5EA)),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: const BorderSide(color: Color(0xFF963D43), width: 1.6),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Tìm thấy ${items.length} / ${widget.entries.length} mục',
              style: theme.textTheme.bodySmall?.copyWith(
                color: const Color(0xFF667085),
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final lvl in _levels)
                  ChoiceChip(
                    label: Text(lvl == 'ALL' ? 'Tất cả cấp' : lvl),
                    selected: _selectedLevel == lvl,
                    onSelected: (_) {
                      TtsReader.stop();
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
                    TtsReader.stop();
                    setState(() => _selectedCategory = 'all');
                  },
                ),
                ChoiceChip(
                  label: const Text('Kanji'),
                  selected: _selectedCategory == 'kanji',
                  onSelected: (_) {
                    TtsReader.stop();
                    setState(() => _selectedCategory = 'kanji');
                  },
                ),
                ChoiceChip(
                  label: const Text('Từ vựng'),
                  selected: _selectedCategory == 'vocab',
                  onSelected: (_) {
                    TtsReader.stop();
                    setState(() => _selectedCategory = 'vocab');
                  },
                ),
              ],
            ),
            const SizedBox(height: 12),
          ],
        );

        if (!widget.shrinkWrap) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              header,
              Expanded(child: _buildList(theme, items, playback)),
            ],
          );
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            header,
            _buildList(theme, items, playback),
          ],
        );
      },
    );
  }
}
