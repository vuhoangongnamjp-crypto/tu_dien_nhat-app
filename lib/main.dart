import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_tts/flutter_tts.dart';
import 'package:ruby_text/ruby_text.dart';

typedef WordItem = Map<String, String>;

void main() {
  runApp(const JapaneseDictionaryApp());
}

class JapaneseDictionaryApp extends StatelessWidget {
  const JapaneseDictionaryApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Từ Điển Tiếng Nhật N5 - N1',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.redAccent),
        useMaterial3: true,
      ),
      home: const DictionaryHomeScreen(),
    );
  }
}

class DictionaryHomeScreen extends StatefulWidget {
  const DictionaryHomeScreen({super.key});

  @override
  State<DictionaryHomeScreen> createState() => _DictionaryHomeScreenState();
}

class _DictionaryHomeScreenState extends State<DictionaryHomeScreen> {
  final FlutterTts flutterTts = FlutterTts();
  final TextEditingController _searchController = TextEditingController();

  List<WordItem> _allWords = [];
  List<WordItem> _foundWords = [];
  bool _isLoading = true;
  String? _errorMessage;

  String _selectedLevel = 'N1';
  String _selectedType = 'all';

  final List<String> _levels = [
    'Tất cả',
    'N5',
    'N4',
    'N3',
    'N2',
    'N1',
  ];

  final List<WordItem> _categories = [
    {'value': 'all', 'label': 'Tất cả'},
    {'value': 'kanji', 'label': 'Kanji'},
    {'value': 'vocab', 'label': 'Từ vựng'},
    {'value': 'grammar', 'label': 'Ngữ pháp'},
    {'value': 'reading', 'label': 'Đọc hiểu'},
  ];

  @override
  void initState() {
    super.initState();
    _initTts();
    _loadDictionaryData();
  }

  @override
  void dispose() {
    _searchController.dispose();
    flutterTts.stop();
    super.dispose();
  }

  Future<void> _initTts() async {
    await flutterTts.setLanguage('ja-JP');
    await flutterTts.setSpeechRate(0.5);
  }

  Future<void> _speak(String text) async {
    final cleanText = text.replaceAll('〜', '').replaceAll('～', '').trim();
    if (cleanText.isEmpty) return;
    await flutterTts.stop();
    await flutterTts.speak(cleanText);
  }

  String _normalizeLevel(String rawLevel) {
    final upper = rawLevel.toUpperCase();
    if (upper.contains('N5')) return 'N5';
    if (upper.contains('N4')) return 'N4';
    if (upper.contains('N3')) return 'N3';
    if (upper.contains('N2')) return 'N2';
    if (upper.contains('N1')) return 'N1';
    return 'N1';
  }

  Future<void> _loadDictionaryData() async {
    try {
      final String response =
          await rootBundle.loadString('assets/dictionary.json');
      final List<dynamic> data = json.decode(response);

      final List<WordItem> loadedWords = data.map((item) {
        final rawLevel = (item['level'] ?? 'N1').toString();
        return <String, String>{
          'type': (item['type'] ?? 'vocab').toString(),
          'level': _normalizeLevel(rawLevel),
          'kanji': (item['kanji'] ?? '').toString(),
          'hiragana': (item['hiragana'] ?? '').toString(),
          'romaji': (item['romaji'] ?? '').toString(),
          'meaning': (item['meaning'] ?? '').toString(),
          'example': (item['example'] ?? '').toString(),
        };
      }).toList();

      setState(() {
        _allWords = loadedWords;
        _isLoading = false;
      });
      _applyFilters();
    } catch (e) {
      setState(() {
        _isLoading = false;
        _errorMessage =
            'Không đọc được file assets/dictionary.json.\nChi tiết lỗi: $e';
      });
    }
  }

  void _applyFilters() {
    final keyword = _searchController.text.toLowerCase().trim();

    final List<WordItem> results = _allWords.where((word) {
      final matchesLevel =
          _selectedLevel == 'Tất cả' || word['level'] == _selectedLevel;
      final matchesType =
          _selectedType == 'all' || word['type'] == _selectedType;
      final matchesKeyword = keyword.isEmpty ||
          word['kanji']!.toLowerCase().contains(keyword) ||
          word['hiragana']!.contains(keyword) ||
          word['romaji']!.toLowerCase().contains(keyword) ||
          word['meaning']!.toLowerCase().contains(keyword) ||
          word['example']!.toLowerCase().contains(keyword);

      return matchesLevel && matchesType && matchesKeyword;
    }).toList();

    setState(() {
      _foundWords = results;
    });
  }

