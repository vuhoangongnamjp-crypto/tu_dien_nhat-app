import 'package:url_launcher/url_launcher.dart';
import 'user_account_auth.dart';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_tts/flutter_tts.dart';
import 'package:ruby_text/ruby_text.dart';
import 'screens/dokkai_screen.dart';
import 'cuoc_song_nhat_ban_section.dart';
import 'tts_reader.dart';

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
  String _selectedType = 'kanji';
  bool _isKanjiGridMode = false;
  UserAccountProfile? _currentUser;

  final List<String> _levels = ['Tất cả', 'N5', 'N4', 'N3', 'N2', 'N1', 'Cuộc sống Nhật Bản'];

  final List<WordItem> _categories = [
    {'value': 'kanji', 'label': 'Kanji'},
    {'value': 'vocab', 'label': 'Từ vựng'},
    {'value': 'grammar', 'label': 'Ngữ pháp'},
    {'value': 'reading', 'label': 'Đọc hiểu'},
    {'value': 'all', 'label': 'Tất cả'},
    {'value': 'life', 'label': 'Cuộc sống Nhật Bản'},
  ];

  @override
  void initState() {
    super.initState();
    _initTts();
    _loadDictionaryData();
    AccountStore.loadProfile().then((p) {
      if (mounted && p != null) setState(() => _currentUser = p);
    });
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

  Future<void> _openAdminContactLink() async {
    final uri = Uri.parse('https://www.facebook.com/Vuhoangongnam/?locale=vi_VN');
    try {
      await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
        webOnlyWindowName: '_blank',
      );
    } catch (_) {}
  }

  Future<void> _loadDictionaryData() async {
    try {
      final String response =
          await rootBundle.loadString('assets/dictionary.json');
      final List<dynamic> data = json.decode(response);

      final Map<String, int> counters = {};

      final List<WordItem> loadedWords = data.map((item) {
        final type = (item['type'] ?? 'vocab').toString().trim().toLowerCase();
        final level = _normalizeLevel((item['level'] ?? 'N1').toString());
        final counterKey = '${level}_$type';
        counters[counterKey] = (counters[counterKey] ?? 0) + 1;

        return <String, String>{
          'order': counters[counterKey].toString(),
          'type': type,
          'level': level,
          'kanji': (item['kanji'] ?? '').toString().trim(),
          'hiragana': (item['hiragana'] ?? '').toString().trim(),
          'romaji': (item['romaji'] ?? '').toString().trim(),
          'meaning': (item['meaning'] ?? '').toString().trim(),
          'example': (item['example'] ?? '').toString().trim(),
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
          word['example']!.toLowerCase().contains(keyword) ||
          word['order'] == keyword;

      return matchesLevel && matchesType && matchesKeyword;
    }).toList();

    results.sort((a, b) {
      final orderA = int.tryParse(a['order'] ?? '0') ?? 0;
      final orderB = int.tryParse(b['order'] ?? '0') ?? 0;
      return orderA.compareTo(orderB);
    });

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

  void _showKanjiDetailDialog(WordItem item, int totalInFilter) {
    final meaningText = item['meaning'] ?? '';
    final exampleText = item['example'] ?? '';
    final hiraganaText = item['hiragana'] ?? '';
    final kanjiText = item['kanji'] ?? '';

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) {
        return Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 16),
                  decoration: BoxDecoration(
                    color: Colors.grey.shade300,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: Colors.redAccent,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      "${item['level']} • Chữ #${item['order']}/$totalInFilter",
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 13,
                      ),
                    ),
                  ),
                  IconButton.filledTonal(
                    icon: const Icon(Icons.volume_up, color: Colors.redAccent),
                    onPressed: () {
                      final speakText =
                          hiraganaText.isNotEmpty ? hiraganaText : kanjiText;
                      _speak(speakText);
                    },
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Center(
                child: Container(
                  width: 110,
                  height: 110,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: Colors.purple.shade50,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: Colors.purple.shade200, width: 2),
                  ),
                  child: Text(
                    kanjiText,
                    style: const TextStyle(
                      fontSize: 56,
                      fontWeight: FontWeight.bold,
                      color: Colors.black87,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              if (hiraganaText.isNotEmpty) ...[
                Text(
                  "Âm đọc: $hiraganaText",
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w600,
                    color: Colors.redAccent,
                  ),
                ),
                const SizedBox(height: 8),
              ],
              Text(
                "Hán Việt & Nghĩa: $meaningText",
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.bold,
                  height: 1.4,
                ),
              ),
              if (exampleText.isNotEmpty) ...[
                const Divider(height: 24),
                const Text(
                  "Từ ghép / Ví dụ:",
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: Colors.grey,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  exampleText,
                  style: const TextStyle(fontSize: 15, height: 1.5),
                ),
              ],
            ],
          ),
        );
      },
    );
  }

  Widget _buildKanjiGridView() {
    final totalCount = _countByTypeInCurrentLevel('kanji');
    return GridView.builder(
      itemCount: _foundWords.length,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        crossAxisSpacing: 8,
        mainAxisSpacing: 8,
        childAspectRatio: 0.92,
      ),
      itemBuilder: (context, index) {
        final item = _foundWords[index];
        return InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () => _showKanjiDetailDialog(item, totalCount),
          child: Card(
            elevation: 2,
            margin: EdgeInsets.zero,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: BorderSide(color: Colors.purple.shade100),
            ),
            child: Padding(
              padding: const EdgeInsets.all(6.0),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        "#${item['order']}",
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          color: Colors.purple.shade700,
                        ),
                      ),
                      GestureDetector(
                        onTap: () {
                          final speakText = item['hiragana']!.isNotEmpty
                              ? item['hiragana']!
                              : item['kanji']!;
                          _speak(speakText);
                        },
                        child: const Icon(
                          Icons.volume_up,
                          size: 16,
                          color: Colors.redAccent,
                        ),
                      ),
                    ],
                  ),
                  Expanded(
                    child: Center(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          item['kanji']!,
                          style: const TextStyle(
                            fontSize: 34,
                            fontWeight: FontWeight.bold,
                            color: Colors.black87,
                          ),
                        ),
                      ),
                    ),
                  ),
                  Text(
                    item['meaning']!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: Colors.grey.shade800,
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildKanjiCard(WordItem item, int totalCount) {
    final meaningText = item['meaning'] ?? '';
    final exampleText = item['example'] ?? '';
    final hiraganaText = item['hiragana'] ?? '';

    return Card(
      elevation: 2,
      margin: const EdgeInsets.symmetric(vertical: 6),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => _showKanjiDetailDialog(item, totalCount),
        child: Padding(
          padding: const EdgeInsets.all(12.0),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 80,
                height: 100,
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
                decoration: BoxDecoration(
                  color: Colors.purple.shade50,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Colors.purple.shade200),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      "#${item['order']}",
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: Colors.purple.shade700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Expanded(
                      child: Center(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            item['kanji']!,
                            style: const TextStyle(
                              fontSize: 32,
                              fontWeight: FontWeight.bold,
                              height: 1.1,
                              color: Colors.black87,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: Colors.redAccent,
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            item['level']!,
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            meaningText,
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: Colors.black87,
                            ),
                          ),
                        ),
                        IconButton(
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(),
                          icon: const Icon(
                            Icons.volume_up,
                            color: Colors.redAccent,
                            size: 24,
                          ),
                          onPressed: () {
                            final speakText = hiraganaText.isNotEmpty
                                ? hiraganaText
                                : item['kanji']!;
                            _speak(speakText);
                          },
                        ),
                      ],
                    ),
                    if (hiraganaText.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(
                        "Âm đọc: $hiraganaText",
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                          color: Colors.purple.shade800,
                        ),
                      ),
                    ],
                    if (exampleText.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(
                        "Ví dụ: $exampleText",
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13,
                          color: Colors.grey.shade700,
                          height: 1.35,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildGeneralCard(WordItem item) {
    final type = item['type']!;
    final isReading = type == 'reading';
    final badge = _getTypeBadge(type);
    final MaterialColor badgeColor = badge['color'];
    final meaningText = item['meaning'] ?? '';
    final exampleText = item['example'] ?? '';
    final kanjiText = item['kanji'] ?? '';
    final hiraganaText = item['hiragana'] ?? '';

    return Card(
      elevation: 2,
      margin: const EdgeInsets.symmetric(vertical: 6),
      child: Padding(
        padding: const EdgeInsets.all(14.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: Colors.redAccent,
                    borderRadius: BorderRadius.circular(6),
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
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: badgeColor.shade50,
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: badgeColor),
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
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: isReading
                      ? Text(
                          kanjiText,
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: Colors.black87,
                          ),
                        )
                      : RubyText(
                          [RubyTextData(kanjiText, ruby: hiraganaText)],
                          style: const TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.bold,
                            color: Colors.black87,
                          ),
                          rubyStyle: const TextStyle(
                            fontSize: 13,
                            color: Colors.redAccent,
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
                        hiraganaText.isNotEmpty ? hiraganaText : kanjiText;
                    _speak(speakText);
                  },
                ),
              
                      OutlinedButton.icon(
                        onPressed: () async {
                          final res = await showDialog<UserAccountProfile>(
                            context: context,
                            builder: (_) => AccountAuthDialog(currentProfile: _currentUser),
                          );
                          if (res != null && mounted) {
                            setState(() => _currentUser = res);
                          }
                        },
                        icon: const Icon(Icons.account_circle, size: 16),
                        label: const Text('Tài khoản'),
                      ),
                      OutlinedButton.icon(
                        onPressed: _openAdminContactLink,
                        icon: const Icon(Icons.support_agent, size: 16),
                        label: const Text('Liên hệ với Admin'),
                      ),
                    ],
            ),
            const SizedBox(height: 6),
            if (isReading)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.grey.shade100,
                  borderRadius: const BorderRadius.all(Radius.circular(8)),
                ),
                child: Text(
                  meaningText,
                  style: const TextStyle(fontSize: 15, height: 1.5),
                ),
              )
            else ...[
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
                  style: TextStyle(fontSize: 13, color: Colors.grey[700]),
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final totalKanjiInLevel = _countByTypeInCurrentLevel('kanji');

    return Scaffold(
      appBar: AppBar(
        title: Text(
          "Tiếng Nhật JLPT ($_selectedLevel)",
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        backgroundColor: Colors.redAccent,
        foregroundColor: Colors.white,
        actions: [
          PopupMenuButton<String>(
            tooltip: 'Tài khoản & Đăng nhập',
            icon: Icon(
              _currentUser == null ? Icons.account_circle_outlined : Icons.account_circle,
            ),
            onSelected: (value) async {
              if (value == 'auth') {
                final res = await showDialog<UserAccountProfile>(
                  context: context,
                  builder: (_) => AccountAuthDialog(currentProfile: _currentUser),
                );
                if (res != null && mounted) {
                  setState(() => _currentUser = res);
                }
              } else if (value == 'logout') {
                await AccountStore.clearProfile();
                if (mounted) {
                  setState(() => _currentUser = null);
                }
              }
            },
            itemBuilder: (context) => [
              PopupMenuItem<String>(
                value: 'auth',
                child: Text(
                  _currentUser == null
                      ? 'Tạo tài khoản / Đăng nhập (Gmail, FB, TikTok, LINE)'
                      : '${_currentUser!.name} (${_currentUser!.provider}) - Đổi/Sửa',
                ),
              ),
              if (_currentUser != null)
                const PopupMenuItem<String>(
                  value: 'logout',
                  child: Text('Đăng xuất'),
                ),
            ],
          ),
          IconButton(
            icon: const Icon(Icons.menu_book),
            tooltip: 'Luyện đọc hiểu N3',
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const DokkaiScreen()),
              );
            },
          ),
          if (_selectedType == 'kanji')
            IconButton(
              icon: Icon(_isKanjiGridMode ? Icons.view_list : Icons.grid_view),
              tooltip: _isKanjiGridMode
                  ? 'Chuyển sang dạng Danh sách'
                  : 'Chuyển sang dạng Lưới 400 chữ',
              onPressed: () {
                setState(() {
                  _isKanjiGridMode = !_isKanjiGridMode;
                });
              },
            ),
        ],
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
                              'Tìm Kanji, âm Hán Việt, số thứ tự (1-400)...',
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
                        if (level == 'Cuộc sống Nhật Bản') {
                          _selectedType = 'life';
                        } else if (_selectedType == 'life') {
                          _selectedType = 'kanji';
                        }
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
                            ? (_selectedType == 'kanji' && _isKanjiGridMode)
                                ? _buildKanjiGridView()
                                : ListView.builder(
                                    itemCount: _foundWords.length,
                                    itemBuilder: (context, index) {
                                      final item = _foundWords[index];
                                      if (item['type'] == 'kanji') {
                                        return _buildKanjiCard(
                                            item, totalKanjiInLevel);
                                      }
                                      return _buildGeneralCard(item);
                                    },
                                  )
                            : (_selectedType == 'life'
                                    ? const SingleChildScrollView(
                                        padding: EdgeInsets.all(12),
                                        child: CuocSongNhatBanSection(initiallyExpanded: true),
                                      )
                                    : Center(
                                        child: Text(
                                          "Chưa có dữ liệu cho mục này ở cấp $_selectedLevel",
                                          style: const TextStyle(fontSize: 16),
                                        ),
                                      )),
                      ),
                    ],
                  ),
                ),
    );
  }
}