  int _countByTypeInCurrentLevel(String type) {
    return _allWords.where((word) {
      final matchesLevel =
          _selectedLevel == 'Tất cả' || word['level'] == _selectedLevel;
      final matchesType = type == 'all' || word['type'] == type;
      return matchesLevel && matchesType;
    }).length;
  }

  Map<String, dynamic> _getTypeBadge(String type) {
    switch (type) {
      case 'kanji':
        return {'label': 'Kanji', 'color': Colors.purple};
      case 'grammar':
        return {'label': 'Ngữ pháp', 'color': Colors.blue};
      case 'reading':
        return {'label': 'Đọc hiểu', 'color': Colors.green};
      case 'vocab':
      default:
        return {'label': 'Từ vựng', 'color': Colors.orange};
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          "Tiếng Nhật JLPT ($_selectedLevel)",
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        backgroundColor: Colors.redAccent,
        foregroundColor: Colors.white,
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _errorMessage != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(16.0),
                    child: Text(
                      _errorMessage!,
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Colors.red, fontSize: 16),
                    ),
                  ),
                )
              : Padding(
                  padding: const EdgeInsets.all(12.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      TextField(
                        controller: _searchController,
                        onChanged: (_) => _applyFilters(),
                        decoration: InputDecoration(
                          hintText:
                              'Tìm Kanji, Từ vựng, Ngữ pháp, Đọc hiểu...',
                          prefixIcon: const Icon(Icons.search),
                          suffixIcon: IconButton(
                            icon: const Icon(Icons.clear),
                            onPressed: () {
                              _searchController.clear();
                              _applyFilters();
                            },
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      SizedBox(
                        height: 40,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          itemCount: _levels.length,
                          separatorBuilder: (_, __) => const SizedBox(width: 8),
                          itemBuilder: (context, index) {
                            final level = _levels[index];
                            final isSelected = _selectedLevel == level;
                            return ChoiceChip(
                              label: Text(level),
                              selected: isSelected,
                              selectedColor: Colors.redAccent,
                              labelStyle: TextStyle(
                                color:
                                    isSelected ? Colors.white : Colors.black87,
                                fontWeight: FontWeight.bold,
                              ),
                              onSelected: (selected) {
                                if (selected) {
                                  setState(() {
                                    _selectedLevel = level;
                                  });
                                  _applyFilters();
                                }
                              },
                            );
                          },
                        ),
                      ),
                      const SizedBox(height: 8),
                      SizedBox(
                        height: 40,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          itemCount: _categories.length,
                          separatorBuilder: (_, __) => const SizedBox(width: 8),
                          itemBuilder: (context, index) {
                            final cat = _categories[index];
                            final value = cat['value']!;
                            final count = _countByTypeInCurrentLevel(value);
                            final isSelected = _selectedType == value;

                            return FilterChip(
                              label: Text("${cat['label']} ($count)"),
                              selected: isSelected,
                              selectedColor:
                                  Colors.redAccent.withValues(alpha: 0.15),
                              checkmarkColor: Colors.redAccent,
                              labelStyle: TextStyle(
                                color: isSelected
                                    ? Colors.redAccent
                                    : Colors.black87,
                                fontWeight: isSelected
                                    ? FontWeight.bold
                                    : FontWeight.normal,
                              ),
                              onSelected: (_) {
                                setState(() {
                                  _selectedType = value;
                                });
                                _applyFilters();
                              },
                            );
                          },
                        ),
                      ),
                      const SizedBox(height: 8),
                      Expanded(
                        child: _foundWords.isNotEmpty
                            ? ListView.builder(
                                itemCount: _foundWords.length,
                                itemBuilder: (context, index) {
                                  final item = _foundWords[index];
                                  final type = item['type']!;
                                  final isReading = type == 'reading';
                                  final badge = _getTypeBadge(type);
                                  final MaterialColor badgeColor =
                                      badge['color'];
                                  final meaningText = item['meaning'] ?? '';
                                  final exampleText = item['example'] ?? '';

                                  return Card(
                                    elevation: 2,
                                    margin:
                                        const EdgeInsets.symmetric(vertical: 6),
                                    child: Padding(
                                      padding: const EdgeInsets.all(14.0),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            children: [
                                              Container(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                        horizontal: 8,
                                                        vertical: 2),
                                                decoration: BoxDecoration(
                                                  color: Colors.redAccent,
                                                  borderRadius:
                                                      BorderRadius.circular(6),
                                                ),
                                                child: Text(
                                                  item['level']!,
                                                  style: const TextStyle(
                                                    fontSize: 12,
                                                    fontWeight: FontWeight.bold,
                                                    color: Colors.white,
                                                  ),
                                                ),
                                              ),
                                              const SizedBox(width: 8),
                                              Container(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                        horizontal: 8,
                                                        vertical: 2),
                                                decoration: BoxDecoration(
                                                  color: badgeColor.shade50,
                                                  borderRadius:
                                                      BorderRadius.circular(6),
                                                  border: Border.all(
                                                      color: badgeColor),
                                                ),
                                                child: Text(
                                                  badge['label'],
                                                  style: TextStyle(
                                                    fontSize: 12,
                                                    fontWeight: FontWeight.bold,
                                                    color: badgeColor.shade800,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                          const SizedBox(height: 10),
                                          Row(
                                            mainAxisAlignment:
                                                MainAxisAlignment.spaceBetween,
                                            children: [
                                              Expanded(
                                                child: isReading
                                                    ? Text(
                                                        item['kanji']!,
                                                        style: const TextStyle(
                                                          fontSize: 18,
                                                          fontWeight:
                                                              FontWeight.bold,
                                                          color: Colors.black87,
                                                        ),
                                                      )
                                                    : RubyText(
                                                        [
                                                          RubyTextData(
                                                            item['kanji']!,
                                                            ruby: item[
                                                                'hiragana']!,
                                                          ),
                                                        ],
                                                        style: TextStyle(
                                                          fontSize:
                                                              type == 'kanji'
                                                                  ? 34
                                                                  : 22,
                                                          fontWeight:
                                                              FontWeight.bold,
                                                          color: Colors.black87,
                                                        ),
                                                        rubyStyle:
                                                            const TextStyle(
                                                          fontSize: 13,
                                                          color:
                                                              Colors.redAccent,
                                                        ),
                                                      ),
                                              ),
                                              IconButton(
                                                icon: const Icon(
                                                  Icons.volume_up,
                                                  color: Colors.redAccent,
                                                  size: 28,
                                                ),
                                                tooltip: 'Nghe phát âm',
                                                onPressed: () {
                                                  final speakText =
                                                      item['hiragana']!
                                                              .isNotEmpty
                                                          ? item['hiragana']!
                                                          : item['kanji']!;
                                                  _speak(speakText);
                                                },
                                              ),
                                            ],
                                          ),
                                          const SizedBox(height: 6),
                                          if (isReading) ...[
                                            Container(
                                              width: double.infinity,
                                              padding: const EdgeInsets.all(10),
                                              decoration: BoxDecoration(
                                                color: Colors.grey.shade100,
                                                borderRadius:
                                                    BorderRadius.circular(8),
                                              ),
                                              child: Text(
                                                meaningText,
                                                style: const TextStyle(
                                                  fontSize: 15,
                                                  height: 1.5,
                                                ),
                                              ),
                                            ),
                                          ] else ...[
                                            Text(
                                              "Nghĩa: $meaningText",
                                              style: const TextStyle(
                                                fontSize: 16,
                                                fontWeight: FontWeight.w500,
                                                height: 1.4,
                                              ),
                                            ),
                                            if (exampleText.isNotEmpty) ...[
                                              const Divider(),
                                              Text(
                                                "Ví dụ: $exampleText",
                                                style: TextStyle(
                                                  fontSize: 13,
                                                  color: Colors.grey[700],
                                                ),
                                              ),
                                            ],
                                          ],
                                        ],
                                      ),
                                    ),
                                  );
                                },
                              )
                            : Center(
                                child: Text(
                                  "Chưa có dữ liệu cho mục này ở cấp $_selectedLevel",
                                  style: const TextStyle(fontSize: 16),
                                ),
                              ),
                      ),
                    ],
                  ),
                ),
    );
  }
}