import 'dart:convert';
import 'dart:ui' show PlatformDispatcher;
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_web_plugins/url_strategy.dart';
import 'package:ruby_text/ruby_text.dart';
import 'bilingual_dictionary_widget.dart';
import 'screens/dokkai_screen.dart';
import 'screens/minami_dictionary_screen.dart';
import 'screens/chinese_vietnamese_reader_screen.dart';
// The Chinese dictionary lookup is separate from the existing bilingual reader.
import 'screens/minami_chinese_dictionary_screen.dart';
import 'screens/minami_chinese_lessons_screen.dart';
import 'screens/minami_voice_translate_screen.dart';
import 'screens/minami_3d_studio_screen.dart';
import 'cuoc_song_nhat_ban_section.dart';
import 'tts_reader.dart';
import 'social/japanese_social_hub.dart';
import 'social/minami_profile_page.dart';
import 'social/supabase_social_service.dart';
import 'user_account_auth.dart';
import 'screens/minami_home_shell.dart';
import 'screens/minami_bjt_lessons_screen.dart';
import 'features/driving_license/driving_license_screens.dart';
import 'screens/minami_section_navigation.dart';

typedef WordItem = Map<String, String>;

final GlobalKey<NavigatorState> minamiNavigatorKey =
    GlobalKey<NavigatorState>();

/// Friendly release-mode fallback UI replacing Flutter's default grey box.
class MinamiErrorFallbackWidget extends StatelessWidget {
  final FlutterErrorDetails? details;
  final String? message;

  const MinamiErrorFallbackWidget({
    super.key,
    this.details,
    this.message,
  });

  @override
  Widget build(BuildContext context) {
    final text = message ??
        'Đã xảy ra sự cố tạm thời khi hiển thị màn hình này. Bạn có thể quay lại hoặc về trang chủ để tiếp tục học.';
    return Material(
      color: const Color(0xFFFAF8F6),
      child: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.warning_amber_rounded,
                  size: 48,
                  color: Color(0xFF963D43),
                ),
                const SizedBox(height: 12),
                const Text(
                  'Không thể hiển thị màn hình',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF963D43),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  text,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 14, color: Colors.black87),
                ),
                const SizedBox(height: 16),
                Wrap(
                  spacing: 10,
                  runSpacing: 8,
                  alignment: WrapAlignment.center,
                  children: [
                    OutlinedButton.icon(
                      onPressed: () {
                        final nav = minamiNavigatorKey.currentState ??
                            Navigator.maybeOf(context);
                        if (nav != null && nav.canPop()) {
                          nav.pop();
                        }
                      },
                      icon: const Icon(Icons.arrow_back),
                      label: const Text('Quay lại'),
                    ),
                    FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFF963D43),
                        foregroundColor: Colors.white,
                      ),
                      onPressed: () {
                        final nav = minamiNavigatorKey.currentState ??
                            Navigator.maybeOf(context);
                        nav?.pushNamedAndRemoveUntil('/', (route) => false);
                      },
                      icon: const Icon(Icons.home_rounded),
                      label: const Text('Trang chủ'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

void installMinamiErrorHandlers() {
  FlutterError.onError = (FlutterErrorDetails details) {
    FlutterError.presentError(details);
    debugPrint('MINAMI FlutterError: ${details.exceptionAsString()}');
  };

  PlatformDispatcher.instance.onError = (Object error, StackTrace stack) {
    debugPrint('MINAMI Uncaught platform error: $error\n$stack');
    return true;
  };

  ErrorWidget.builder = (FlutterErrorDetails details) {
    return MinamiErrorFallbackWidget(details: details);
  };
}

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  // Supabase OAuth redirects back to a clean path URL. Flutter's default
  // hash URL strategy can prevent the web callback from being processed.
  // Keep the app on path URLs so Google login works after returning from
  // external browsers, including social-network in-app browsers.
  usePathUrlStrategy();
  installMinamiErrorHandlers();

  // Render the dictionary immediately. A slow or unavailable Supabase
  // initialization must never leave the Flutter web page on a blank screen.
  runApp(const JapaneseDictionaryApp());
}

class JapaneseDictionaryApp extends StatelessWidget {
  final bool enableSocialAutoInit;

  const JapaneseDictionaryApp({
    super.key,
    this.enableSocialAutoInit = true,
  });

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      navigatorKey: minamiNavigatorKey,
      debugShowCheckedModeBanner: false,
      title: 'Từ Điển Tiếng Nhật N5 - N1',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF963D43)),
        useMaterial3: true,
      ),
      builder: (context, child) => Column(
        children: [
          Expanded(child: child ?? const SizedBox.shrink()),
          MinamiSectionNavigation(
            navigatorKey: minamiNavigatorKey,
            initialIndex: MinamiSectionNavigation.initialIndexForUri(Uri.base),
          ),
        ],
      ),
      home: MinamiHomeShell(
        initialIndex: MinamiSectionNavigation.initialIndexForUri(Uri.base),
      ),
      onGenerateRoute: (settings) {
        final rawName = settings.name ?? '/';
        final uri = Uri.tryParse(rawName);
        final rawPath = uri?.path ?? rawName;
        var path = rawPath;
        while (path.length > 1 && path.endsWith('/')) {
          path = path.substring(0, path.length - 1);
        }
        final query = uri?.queryParameters ?? const <String, String>{};
        final q = (query['q'] ?? '').trim();

        switch (path) {
          case '/dictionary-ja':
            return MaterialPageRoute(
              settings: settings,
              builder: (_) => MinamiDictionaryScreen(
                entries: const [],
                initialQuery: q,
              ),
            );
          case '/dictionary-zh':
            return MaterialPageRoute(
              settings: settings,
              builder: (_) => MinamiChineseDictionaryScreen(
                initialQuery: q,
              ),
            );
          case '/interpreter':
          case '/voice-translate':
            final pair = query['pair'] == 'zh'
                ? VoiceInterpreterPair.viZh
                : VoiceInterpreterPair.viJa;
            return MaterialPageRoute(
              settings: settings,
              builder: (_) => MinamiVoiceTranslateScreen(initialPair: pair),
            );
          case '/chinese-lessons':
            return MaterialPageRoute(
              settings: settings,
              builder: (_) => const MinamiChineseLessonsScreen(),
            );
          case '/chinese-reader':
            return MaterialPageRoute(
              settings: settings,
              builder: (_) => const ChineseVietnameseReaderScreen(),
            );
          case '/bjt':
          case '/bjt-lessons':
            return MaterialPageRoute(
              settings: settings,
              builder: (_) => const MinamiBjtLessonsScreen(),
            );
          case '/driving-license':
            return MaterialPageRoute(
              settings: settings,
              builder: (_) => const DrivingLicenseHomeScreen(),
            );
          case '/japan-life':
            return MaterialPageRoute(
              settings: settings,
              builder: (_) => const MinamiHomeShell(initialIndex: 3),
            );
          case '/social':
            return MaterialPageRoute(
              settings: settings,
              builder: (_) => const JapaneseSocialHub(),
            );
          case '/studio-3d':
            return MaterialPageRoute(
              settings: settings,
              builder: (_) => const Minami3DStudioScreen(),
            );
          case '/register':
            return MaterialPageRoute(
              settings: settings,
              builder: (_) => DictionaryHomeScreen(
                enableSocialAutoInit: enableSocialAutoInit,
                openAuthOnStart: true,
              ),
            );
          case '/dictionary':
            return MaterialPageRoute(
              settings: settings,
              builder: (_) => DictionaryHomeScreen(
                enableSocialAutoInit: enableSocialAutoInit,
              ),
            );
          case '/':
          default:
            final requestedTab = int.tryParse(query['tab'] ?? '') ?? 0;
            final initialTab = requestedTab.clamp(0, 4);
            return MaterialPageRoute(
              settings: settings,
              builder: (_) => MinamiHomeShell(initialIndex: initialTab),
            );
        }
      },
      onUnknownRoute: (settings) => MaterialPageRoute(
        settings: settings,
        builder: (_) => const MinamiHomeShell(),
      ),
    );
  }
}

class DictionaryHomeScreen extends StatefulWidget {
  final bool enableSocialAutoInit;
  final bool openAuthOnStart;

  const DictionaryHomeScreen({
    super.key,
    this.enableSocialAutoInit = true,
    this.openAuthOnStart = false,
  });

  @override
  State<DictionaryHomeScreen> createState() => _DictionaryHomeScreenState();
}

class _DictionaryHomeScreenState extends State<DictionaryHomeScreen> {
  final TextEditingController _searchController = TextEditingController();
  final TextEditingController _quickDictionaryController =
      TextEditingController();

  List<WordItem> _allWords = [];
  List<WordItem> _foundWords = [];
  bool _isLoading = true;
  String? _errorMessage;

  String _selectedLevel = 'N1';
  String _selectedType = 'kanji';
  bool _isKanjiGridMode = false;
  UserAccountProfile? _currentUser;
  bool _googleLoginLoading = false;
  bool _handledSocialQuery = false;

  final List<String> _levels = [
    'Tất cả',
    'N5',
    'N4',
    'N3',
    'N2',
    'N1',
    'Cuộc sống Nhật Bản'
  ];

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

    _loadDictionaryData();

    if (widget.enableSocialAutoInit) {
      // Initialize account services after the UI is already visible.
      // Keep the dictionary usable even if the network service is slow.
      SupabaseSocialService.initialize().then((_) {
        if (!mounted) return;
        _syncAuthenticatedProfile();
        _maybeOpenSocialFromQuery();
        if (widget.openAuthOnStart && mounted) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) _openMainAccount(startWithSignUp: true);
          });
        }
      }).catchError((Object e) {
        debugPrint('MINAMI Supabase init warning: $e');
      });
    } else {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _maybeOpenSocialFromQuery();
      });
    }
  }

  void _maybeOpenSocialFromQuery() {
    if (_handledSocialQuery || !mounted) return;
    _handledSocialQuery = true;
    try {
      final uri = Uri.base;
      if (uri.queryParameters['minami_social'] != '1') return;

      if (!SupabaseSocialService.instance.isLoggedIn) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Bạn có thể đăng nhập để truy cập đầy đủ cộng đồng MINAMI.',
            ),
          ),
        );
        return;
      }

      // OAuth return should restore the MINAMI learning home. Opening the
      // community automatically creates an extra history entry; Back can
      // then send learners out of the app or into a stale SNS URL.
      Navigator.of(context).pushNamedAndRemoveUntil('/', (route) => false);
    } catch (e) {
      debugPrint('MINAMI social query redirect skipped: $e');
    }
  }

  void _syncAuthenticatedProfile() {
    final user = SupabaseSocialService.instance.currentUser;
    if (user == null) {
      if (mounted) setState(() => _currentUser = null);
      return;
    }
    final metadata = user.userMetadata ?? <String, dynamic>{};
    final name = (metadata['full_name'] ?? metadata['name'] ?? user.email ?? 'Học viên MINAMI').toString();
    if (mounted) {
      setState(() => _currentUser = UserAccountProfile(
        name: name,
        emailOrHandle: user.email ?? user.id,
        provider: 'Supabase',
      ));
    }
  }

  Future<void> _openMainAccount({bool startWithSignUp = false}) async {
    await showDialog<bool>(
      context: context,
      builder: (_) => SocialAuthDialog(startWithSignUp: startWithSignUp),
    );
    if (mounted) _syncAuthenticatedProfile();
  }


  Future<void> _continueWithGoogle() async {
    if (_googleLoginLoading) return;
    setState(() => _googleLoginLoading = true);
    try {
      await SupabaseSocialService.instance.signInWithGoogle();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Không thể kết nối Google: $e')),
      );
    } finally {
      if (mounted) setState(() => _googleLoginLoading = false);
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    _quickDictionaryController.dispose();
    TtsReader.stop();
    super.dispose();
  }

  String _itemKey(WordItem item, String suffix) =>
      '${item['level']}_${item['type']}_${item['order']}_${item['kanji']}_$suffix';

  String _japaneseSpeechFor(WordItem item) {
    final hiragana = (item['hiragana'] ?? '').trim();
    final kanji = (item['kanji'] ?? '').trim();
    return hiragana.isNotEmpty ? hiragana : kanji;
  }

  String _vietnameseSpeechFor(WordItem item) {
    return (item['meaning'] ?? '').trim();
  }

  bool _hasJapaneseChars(String text) =>
      RegExp(r'[\u3040-\u30FF\u4E00-\u9FAF]').hasMatch(text);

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

  void _openBilingualDictionaryScreen() {
    TtsReader.stop();
    final entries = _allWords
        .where((w) => w['type'] == 'kanji' || w['type'] == 'vocab')
        .map((w) {
      final ex = (w['example'] ?? '').trim();
      return BilingualEntry(
        level: w['level'] ?? 'N1',
        category: w['type'] ?? 'vocab',
        japanese: w['kanji'] ?? '',
        reading: w['hiragana'] ?? '',
        romaji: w['romaji'] ?? '',
        vietnamese: w['meaning'] ?? '',
        exampleJa: ex.isNotEmpty && _hasJapaneseChars(ex) ? ex : null,
      );
    }).toList();

    final initLevel = ['N5', 'N4', 'N3', 'N2', 'N1'].contains(_selectedLevel)
        ? _selectedLevel
        : 'ALL';
    final initCategory = (_selectedType == 'kanji' || _selectedType == 'vocab')
        ? _selectedType
        : 'all';

    Navigator.of(context)
        .push(
          MaterialPageRoute(
            builder: (_) => Scaffold(
              appBar: AppBar(
                title: const Text('Đọc Song Ngữ Kanji & Từ vựng'),
                backgroundColor: Colors.redAccent,
                foregroundColor: Colors.white,
              ),
              body: Container(
                color: const Color(0xFFF7F7F5),
                padding: const EdgeInsets.all(12),
                child: BilingualDictionaryWidget(
                  entries: entries,
                  initialLevel: initLevel,
                  initialCategory: initCategory,
                  shrinkWrap: false,
                ),
              ),
            ),
          ),
        )
        .then((_) => TtsReader.stop());
  }

  void _showKanjiDetailDialog(WordItem item, int totalInFilter) {
    final meaningText = item['meaning'] ?? '';
    final exampleText = item['example'] ?? '';
    final hiraganaText = item['hiragana'] ?? '';
    final kanjiText = item['kanji'] ?? '';
    final jaSpeech = _japaneseSpeechFor(item);
    final viSpeech = _vietnameseSpeechFor(item);
    final exampleJa = exampleText.isNotEmpty && _hasJapaneseChars(exampleText)
        ? exampleText
        : null;

    TtsReader.stop();
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) {
        return SingleChildScrollView(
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
                  ValueListenableBuilder<TtsPlaybackState>(
                    valueListenable: TtsReader.state,
                    builder: (context, playback, _) {
                      final key = _itemKey(item, 'dialog_quick_bi');
                      final isActive =
                          playback.isSpeaking && playback.activeKey == key;
                      return IconButton.filledTonal(
                        tooltip: isActive
                            ? 'Dừng đọc'
                            : 'Đọc song ngữ (Nhật + Việt)',
                        icon: Icon(
                          isActive ? Icons.stop : Icons.record_voice_over,
                          color: Colors.redAccent,
                        ),
                        onPressed: () => TtsReader.speakBilingual(
                          japaneseText: jaSpeech,
                          vietnameseText: viSpeech,
                          keyId: key,
                        ),
                      );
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
              const SizedBox(height: 12),
              TtsControlsBar(
                japaneseText: jaSpeech,
                vietnameseText: viSpeech,
                exampleJapanese: exampleJa,
                keyPrefix: _itemKey(item, 'dialog'),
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
    ).whenComplete(TtsReader.stop);
  }

  Widget _buildKanjiGridView() {
    final totalCount = _countByTypeInCurrentLevel('kanji');
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: _foundWords.length,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        crossAxisSpacing: 8,
        mainAxisSpacing: 8,
        childAspectRatio: 0.92,
      ),
      itemBuilder: (context, index) {
        final item = _foundWords[index];
        final jaSpeech = _japaneseSpeechFor(item);
        final viSpeech = _vietnameseSpeechFor(item);
        final jaKey = _itemKey(item, 'grid_ja');
        final biKey = _itemKey(item, 'grid_bi');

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
                  ValueListenableBuilder<TtsPlaybackState>(
                    valueListenable: TtsReader.state,
                    builder: (context, playback, _) {
                      final isJa =
                          playback.isSpeaking && playback.activeKey == jaKey;
                      final isBi =
                          playback.isSpeaking && playback.activeKey == biKey;
                      return Row(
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
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              GestureDetector(
                                onTap: () => TtsReader.speakJapanese(
                                  jaSpeech,
                                  keyId: jaKey,
                                ),
                                child: Icon(
                                  isJa ? Icons.stop : Icons.volume_up,
                                  size: 16,
                                  color: Colors.redAccent,
                                ),
                              ),
                              const SizedBox(width: 6),
                              GestureDetector(
                                onTap: () => TtsReader.speakBilingual(
                                  japaneseText: jaSpeech,
                                  vietnameseText: viSpeech,
                                  keyId: biKey,
                                ),
                                child: Icon(
                                  isBi ? Icons.stop : Icons.record_voice_over,
                                  size: 16,
                                  color: Colors.deepPurple,
                                ),
                              ),
                            ],
                          ),
                        ],
                      );
                    },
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
    final jaSpeech = _japaneseSpeechFor(item);
    final viSpeech = _vietnameseSpeechFor(item);
    final jaKey = _itemKey(item, 'kanji_ja');
    final viKey = _itemKey(item, 'kanji_vi');
    final biKey = _itemKey(item, 'kanji_bi');

    return Card(
      elevation: 1,
      margin: const EdgeInsets.symmetric(vertical: 6),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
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
                  color: const Color(0xFFFFF7F6),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: const Color(0xFFEBD2D1)),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      "#${item['order']}",
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: const Color(0xFF963D43),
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
                            color: const Color(0xFF963D43),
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
                      ],
                    ),
                    if (hiraganaText.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(
                        "Âm đọc: $hiraganaText",
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                          color: const Color(0xFF963D43),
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
                    const SizedBox(height: 8),
                    ValueListenableBuilder<TtsPlaybackState>(
                      valueListenable: TtsReader.state,
                      builder: (context, playback, _) {
                        final isBi =
                            playback.isSpeaking && playback.activeKey == biKey;
                        final isJa =
                            playback.isSpeaking && playback.activeKey == jaKey;
                        final isVi =
                            playback.isSpeaking && playback.activeKey == viKey;
                        return Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(
                                visualDensity: VisualDensity.compact,
                                foregroundColor: const Color(0xFF963D43),
                              ),
                              onPressed: () => TtsReader.speakBilingual(
                                japaneseText: jaSpeech,
                                vietnameseText: viSpeech,
                                keyId: biKey,
                              ),
                              icon: Icon(
                                isBi ? Icons.stop : Icons.record_voice_over,
                                size: 15,
                              ),
                              label: Text(
                                isBi ? 'Dừng' : 'Song ngữ',
                                style: const TextStyle(fontSize: 12),
                              ),
                            ),
                            OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(
                                visualDensity: VisualDensity.compact,
                              ),
                              onPressed: () => TtsReader.speakJapanese(
                                jaSpeech,
                                keyId: jaKey,
                              ),
                              icon: Icon(
                                isJa ? Icons.stop : Icons.volume_up,
                                size: 15,
                              ),
                              label: const Text(
                                'Nhật (JP)',
                                style: TextStyle(fontSize: 12),
                              ),
                            ),
                            OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(
                                visualDensity: VisualDensity.compact,
                              ),
                              onPressed: () => TtsReader.speakVietnamese(
                                viSpeech,
                                keyId: viKey,
                              ),
                              icon: Icon(
                                isVi ? Icons.stop : Icons.subtitles,
                                size: 15,
                              ),
                              label: const Text(
                                'Việt (VI)',
                                style: TextStyle(fontSize: 12),
                              ),
                            ),
                          ],
                        );
                      },
                    ),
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
    final jaSpeech = _japaneseSpeechFor(item);
    final viSpeech = _vietnameseSpeechFor(item);
    final jaKey = _itemKey(item, 'gen_ja');
    final viKey = _itemKey(item, 'gen_vi');
    final biKey = _itemKey(item, 'gen_bi');

    return Card(
      elevation: 1,
      margin: const EdgeInsets.symmetric(vertical: 6),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: Color(0xFFE9E1DE)),
      ),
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
                    color: const Color(0xFF963D43),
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
                            color: Color(0xFF963D43),
                          ),
                        ),
                ),
                ValueListenableBuilder<TtsPlaybackState>(
                  valueListenable: TtsReader.state,
                  builder: (context, playback, _) {
                    final isJa =
                        playback.isSpeaking && playback.activeKey == jaKey;
                    return IconButton(
                      icon: Icon(
                        isJa ? Icons.stop_circle : Icons.volume_up,
                        color: const Color(0xFF963D43),
                        size: 28,
                      ),
                      tooltip: isJa ? 'Dừng đọc' : 'Nghe phát âm tiếng Nhật',
                      onPressed: () => TtsReader.speakJapanese(
                        jaSpeech,
                        keyId: jaKey,
                      ),
                    );
                  },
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
              const SizedBox(height: 8),
              ValueListenableBuilder<TtsPlaybackState>(
                valueListenable: TtsReader.state,
                builder: (context, playback, _) {
                  final isBi =
                      playback.isSpeaking && playback.activeKey == biKey;
                  final isJa =
                      playback.isSpeaking && playback.activeKey == jaKey;
                  final isVi =
                      playback.isSpeaking && playback.activeKey == viKey;
                  return Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                          foregroundColor: const Color(0xFF963D43),
                        ),
                        onPressed: () => TtsReader.speakBilingual(
                          japaneseText: jaSpeech,
                          vietnameseText: viSpeech,
                          keyId: biKey,
                        ),
                        icon: Icon(
                          isBi ? Icons.stop : Icons.record_voice_over,
                          size: 16,
                        ),
                        label: Text(
                          isBi ? 'Dừng song ngữ' : 'Đọc song ngữ (JP + VI)',
                          style: const TextStyle(fontSize: 12),
                        ),
                      ),
                      OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                        ),
                        onPressed: () => TtsReader.speakJapanese(
                          jaSpeech,
                          keyId: jaKey,
                        ),
                        icon: Icon(
                          isJa ? Icons.stop : Icons.volume_up,
                          size: 16,
                        ),
                        label: const Text(
                          'Nhật (JP)',
                          style: TextStyle(fontSize: 12),
                        ),
                      ),
                      OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                        ),
                        onPressed: () => TtsReader.speakVietnamese(
                          viSpeech,
                          keyId: viKey,
                        ),
                        icon: Icon(
                          isVi ? Icons.stop : Icons.subtitles,
                          size: 16,
                        ),
                        label: const Text(
                          'Việt (VI)',
                          style: TextStyle(fontSize: 12),
                        ),
                      ),
                    ],
                  );
                },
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
        backgroundColor: const Color(0xFF963D43),
        foregroundColor: Colors.white,
        actions: [
          if (_currentUser == null)
            TextButton.icon(
              onPressed: _googleLoginLoading ? null : _continueWithGoogle,
              style: TextButton.styleFrom(
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(horizontal: 8),
              ),
              icon: const Icon(Icons.g_mobiledata, size: 27),
              label: Text(
                _googleLoginLoading ? 'Đang vào...' : 'Google',
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
          PopupMenuButton<String>(
            tooltip: 'Tùy chọn MINAMI',
            icon: Icon(_currentUser == null ? Icons.account_circle_outlined : Icons.account_circle),
            onSelected: (value) async {
              final messenger = ScaffoldMessenger.of(context);
              if (value == 'chinese-lessons') {
                TtsReader.stop();
                await Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => const MinamiChineseLessonsScreen(),
                  ),
                );
              } else if (value == 'profile') {
                await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const MinamiProfilePage()));
                if (mounted) _syncAuthenticatedProfile();
              } else if (value == 'auth') {
                await _openMainAccount();
              } else if (value == 'logout') {
                try {
                  await SupabaseSocialService.instance.signOut();
                } catch (e) {
                  if (mounted) {
                    messenger.showSnackBar(
                      SnackBar(content: Text('Đăng xuất chưa thành công: $e')),
                    );
                  }
                }
                if (mounted) _syncAuthenticatedProfile();
              }
            },
            itemBuilder: (context) => [
              const PopupMenuItem<String>(
                value: 'chinese-lessons',
                child: Text('Bài học tiếng Trung'),
              ),
              PopupMenuItem<String>(
                value: _currentUser == null ? 'auth' : 'profile',
                child: Text(_currentUser == null ? 'Đăng nhập / Tạo tài khoản' : 'Trang cá nhân: ${_currentUser!.name}'),
              ),
              if (_currentUser != null)
                const PopupMenuItem<String>(value: 'logout', child: Text('Đăng xuất')),
            ],
          ),
          IconButton(
            icon: const Icon(Icons.view_in_ar_rounded),
            tooltip: 'MINAMI 3D STUDIO – Sắp ra mắt',
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => const Minami3DStudioScreen(),
                ),
              );
            },
          ),
          IconButton(
            icon: const Icon(Icons.forum),
            tooltip: 'Mạng xã hội học tiếng Nhật',
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const JapaneseSocialHub()),
              );
            },
          ),
          IconButton(
            icon: const Icon(Icons.menu_book_rounded),
            tooltip: 'Từ điển MINAMI tổng hợp',
            onPressed: () {
              TtsReader.stop();
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => MinamiDictionaryScreen(entries: _allWords),
                ),
              );
            },
          ),
          IconButton(
            icon: const Icon(Icons.language_rounded),
            tooltip: 'Từ điển tiếng Trung – Việt',
            onPressed: () {
              TtsReader.stop();
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => const MinamiChineseDictionaryScreen(),
                ),
              );
            },
          ),
          IconButton(
            icon: const Icon(Icons.interpreter_mode_rounded),
            tooltip: 'Máy phiên dịch 2 chiều (Việt ⇄ Nhật / Trung)',
            onPressed: () {
              TtsReader.stop();
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => const MinamiVoiceTranslateScreen(),
                ),
              );
            },
          ),
          IconButton(
            icon: const Icon(Icons.translate),
            tooltip: 'Đọc song ngữ Kanji & Từ vựng (N5 - N1)',
            onPressed: _openBilingualDictionaryScreen,
          ),
          if (_selectedType == 'kanji')
            IconButton(
              icon: Icon(_isKanjiGridMode ? Icons.view_list : Icons.grid_view),
              tooltip: _isKanjiGridMode
                  ? 'Chuyển sang dạng Danh sách'
                  : 'Chuyển sang dạng Lưới 400 chữ',
              onPressed: () {
                TtsReader.stop();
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
              : Container(
                  color: const Color(0xFFFAF8F6),
                  child: CustomScrollView(
                    slivers: [
                      SliverPadding(
                        padding: const EdgeInsets.all(12.0),
                        sliver: SliverToBoxAdapter(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                      Card(
                        elevation: 0,
                        color: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                          side: const BorderSide(color: Color(0xFFECE4E1)),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Tra từ điển MINAMI',
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                  color: Color(0xFF963D43),
                                ),
                              ),
                              const SizedBox(height: 8),
                              TextField(
                                controller: _quickDictionaryController,
                                textInputAction: TextInputAction.search,
                                onSubmitted: (value) {
                                  TtsReader.stop();
                                  final query = value.trim();
                                  Navigator.of(context).push(
                                    MaterialPageRoute(
                                      builder: (_) => MinamiDictionaryScreen(
                                        entries: _allWords,
                                        initialQuery: query,
                                      ),
                                    ),
                                  );
                                },
                                decoration: InputDecoration(
                                  hintText:
                                      'Nhập từ tiếng Nhật, Hán tự, Pinyin hoặc nghĩa tiếng Việt…',
                                  prefixIcon: const Icon(
                                    Icons.search,
                                    color: Color(0xFF963D43),
                                  ),
                                  suffixIcon: IconButton(
                                    tooltip: 'Xóa',
                                    icon: const Icon(Icons.close),
                                    onPressed: _quickDictionaryController.clear,
                                  ),
                                  filled: true,
                                  fillColor: const Color(0xFFFAF8F6),
                                  contentPadding: const EdgeInsets.symmetric(
                                    vertical: 12,
                                    horizontal: 12,
                                  ),
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(12),
                                    borderSide: BorderSide.none,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 10),
                              Wrap(spacing: 8, runSpacing: 8, children: [
                                FilledButton.icon(
                                  style: FilledButton.styleFrom(
                                    backgroundColor: const Color(0xFF963D43),
                                    foregroundColor: Colors.white,
                                  ),
                                  icon: const Icon(Icons.menu_book_rounded),
                                  label: const Text('Nhật – Việt'),
                                  onPressed: () {
                                    TtsReader.stop();
                                    final query =
                                        _quickDictionaryController.text.trim();
                                    Navigator.of(context).push(
                                      MaterialPageRoute(
                                        builder: (_) => MinamiDictionaryScreen(
                                          entries: _allWords,
                                          initialQuery: query,
                                        ),
                                      ),
                                    );
                                  },
                                ),
                                FilledButton.icon(
                                  style: FilledButton.styleFrom(
                                    backgroundColor: const Color(0xFF1E5A78),
                                    foregroundColor: Colors.white,
                                  ),
                                  icon: const Icon(Icons.language_rounded),
                                  label: const Text('Trung – Việt'),
                                  onPressed: () {
                                    TtsReader.stop();
                                    final query =
                                        _quickDictionaryController.text.trim();
                                    Navigator.of(context).push(
                                      MaterialPageRoute(
                                        builder: (_) =>
                                            MinamiChineseDictionaryScreen(
                                          initialQuery: query,
                                        ),
                                      ),
                                    );
                                  },
                                ),
                                FilledButton.icon(
                                  style: FilledButton.styleFrom(
                                    backgroundColor: const Color(0xFF592D35),
                                    foregroundColor: Colors.white,
                                  ),
                                  icon: const Icon(Icons.mic_rounded),
                                  label: const Text('Phiên dịch 2 chiều'),
                                  onPressed: () {
                                    TtsReader.stop();
                                    Navigator.of(context).push(
                                      MaterialPageRoute(
                                        builder: (_) =>
                                            const MinamiVoiceTranslateScreen(),
                                      ),
                                    );
                                  },
                                ),
                              ]),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      if (_currentUser == null) ...[
                        Card(
                          elevation: 0,
                          color: const Color(0xFFFFF0EE),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                            side: const BorderSide(color: Color(0xFFF0D2CE)),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(14),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Icon(
                                      Icons.waving_hand_rounded,
                                      color: Color(0xFF963D43),
                                      size: 28,
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: const [
                                          Text(
                                            'Chào mừng bạn đến MINAMI!',
                                            style: TextStyle(
                                              fontSize: 16,
                                              fontWeight: FontWeight.bold,
                                              color: Color(0xFF713238),
                                            ),
                                          ),
                                          SizedBox(height: 4),
                                          Text(
                                            'Đăng nhập hoặc tạo tài khoản miễn phí bằng Google để lưu tiến độ, kết nối bạn học và tìm người học tiếng Nhật quanh bạn.',
                                            style: TextStyle(
                                              fontSize: 13,
                                              height: 1.4,
                                              color: Color(0xFF68494B),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 12),
                                SizedBox(
                                  width: double.infinity,
                                  child: FilledButton.icon(
                                    style: FilledButton.styleFrom(
                                      backgroundColor: const Color(0xFF963D43),
                                      foregroundColor: Colors.white,
                                      padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 18),
                                      textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(14),
                                      ),
                                    ),
                                    onPressed: _googleLoginLoading ? null : _continueWithGoogle,
                                    icon: const Icon(Icons.g_mobiledata, size: 30),
                                    label: Text(_googleLoginLoading ? 'Đang kết nối Google...' : 'Đăng nhập / đăng ký bằng Google'),
                                  ),
                                ),
                                const SizedBox(height: 6),
                                const Text(
                                  'Chỉ một lần nhấn với tài khoản Google. Từ điển vẫn sử dụng miễn phí kể cả khi chưa đăng nhập.',
                                  style: TextStyle(fontSize: 12, color: Color(0xFF80696A)),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 10),
                      ],
                      LayoutBuilder(
                        builder: (context, constraints) {
                          final cardWidth = constraints.maxWidth > 720
                              ? (constraints.maxWidth - 12) / 2
                              : constraints.maxWidth;
                          return Wrap(
                            spacing: 12,
                            runSpacing: 10,
                            children: [
                              SizedBox(
                                width: cardWidth,
                                child: Card(
                                  margin: EdgeInsets.zero,
                                  clipBehavior: Clip.antiAlias,
                                  child: InkWell(
                                    onTap: () => Navigator.of(context).push(
                                      MaterialPageRoute(
                                        builder: (_) => const Minami3DStudioScreen(),
                                      ),
                                    ),
                                    child: Ink(
                                      decoration: const BoxDecoration(
                                        gradient: LinearGradient(
                                          colors: [Color(0xFF963D43), Color(0xFF592D35)],
                                          begin: Alignment.topLeft,
                                          end: Alignment.bottomRight,
                                        ),
                                      ),
                                      child: Padding(
                                        padding: const EdgeInsets.all(16),
                                        child: Row(
                                          children: [
                                            const Icon(Icons.view_in_ar_rounded, color: Colors.white, size: 38),
                                            const SizedBox(width: 12),
                                            const Expanded(
                                              child: Column(
                                                crossAxisAlignment: CrossAxisAlignment.start,
                                                children: [
                                                  Text('MINAMI 3D STUDIO', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16)),
                                                  SizedBox(height: 4),
                                                  Text('Biến ảnh kỷ niệm thành mô hình 3D • Sắp ra mắt', style: TextStyle(color: Colors.white, fontSize: 12.5, height: 1.35)),
                                                ],
                                              ),
                                            ),
                                            const Icon(Icons.arrow_forward_ios, color: Colors.white, size: 16),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              SizedBox(
                                width: cardWidth,
                                child: Card(
                                  margin: EdgeInsets.zero,
                                  clipBehavior: Clip.antiAlias,
                                  child: InkWell(
                                    onTap: () {
                                      TtsReader.stop();
                                      setState(() {
                                        _selectedLevel = 'Cuộc sống Nhật Bản';
                                        _selectedType = 'life';
                                      });
                                      _applyFilters();
                                    },
                                    child: Container(
                                      padding: const EdgeInsets.all(16),
                                      decoration: const BoxDecoration(
                                        gradient: LinearGradient(
                                          colors: [Color(0xFFFFF1E8), Color(0xFFFFE4D6)],
                                          begin: Alignment.topLeft,
                                          end: Alignment.bottomRight,
                                        ),
                                      ),
                                      child: Row(
                                        children: [
                                          const Icon(Icons.travel_explore_rounded, color: Color(0xFF9A3412), size: 38),
                                          const SizedBox(width: 12),
                                          const Expanded(
                                            child: Column(
                                              crossAxisAlignment: CrossAxisAlignment.start,
                                              children: [
                                                Text('CUỘC SỐNG NHẬT BẢN', style: TextStyle(color: Color(0xFF7C2D12), fontWeight: FontWeight.bold, fontSize: 16)),
                                                SizedBox(height: 4),
                                                Text('SIM, nhà ở, giao thông, bằng lái và kinh nghiệm thực tế', style: TextStyle(color: Color(0xFF7C2D12), fontSize: 12.5, height: 1.35)),
                                              ],
                                            ),
                                          ),
                                          const Icon(Icons.arrow_forward_ios, color: Color(0xFF9A3412), size: 16),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              SizedBox(
                                width: cardWidth,
                                child: Card(
                                  margin: EdgeInsets.zero,
                                  clipBehavior: Clip.antiAlias,
                                  child: InkWell(
                                    onTap: () {
                                      TtsReader.stop();
                                      Navigator.of(context).push(
                                        MaterialPageRoute(
                                          builder: (_) => const MinamiChineseLessonsScreen(),
                                        ),
                                      );
                                    },
                                    child: Ink(
                                      decoration: const BoxDecoration(
                                        gradient: LinearGradient(
                                          colors: [Color(0xFF1E5A78), Color(0xFF173B59)],
                                          begin: Alignment.topLeft,
                                          end: Alignment.bottomRight,
                                        ),
                                      ),
                                      child: Padding(
                                        padding: const EdgeInsets.all(16),
                                        child: Row(
                                          children: [
                                            const Icon(Icons.menu_book_rounded, color: Colors.white, size: 38),
                                            const SizedBox(width: 12),
                                            const Expanded(
                                              child: Column(
                                                crossAxisAlignment: CrossAxisAlignment.start,
                                                children: [
                                                  Text('HỌC TIẾNG TRUNG · HSK 1–6', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16)),
                                                  SizedBox(height: 4),
                                                  Text('Lộ trình theo cấp độ, từ vựng, Pinyin, ngữ pháp, hội thoại và luyện tập', style: TextStyle(color: Colors.white, fontSize: 12.5, height: 1.35)),
                                                ],
                                              ),
                                            ),
                                            const Icon(Icons.arrow_forward_ios, color: Colors.white, size: 16),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              SizedBox(
                                width: cardWidth,
                                child: Card(
                                  margin: EdgeInsets.zero,
                                  clipBehavior: Clip.antiAlias,
                                  child: InkWell(
                                    onTap: () {
                                      TtsReader.stop();
                                      Navigator.of(context).push(
                                        MaterialPageRoute(
                                          builder: (_) =>
                                              const MinamiVoiceTranslateScreen(),
                                        ),
                                      );
                                    },
                                    child: Ink(
                                      decoration: const BoxDecoration(
                                        gradient: LinearGradient(
                                          colors: [
                                            Color(0xFF7B2D3E),
                                            Color(0xFF1E5A78),
                                          ],
                                          begin: Alignment.topLeft,
                                          end: Alignment.bottomRight,
                                        ),
                                      ),
                                      child: const Padding(
                                        padding: EdgeInsets.all(16),
                                        child: Row(
                                          children: [
                                            Icon(
                                              Icons.interpreter_mode_rounded,
                                              color: Colors.white,
                                              size: 38,
                                            ),
                                            SizedBox(width: 12),
                                            Expanded(
                                              child: Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                                  Text(
                                                    'MÁY PHIÊN DỊCH 2 CHIỀU',
                                                    style: TextStyle(
                                                      color: Colors.white,
                                                      fontWeight:
                                                          FontWeight.bold,
                                                      fontSize: 16,
                                                    ),
                                                  ),
                                                  SizedBox(height: 4),
                                                  Text(
                                                    'Hội thoại Việt ⇄ Nhật & Việt ⇄ Trung bằng giọng nói hoặc văn bản',
                                                    style: TextStyle(
                                                      color: Colors.white,
                                                      fontSize: 12.5,
                                                      height: 1.35,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                            Icon(
                                              Icons.arrow_forward_ios,
                                              color: Colors.white,
                                              size: 16,
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          );
                        },
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: _searchController,
                        onChanged: (_) {
                          TtsReader.stop();
                          _applyFilters();
                        },
                        decoration: InputDecoration(
                          hintText:
                              'Tìm Kanji, âm Hán Việt, số thứ tự (1-400)...',
                          filled: true,
                          fillColor: Colors.white,
                          prefixIcon: const Icon(
                            Icons.search,
                            color: Color(0xFF963D43),
                          ),
                          suffixIcon: IconButton(
                            icon: const Icon(Icons.clear),
                            onPressed: () {
                              TtsReader.stop();
                              _searchController.clear();
                              _applyFilters();
                            },
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(16),
                            borderSide: BorderSide.none,
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(16),
                            borderSide: const BorderSide(
                              color: Color(0xFFE9E1DE),
                            ),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(16),
                            borderSide: const BorderSide(
                              color: Color(0xFF963D43),
                              width: 1.5,
                            ),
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
                              selectedColor: const Color(0xFF963D43),
                              labelStyle: TextStyle(
                                color:
                                    isSelected ? Colors.white : Colors.black87,
                                fontWeight: FontWeight.bold,
                              ),
                              onSelected: (selected) {
                                if (selected) {
                                  TtsReader.stop();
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
                                  const Color(0xFF963D43).withValues(alpha: 0.12),
                              checkmarkColor: const Color(0xFF963D43),
                              labelStyle: TextStyle(
                                color: isSelected
                                    ? const Color(0xFF963D43)
                                    : Colors.black87,
                                fontWeight: isSelected
                                    ? FontWeight.bold
                                    : FontWeight.normal,
                              ),
                              onSelected: (_) {
                                TtsReader.stop();
                                if (value == 'reading') {
                                  if (['N1', 'N2', 'N3'].contains(_selectedLevel)) {
                                    Navigator.of(context).push(
                                      MaterialPageRoute(
                                        builder: (_) => DokkaiScreen(level: _selectedLevel),
                                      ),
                                    );
                                  } else {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(content: Text('Bài luyện đọc hiểu hiện có cho N1, N2 và N3.')),
                                    );
                                  }
                                  return;
                                }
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

                            ],
                          ),
                        ),
                      ),
                      if (_foundWords.isNotEmpty)
                        if (_selectedType == 'kanji' && _isKanjiGridMode)
                          SliverToBoxAdapter(
                            child: Padding(
                              padding: const EdgeInsets.fromLTRB(12, 0, 12, 16),
                              child: _buildKanjiGridView(),
                            ),
                          )
                        else
                          SliverPadding(
                            padding: const EdgeInsets.fromLTRB(12, 0, 12, 16),
                            sliver: SliverList(
                              delegate: SliverChildBuilderDelegate(
                                (context, index) {
                                  final item = _foundWords[index];
                                  if (item['type'] == 'kanji') {
                                    return _buildKanjiCard(item, totalKanjiInLevel);
                                  }
                                  return _buildGeneralCard(item);
                                },
                                childCount: _foundWords.length,
                              ),
                            ),
                          )
                      else if (_selectedType == 'life')
                        SliverToBoxAdapter(
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(12, 0, 12, 16),
                            child: CuocSongNhatBanSection(
                              initiallyExpanded: true,
                              currentUser: _currentUser,
                              onUserChanged: (user) {
                                if (mounted) {
                                  setState(() => _currentUser = user);
                                }
                              },
                            ),
                          ),
                        )
                      else
                        SliverFillRemaining(
                          hasScrollBody: false,
                          child: Center(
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
), '');
        final query = uri?.queryParameters ?? const <String, String>{};
        final q = (query['q'] ?? '').trim();

        switch (path) {
          case '/dictionary-ja':
            return MaterialPageRoute(
              settings: settings,
              builder: (_) => MinamiDictionaryScreen(
                entries: const [],
                initialQuery: q,
              ),
            );
          case '/dictionary-zh':
            return MaterialPageRoute(
              settings: settings,
              builder: (_) => MinamiChineseDictionaryScreen(
                initialQuery: q,
              ),
            );
          case '/interpreter':
          case '/voice-translate':
            final pair = query['pair'] == 'zh'
                ? VoiceInterpreterPair.viZh
                : VoiceInterpreterPair.viJa;
            return MaterialPageRoute(
              settings: settings,
              builder: (_) => MinamiVoiceTranslateScreen(initialPair: pair),
            );
          case '/chinese-lessons':
            return MaterialPageRoute(
              settings: settings,
              builder: (_) => const MinamiChineseLessonsScreen(),
            );
          case '/chinese-reader':
            return MaterialPageRoute(
              settings: settings,
              builder: (_) => const ChineseVietnameseReaderScreen(),
            );
          case '/bjt':
          case '/bjt-lessons':
            return MaterialPageRoute(
              settings: settings,
              builder: (_) => const MinamiBjtLessonsScreen(),
            );
          case '/driving-license':
            return MaterialPageRoute(
              settings: settings,
              builder: (_) => const DrivingLicenseHomeScreen(),
            );
          case '/japan-life':
            return MaterialPageRoute(
              settings: settings,
              builder: (_) => const MinamiHomeShell(initialIndex: 3),
            );
          case '/social':
            return MaterialPageRoute(
              settings: settings,
              builder: (_) => const JapaneseSocialHub(),
            );
          case '/studio-3d':
            return MaterialPageRoute(
              settings: settings,
              builder: (_) => const Minami3DStudioScreen(),
            );
          case '/register':
            return MaterialPageRoute(
              settings: settings,
              builder: (_) => DictionaryHomeScreen(
                enableSocialAutoInit: enableSocialAutoInit,
                openAuthOnStart: true,
              ),
            );
          case '/dictionary':
            return MaterialPageRoute(
              settings: settings,
              builder: (_) => DictionaryHomeScreen(
                enableSocialAutoInit: enableSocialAutoInit,
              ),
            );
          case '/':
          default:
            final requestedTab = int.tryParse(query['tab'] ?? '') ?? 0;
            final initialTab = requestedTab.clamp(0, 4);
            return MaterialPageRoute(
              settings: settings,
              builder: (_) => MinamiHomeShell(initialIndex: initialTab),
            );
        }
      },
      onUnknownRoute: (settings) => MaterialPageRoute(
        settings: settings,
        builder: (_) => const MinamiHomeShell(),
      ),
    );
  }
}

class DictionaryHomeScreen extends StatefulWidget {
  final bool enableSocialAutoInit;
  final bool openAuthOnStart;

  const DictionaryHomeScreen({
    super.key,
    this.enableSocialAutoInit = true,
    this.openAuthOnStart = false,
  });

  @override
  State<DictionaryHomeScreen> createState() => _DictionaryHomeScreenState();
}

class _DictionaryHomeScreenState extends State<DictionaryHomeScreen> {
  final TextEditingController _searchController = TextEditingController();
  final TextEditingController _quickDictionaryController =
      TextEditingController();

  List<WordItem> _allWords = [];
  List<WordItem> _foundWords = [];
  bool _isLoading = true;
  String? _errorMessage;

  String _selectedLevel = 'N1';
  String _selectedType = 'kanji';
  bool _isKanjiGridMode = false;
  UserAccountProfile? _currentUser;
  bool _googleLoginLoading = false;
  bool _handledSocialQuery = false;

  final List<String> _levels = [
    'Tất cả',
    'N5',
    'N4',
    'N3',
    'N2',
    'N1',
    'Cuộc sống Nhật Bản'
  ];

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

    _loadDictionaryData();

    if (widget.enableSocialAutoInit) {
      // Initialize account services after the UI is already visible.
      // Keep the dictionary usable even if the network service is slow.
      SupabaseSocialService.initialize().then((_) {
        if (!mounted) return;
        _syncAuthenticatedProfile();
        _maybeOpenSocialFromQuery();
        if (widget.openAuthOnStart && mounted) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) _openMainAccount(startWithSignUp: true);
          });
        }
      }).catchError((Object e) {
        debugPrint('MINAMI Supabase init warning: $e');
      });
    } else {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _maybeOpenSocialFromQuery();
      });
    }
  }

  void _maybeOpenSocialFromQuery() {
    if (_handledSocialQuery || !mounted) return;
    _handledSocialQuery = true;
    try {
      final uri = Uri.base;
      if (uri.queryParameters['minami_social'] != '1') return;

      if (!SupabaseSocialService.instance.isLoggedIn) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Bạn có thể đăng nhập để truy cập đầy đủ cộng đồng MINAMI.',
            ),
          ),
        );
        return;
      }

      // OAuth return should restore the MINAMI learning home. Opening the
      // community automatically creates an extra history entry; Back can
      // then send learners out of the app or into a stale SNS URL.
      Navigator.of(context).pushNamedAndRemoveUntil('/', (route) => false);
    } catch (e) {
      debugPrint('MINAMI social query redirect skipped: $e');
    }
  }

  void _syncAuthenticatedProfile() {
    final user = SupabaseSocialService.instance.currentUser;
    if (user == null) {
      if (mounted) setState(() => _currentUser = null);
      return;
    }
    final metadata = user.userMetadata ?? <String, dynamic>{};
    final name = (metadata['full_name'] ?? metadata['name'] ?? user.email ?? 'Học viên MINAMI').toString();
    if (mounted) {
      setState(() => _currentUser = UserAccountProfile(
        name: name,
        emailOrHandle: user.email ?? user.id,
        provider: 'Supabase',
      ));
    }
  }

  Future<void> _openMainAccount({bool startWithSignUp = false}) async {
    await showDialog<bool>(
      context: context,
      builder: (_) => SocialAuthDialog(startWithSignUp: startWithSignUp),
    );
    if (mounted) _syncAuthenticatedProfile();
  }


  Future<void> _continueWithGoogle() async {
    if (_googleLoginLoading) return;
    setState(() => _googleLoginLoading = true);
    try {
      await SupabaseSocialService.instance.signInWithGoogle();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Không thể kết nối Google: $e')),
      );
    } finally {
      if (mounted) setState(() => _googleLoginLoading = false);
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    _quickDictionaryController.dispose();
    TtsReader.stop();
    super.dispose();
  }

  String _itemKey(WordItem item, String suffix) =>
      '${item['level']}_${item['type']}_${item['order']}_${item['kanji']}_$suffix';

  String _japaneseSpeechFor(WordItem item) {
    final hiragana = (item['hiragana'] ?? '').trim();
    final kanji = (item['kanji'] ?? '').trim();
    return hiragana.isNotEmpty ? hiragana : kanji;
  }

  String _vietnameseSpeechFor(WordItem item) {
    return (item['meaning'] ?? '').trim();
  }

  bool _hasJapaneseChars(String text) =>
      RegExp(r'[\u3040-\u30FF\u4E00-\u9FAF]').hasMatch(text);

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

  void _openBilingualDictionaryScreen() {
    TtsReader.stop();
    final entries = _allWords
        .where((w) => w['type'] == 'kanji' || w['type'] == 'vocab')
        .map((w) {
      final ex = (w['example'] ?? '').trim();
      return BilingualEntry(
        level: w['level'] ?? 'N1',
        category: w['type'] ?? 'vocab',
        japanese: w['kanji'] ?? '',
        reading: w['hiragana'] ?? '',
        romaji: w['romaji'] ?? '',
        vietnamese: w['meaning'] ?? '',
        exampleJa: ex.isNotEmpty && _hasJapaneseChars(ex) ? ex : null,
      );
    }).toList();

    final initLevel = ['N5', 'N4', 'N3', 'N2', 'N1'].contains(_selectedLevel)
        ? _selectedLevel
        : 'ALL';
    final initCategory = (_selectedType == 'kanji' || _selectedType == 'vocab')
        ? _selectedType
        : 'all';

    Navigator.of(context)
        .push(
          MaterialPageRoute(
            builder: (_) => Scaffold(
              appBar: AppBar(
                title: const Text('Đọc Song Ngữ Kanji & Từ vựng'),
                backgroundColor: Colors.redAccent,
                foregroundColor: Colors.white,
              ),
              body: Container(
                color: const Color(0xFFF7F7F5),
                padding: const EdgeInsets.all(12),
                child: BilingualDictionaryWidget(
                  entries: entries,
                  initialLevel: initLevel,
                  initialCategory: initCategory,
                  shrinkWrap: false,
                ),
              ),
            ),
          ),
        )
        .then((_) => TtsReader.stop());
  }

  void _showKanjiDetailDialog(WordItem item, int totalInFilter) {
    final meaningText = item['meaning'] ?? '';
    final exampleText = item['example'] ?? '';
    final hiraganaText = item['hiragana'] ?? '';
    final kanjiText = item['kanji'] ?? '';
    final jaSpeech = _japaneseSpeechFor(item);
    final viSpeech = _vietnameseSpeechFor(item);
    final exampleJa = exampleText.isNotEmpty && _hasJapaneseChars(exampleText)
        ? exampleText
        : null;

    TtsReader.stop();
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) {
        return SingleChildScrollView(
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
                  ValueListenableBuilder<TtsPlaybackState>(
                    valueListenable: TtsReader.state,
                    builder: (context, playback, _) {
                      final key = _itemKey(item, 'dialog_quick_bi');
                      final isActive =
                          playback.isSpeaking && playback.activeKey == key;
                      return IconButton.filledTonal(
                        tooltip: isActive
                            ? 'Dừng đọc'
                            : 'Đọc song ngữ (Nhật + Việt)',
                        icon: Icon(
                          isActive ? Icons.stop : Icons.record_voice_over,
                          color: Colors.redAccent,
                        ),
                        onPressed: () => TtsReader.speakBilingual(
                          japaneseText: jaSpeech,
                          vietnameseText: viSpeech,
                          keyId: key,
                        ),
                      );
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
              const SizedBox(height: 12),
              TtsControlsBar(
                japaneseText: jaSpeech,
                vietnameseText: viSpeech,
                exampleJapanese: exampleJa,
                keyPrefix: _itemKey(item, 'dialog'),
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
    ).whenComplete(TtsReader.stop);
  }

  Widget _buildKanjiGridView() {
    final totalCount = _countByTypeInCurrentLevel('kanji');
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: _foundWords.length,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        crossAxisSpacing: 8,
        mainAxisSpacing: 8,
        childAspectRatio: 0.92,
      ),
      itemBuilder: (context, index) {
        final item = _foundWords[index];
        final jaSpeech = _japaneseSpeechFor(item);
        final viSpeech = _vietnameseSpeechFor(item);
        final jaKey = _itemKey(item, 'grid_ja');
        final biKey = _itemKey(item, 'grid_bi');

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
                  ValueListenableBuilder<TtsPlaybackState>(
                    valueListenable: TtsReader.state,
                    builder: (context, playback, _) {
                      final isJa =
                          playback.isSpeaking && playback.activeKey == jaKey;
                      final isBi =
                          playback.isSpeaking && playback.activeKey == biKey;
                      return Row(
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
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              GestureDetector(
                                onTap: () => TtsReader.speakJapanese(
                                  jaSpeech,
                                  keyId: jaKey,
                                ),
                                child: Icon(
                                  isJa ? Icons.stop : Icons.volume_up,
                                  size: 16,
                                  color: Colors.redAccent,
                                ),
                              ),
                              const SizedBox(width: 6),
                              GestureDetector(
                                onTap: () => TtsReader.speakBilingual(
                                  japaneseText: jaSpeech,
                                  vietnameseText: viSpeech,
                                  keyId: biKey,
                                ),
                                child: Icon(
                                  isBi ? Icons.stop : Icons.record_voice_over,
                                  size: 16,
                                  color: Colors.deepPurple,
                                ),
                              ),
                            ],
                          ),
                        ],
                      );
                    },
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
    final jaSpeech = _japaneseSpeechFor(item);
    final viSpeech = _vietnameseSpeechFor(item);
    final jaKey = _itemKey(item, 'kanji_ja');
    final viKey = _itemKey(item, 'kanji_vi');
    final biKey = _itemKey(item, 'kanji_bi');

    return Card(
      elevation: 1,
      margin: const EdgeInsets.symmetric(vertical: 6),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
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
                  color: const Color(0xFFFFF7F6),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: const Color(0xFFEBD2D1)),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      "#${item['order']}",
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: const Color(0xFF963D43),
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
                            color: const Color(0xFF963D43),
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
                      ],
                    ),
                    if (hiraganaText.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(
                        "Âm đọc: $hiraganaText",
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                          color: const Color(0xFF963D43),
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
                    const SizedBox(height: 8),
                    ValueListenableBuilder<TtsPlaybackState>(
                      valueListenable: TtsReader.state,
                      builder: (context, playback, _) {
                        final isBi =
                            playback.isSpeaking && playback.activeKey == biKey;
                        final isJa =
                            playback.isSpeaking && playback.activeKey == jaKey;
                        final isVi =
                            playback.isSpeaking && playback.activeKey == viKey;
                        return Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(
                                visualDensity: VisualDensity.compact,
                                foregroundColor: const Color(0xFF963D43),
                              ),
                              onPressed: () => TtsReader.speakBilingual(
                                japaneseText: jaSpeech,
                                vietnameseText: viSpeech,
                                keyId: biKey,
                              ),
                              icon: Icon(
                                isBi ? Icons.stop : Icons.record_voice_over,
                                size: 15,
                              ),
                              label: Text(
                                isBi ? 'Dừng' : 'Song ngữ',
                                style: const TextStyle(fontSize: 12),
                              ),
                            ),
                            OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(
                                visualDensity: VisualDensity.compact,
                              ),
                              onPressed: () => TtsReader.speakJapanese(
                                jaSpeech,
                                keyId: jaKey,
                              ),
                              icon: Icon(
                                isJa ? Icons.stop : Icons.volume_up,
                                size: 15,
                              ),
                              label: const Text(
                                'Nhật (JP)',
                                style: TextStyle(fontSize: 12),
                              ),
                            ),
                            OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(
                                visualDensity: VisualDensity.compact,
                              ),
                              onPressed: () => TtsReader.speakVietnamese(
                                viSpeech,
                                keyId: viKey,
                              ),
                              icon: Icon(
                                isVi ? Icons.stop : Icons.subtitles,
                                size: 15,
                              ),
                              label: const Text(
                                'Việt (VI)',
                                style: TextStyle(fontSize: 12),
                              ),
                            ),
                          ],
                        );
                      },
                    ),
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
    final jaSpeech = _japaneseSpeechFor(item);
    final viSpeech = _vietnameseSpeechFor(item);
    final jaKey = _itemKey(item, 'gen_ja');
    final viKey = _itemKey(item, 'gen_vi');
    final biKey = _itemKey(item, 'gen_bi');

    return Card(
      elevation: 1,
      margin: const EdgeInsets.symmetric(vertical: 6),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: Color(0xFFE9E1DE)),
      ),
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
                    color: const Color(0xFF963D43),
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
                            color: Color(0xFF963D43),
                          ),
                        ),
                ),
                ValueListenableBuilder<TtsPlaybackState>(
                  valueListenable: TtsReader.state,
                  builder: (context, playback, _) {
                    final isJa =
                        playback.isSpeaking && playback.activeKey == jaKey;
                    return IconButton(
                      icon: Icon(
                        isJa ? Icons.stop_circle : Icons.volume_up,
                        color: const Color(0xFF963D43),
                        size: 28,
                      ),
                      tooltip: isJa ? 'Dừng đọc' : 'Nghe phát âm tiếng Nhật',
                      onPressed: () => TtsReader.speakJapanese(
                        jaSpeech,
                        keyId: jaKey,
                      ),
                    );
                  },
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
              const SizedBox(height: 8),
              ValueListenableBuilder<TtsPlaybackState>(
                valueListenable: TtsReader.state,
                builder: (context, playback, _) {
                  final isBi =
                      playback.isSpeaking && playback.activeKey == biKey;
                  final isJa =
                      playback.isSpeaking && playback.activeKey == jaKey;
                  final isVi =
                      playback.isSpeaking && playback.activeKey == viKey;
                  return Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                          foregroundColor: const Color(0xFF963D43),
                        ),
                        onPressed: () => TtsReader.speakBilingual(
                          japaneseText: jaSpeech,
                          vietnameseText: viSpeech,
                          keyId: biKey,
                        ),
                        icon: Icon(
                          isBi ? Icons.stop : Icons.record_voice_over,
                          size: 16,
                        ),
                        label: Text(
                          isBi ? 'Dừng song ngữ' : 'Đọc song ngữ (JP + VI)',
                          style: const TextStyle(fontSize: 12),
                        ),
                      ),
                      OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                        ),
                        onPressed: () => TtsReader.speakJapanese(
                          jaSpeech,
                          keyId: jaKey,
                        ),
                        icon: Icon(
                          isJa ? Icons.stop : Icons.volume_up,
                          size: 16,
                        ),
                        label: const Text(
                          'Nhật (JP)',
                          style: TextStyle(fontSize: 12),
                        ),
                      ),
                      OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                        ),
                        onPressed: () => TtsReader.speakVietnamese(
                          viSpeech,
                          keyId: viKey,
                        ),
                        icon: Icon(
                          isVi ? Icons.stop : Icons.subtitles,
                          size: 16,
                        ),
                        label: const Text(
                          'Việt (VI)',
                          style: TextStyle(fontSize: 12),
                        ),
                      ),
                    ],
                  );
                },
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
        backgroundColor: const Color(0xFF963D43),
        foregroundColor: Colors.white,
        actions: [
          if (_currentUser == null)
            TextButton.icon(
              onPressed: _googleLoginLoading ? null : _continueWithGoogle,
              style: TextButton.styleFrom(
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(horizontal: 8),
              ),
              icon: const Icon(Icons.g_mobiledata, size: 27),
              label: Text(
                _googleLoginLoading ? 'Đang vào...' : 'Google',
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
          PopupMenuButton<String>(
            tooltip: 'Tùy chọn MINAMI',
            icon: Icon(_currentUser == null ? Icons.account_circle_outlined : Icons.account_circle),
            onSelected: (value) async {
              final messenger = ScaffoldMessenger.of(context);
              if (value == 'chinese-lessons') {
                TtsReader.stop();
                await Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => const MinamiChineseLessonsScreen(),
                  ),
                );
              } else if (value == 'profile') {
                await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const MinamiProfilePage()));
                if (mounted) _syncAuthenticatedProfile();
              } else if (value == 'auth') {
                await _openMainAccount();
              } else if (value == 'logout') {
                try {
                  await SupabaseSocialService.instance.signOut();
                } catch (e) {
                  if (mounted) {
                    messenger.showSnackBar(
                      SnackBar(content: Text('Đăng xuất chưa thành công: $e')),
                    );
                  }
                }
                if (mounted) _syncAuthenticatedProfile();
              }
            },
            itemBuilder: (context) => [
              const PopupMenuItem<String>(
                value: 'chinese-lessons',
                child: Text('Bài học tiếng Trung'),
              ),
              PopupMenuItem<String>(
                value: _currentUser == null ? 'auth' : 'profile',
                child: Text(_currentUser == null ? 'Đăng nhập / Tạo tài khoản' : 'Trang cá nhân: ${_currentUser!.name}'),
              ),
              if (_currentUser != null)
                const PopupMenuItem<String>(value: 'logout', child: Text('Đăng xuất')),
            ],
          ),
          IconButton(
            icon: const Icon(Icons.view_in_ar_rounded),
            tooltip: 'MINAMI 3D STUDIO – Sắp ra mắt',
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => const Minami3DStudioScreen(),
                ),
              );
            },
          ),
          IconButton(
            icon: const Icon(Icons.forum),
            tooltip: 'Mạng xã hội học tiếng Nhật',
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const JapaneseSocialHub()),
              );
            },
          ),
          IconButton(
            icon: const Icon(Icons.menu_book_rounded),
            tooltip: 'Từ điển MINAMI tổng hợp',
            onPressed: () {
              TtsReader.stop();
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => MinamiDictionaryScreen(entries: _allWords),
                ),
              );
            },
          ),
          IconButton(
            icon: const Icon(Icons.language_rounded),
            tooltip: 'Từ điển tiếng Trung – Việt',
            onPressed: () {
              TtsReader.stop();
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => const MinamiChineseDictionaryScreen(),
                ),
              );
            },
          ),
          IconButton(
            icon: const Icon(Icons.interpreter_mode_rounded),
            tooltip: 'Máy phiên dịch 2 chiều (Việt ⇄ Nhật / Trung)',
            onPressed: () {
              TtsReader.stop();
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => const MinamiVoiceTranslateScreen(),
                ),
              );
            },
          ),
          IconButton(
            icon: const Icon(Icons.translate),
            tooltip: 'Đọc song ngữ Kanji & Từ vựng (N5 - N1)',
            onPressed: _openBilingualDictionaryScreen,
          ),
          if (_selectedType == 'kanji')
            IconButton(
              icon: Icon(_isKanjiGridMode ? Icons.view_list : Icons.grid_view),
              tooltip: _isKanjiGridMode
                  ? 'Chuyển sang dạng Danh sách'
                  : 'Chuyển sang dạng Lưới 400 chữ',
              onPressed: () {
                TtsReader.stop();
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
              : Container(
                  color: const Color(0xFFFAF8F6),
                  child: CustomScrollView(
                    slivers: [
                      SliverPadding(
                        padding: const EdgeInsets.all(12.0),
                        sliver: SliverToBoxAdapter(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                      Card(
                        elevation: 0,
                        color: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                          side: const BorderSide(color: Color(0xFFECE4E1)),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Tra từ điển MINAMI',
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                  color: Color(0xFF963D43),
                                ),
                              ),
                              const SizedBox(height: 8),
                              TextField(
                                controller: _quickDictionaryController,
                                textInputAction: TextInputAction.search,
                                onSubmitted: (value) {
                                  TtsReader.stop();
                                  final query = value.trim();
                                  Navigator.of(context).push(
                                    MaterialPageRoute(
                                      builder: (_) => MinamiDictionaryScreen(
                                        entries: _allWords,
                                        initialQuery: query,
                                      ),
                                    ),
                                  );
                                },
                                decoration: InputDecoration(
                                  hintText:
                                      'Nhập từ tiếng Nhật, Hán tự, Pinyin hoặc nghĩa tiếng Việt…',
                                  prefixIcon: const Icon(
                                    Icons.search,
                                    color: Color(0xFF963D43),
                                  ),
                                  suffixIcon: IconButton(
                                    tooltip: 'Xóa',
                                    icon: const Icon(Icons.close),
                                    onPressed: _quickDictionaryController.clear,
                                  ),
                                  filled: true,
                                  fillColor: const Color(0xFFFAF8F6),
                                  contentPadding: const EdgeInsets.symmetric(
                                    vertical: 12,
                                    horizontal: 12,
                                  ),
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(12),
                                    borderSide: BorderSide.none,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 10),
                              Wrap(spacing: 8, runSpacing: 8, children: [
                                FilledButton.icon(
                                  style: FilledButton.styleFrom(
                                    backgroundColor: const Color(0xFF963D43),
                                    foregroundColor: Colors.white,
                                  ),
                                  icon: const Icon(Icons.menu_book_rounded),
                                  label: const Text('Nhật – Việt'),
                                  onPressed: () {
                                    TtsReader.stop();
                                    final query =
                                        _quickDictionaryController.text.trim();
                                    Navigator.of(context).push(
                                      MaterialPageRoute(
                                        builder: (_) => MinamiDictionaryScreen(
                                          entries: _allWords,
                                          initialQuery: query,
                                        ),
                                      ),
                                    );
                                  },
                                ),
                                FilledButton.icon(
                                  style: FilledButton.styleFrom(
                                    backgroundColor: const Color(0xFF1E5A78),
                                    foregroundColor: Colors.white,
                                  ),
                                  icon: const Icon(Icons.language_rounded),
                                  label: const Text('Trung – Việt'),
                                  onPressed: () {
                                    TtsReader.stop();
                                    final query =
                                        _quickDictionaryController.text.trim();
                                    Navigator.of(context).push(
                                      MaterialPageRoute(
                                        builder: (_) =>
                                            MinamiChineseDictionaryScreen(
                                          initialQuery: query,
                                        ),
                                      ),
                                    );
                                  },
                                ),
                                FilledButton.icon(
                                  style: FilledButton.styleFrom(
                                    backgroundColor: const Color(0xFF592D35),
                                    foregroundColor: Colors.white,
                                  ),
                                  icon: const Icon(Icons.mic_rounded),
                                  label: const Text('Phiên dịch 2 chiều'),
                                  onPressed: () {
                                    TtsReader.stop();
                                    Navigator.of(context).push(
                                      MaterialPageRoute(
                                        builder: (_) =>
                                            const MinamiVoiceTranslateScreen(),
                                      ),
                                    );
                                  },
                                ),
                              ]),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      if (_currentUser == null) ...[
                        Card(
                          elevation: 0,
                          color: const Color(0xFFFFF0EE),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                            side: const BorderSide(color: Color(0xFFF0D2CE)),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(14),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Icon(
                                      Icons.waving_hand_rounded,
                                      color: Color(0xFF963D43),
                                      size: 28,
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: const [
                                          Text(
                                            'Chào mừng bạn đến MINAMI!',
                                            style: TextStyle(
                                              fontSize: 16,
                                              fontWeight: FontWeight.bold,
                                              color: Color(0xFF713238),
                                            ),
                                          ),
                                          SizedBox(height: 4),
                                          Text(
                                            'Đăng nhập hoặc tạo tài khoản miễn phí bằng Google để lưu tiến độ, kết nối bạn học và tìm người học tiếng Nhật quanh bạn.',
                                            style: TextStyle(
                                              fontSize: 13,
                                              height: 1.4,
                                              color: Color(0xFF68494B),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 12),
                                SizedBox(
                                  width: double.infinity,
                                  child: FilledButton.icon(
                                    style: FilledButton.styleFrom(
                                      backgroundColor: const Color(0xFF963D43),
                                      foregroundColor: Colors.white,
                                      padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 18),
                                      textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(14),
                                      ),
                                    ),
                                    onPressed: _googleLoginLoading ? null : _continueWithGoogle,
                                    icon: const Icon(Icons.g_mobiledata, size: 30),
                                    label: Text(_googleLoginLoading ? 'Đang kết nối Google...' : 'Đăng nhập / đăng ký bằng Google'),
                                  ),
                                ),
                                const SizedBox(height: 6),
                                const Text(
                                  'Chỉ một lần nhấn với tài khoản Google. Từ điển vẫn sử dụng miễn phí kể cả khi chưa đăng nhập.',
                                  style: TextStyle(fontSize: 12, color: Color(0xFF80696A)),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 10),
                      ],
                      LayoutBuilder(
                        builder: (context, constraints) {
                          final cardWidth = constraints.maxWidth > 720
                              ? (constraints.maxWidth - 12) / 2
                              : constraints.maxWidth;
                          return Wrap(
                            spacing: 12,
                            runSpacing: 10,
                            children: [
                              SizedBox(
                                width: cardWidth,
                                child: Card(
                                  margin: EdgeInsets.zero,
                                  clipBehavior: Clip.antiAlias,
                                  child: InkWell(
                                    onTap: () => Navigator.of(context).push(
                                      MaterialPageRoute(
                                        builder: (_) => const Minami3DStudioScreen(),
                                      ),
                                    ),
                                    child: Ink(
                                      decoration: const BoxDecoration(
                                        gradient: LinearGradient(
                                          colors: [Color(0xFF963D43), Color(0xFF592D35)],
                                          begin: Alignment.topLeft,
                                          end: Alignment.bottomRight,
                                        ),
                                      ),
                                      child: Padding(
                                        padding: const EdgeInsets.all(16),
                                        child: Row(
                                          children: [
                                            const Icon(Icons.view_in_ar_rounded, color: Colors.white, size: 38),
                                            const SizedBox(width: 12),
                                            const Expanded(
                                              child: Column(
                                                crossAxisAlignment: CrossAxisAlignment.start,
                                                children: [
                                                  Text('MINAMI 3D STUDIO', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16)),
                                                  SizedBox(height: 4),
                                                  Text('Biến ảnh kỷ niệm thành mô hình 3D • Sắp ra mắt', style: TextStyle(color: Colors.white, fontSize: 12.5, height: 1.35)),
                                                ],
                                              ),
                                            ),
                                            const Icon(Icons.arrow_forward_ios, color: Colors.white, size: 16),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              SizedBox(
                                width: cardWidth,
                                child: Card(
                                  margin: EdgeInsets.zero,
                                  clipBehavior: Clip.antiAlias,
                                  child: InkWell(
                                    onTap: () {
                                      TtsReader.stop();
                                      setState(() {
                                        _selectedLevel = 'Cuộc sống Nhật Bản';
                                        _selectedType = 'life';
                                      });
                                      _applyFilters();
                                    },
                                    child: Container(
                                      padding: const EdgeInsets.all(16),
                                      decoration: const BoxDecoration(
                                        gradient: LinearGradient(
                                          colors: [Color(0xFFFFF1E8), Color(0xFFFFE4D6)],
                                          begin: Alignment.topLeft,
                                          end: Alignment.bottomRight,
                                        ),
                                      ),
                                      child: Row(
                                        children: [
                                          const Icon(Icons.travel_explore_rounded, color: Color(0xFF9A3412), size: 38),
                                          const SizedBox(width: 12),
                                          const Expanded(
                                            child: Column(
                                              crossAxisAlignment: CrossAxisAlignment.start,
                                              children: [
                                                Text('CUỘC SỐNG NHẬT BẢN', style: TextStyle(color: Color(0xFF7C2D12), fontWeight: FontWeight.bold, fontSize: 16)),
                                                SizedBox(height: 4),
                                                Text('SIM, nhà ở, giao thông, bằng lái và kinh nghiệm thực tế', style: TextStyle(color: Color(0xFF7C2D12), fontSize: 12.5, height: 1.35)),
                                              ],
                                            ),
                                          ),
                                          const Icon(Icons.arrow_forward_ios, color: Color(0xFF9A3412), size: 16),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              SizedBox(
                                width: cardWidth,
                                child: Card(
                                  margin: EdgeInsets.zero,
                                  clipBehavior: Clip.antiAlias,
                                  child: InkWell(
                                    onTap: () {
                                      TtsReader.stop();
                                      Navigator.of(context).push(
                                        MaterialPageRoute(
                                          builder: (_) => const MinamiChineseLessonsScreen(),
                                        ),
                                      );
                                    },
                                    child: Ink(
                                      decoration: const BoxDecoration(
                                        gradient: LinearGradient(
                                          colors: [Color(0xFF1E5A78), Color(0xFF173B59)],
                                          begin: Alignment.topLeft,
                                          end: Alignment.bottomRight,
                                        ),
                                      ),
                                      child: Padding(
                                        padding: const EdgeInsets.all(16),
                                        child: Row(
                                          children: [
                                            const Icon(Icons.menu_book_rounded, color: Colors.white, size: 38),
                                            const SizedBox(width: 12),
                                            const Expanded(
                                              child: Column(
                                                crossAxisAlignment: CrossAxisAlignment.start,
                                                children: [
                                                  Text('HỌC TIẾNG TRUNG · HSK 1–6', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16)),
                                                  SizedBox(height: 4),
                                                  Text('Lộ trình theo cấp độ, từ vựng, Pinyin, ngữ pháp, hội thoại và luyện tập', style: TextStyle(color: Colors.white, fontSize: 12.5, height: 1.35)),
                                                ],
                                              ),
                                            ),
                                            const Icon(Icons.arrow_forward_ios, color: Colors.white, size: 16),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              SizedBox(
                                width: cardWidth,
                                child: Card(
                                  margin: EdgeInsets.zero,
                                  clipBehavior: Clip.antiAlias,
                                  child: InkWell(
                                    onTap: () {
                                      TtsReader.stop();
                                      Navigator.of(context).push(
                                        MaterialPageRoute(
                                          builder: (_) =>
                                              const MinamiVoiceTranslateScreen(),
                                        ),
                                      );
                                    },
                                    child: Ink(
                                      decoration: const BoxDecoration(
                                        gradient: LinearGradient(
                                          colors: [
                                            Color(0xFF7B2D3E),
                                            Color(0xFF1E5A78),
                                          ],
                                          begin: Alignment.topLeft,
                                          end: Alignment.bottomRight,
                                        ),
                                      ),
                                      child: const Padding(
                                        padding: EdgeInsets.all(16),
                                        child: Row(
                                          children: [
                                            Icon(
                                              Icons.interpreter_mode_rounded,
                                              color: Colors.white,
                                              size: 38,
                                            ),
                                            SizedBox(width: 12),
                                            Expanded(
                                              child: Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                                  Text(
                                                    'MÁY PHIÊN DỊCH 2 CHIỀU',
                                                    style: TextStyle(
                                                      color: Colors.white,
                                                      fontWeight:
                                                          FontWeight.bold,
                                                      fontSize: 16,
                                                    ),
                                                  ),
                                                  SizedBox(height: 4),
                                                  Text(
                                                    'Hội thoại Việt ⇄ Nhật & Việt ⇄ Trung bằng giọng nói hoặc văn bản',
                                                    style: TextStyle(
                                                      color: Colors.white,
                                                      fontSize: 12.5,
                                                      height: 1.35,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                            Icon(
                                              Icons.arrow_forward_ios,
                                              color: Colors.white,
                                              size: 16,
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          );
                        },
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: _searchController,
                        onChanged: (_) {
                          TtsReader.stop();
                          _applyFilters();
                        },
                        decoration: InputDecoration(
                          hintText:
                              'Tìm Kanji, âm Hán Việt, số thứ tự (1-400)...',
                          filled: true,
                          fillColor: Colors.white,
                          prefixIcon: const Icon(
                            Icons.search,
                            color: Color(0xFF963D43),
                          ),
                          suffixIcon: IconButton(
                            icon: const Icon(Icons.clear),
                            onPressed: () {
                              TtsReader.stop();
                              _searchController.clear();
                              _applyFilters();
                            },
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(16),
                            borderSide: BorderSide.none,
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(16),
                            borderSide: const BorderSide(
                              color: Color(0xFFE9E1DE),
                            ),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(16),
                            borderSide: const BorderSide(
                              color: Color(0xFF963D43),
                              width: 1.5,
                            ),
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
                              selectedColor: const Color(0xFF963D43),
                              labelStyle: TextStyle(
                                color:
                                    isSelected ? Colors.white : Colors.black87,
                                fontWeight: FontWeight.bold,
                              ),
                              onSelected: (selected) {
                                if (selected) {
                                  TtsReader.stop();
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
                                  const Color(0xFF963D43).withValues(alpha: 0.12),
                              checkmarkColor: const Color(0xFF963D43),
                              labelStyle: TextStyle(
                                color: isSelected
                                    ? const Color(0xFF963D43)
                                    : Colors.black87,
                                fontWeight: isSelected
                                    ? FontWeight.bold
                                    : FontWeight.normal,
                              ),
                              onSelected: (_) {
                                TtsReader.stop();
                                if (value == 'reading') {
                                  if (['N1', 'N2', 'N3'].contains(_selectedLevel)) {
                                    Navigator.of(context).push(
                                      MaterialPageRoute(
                                        builder: (_) => DokkaiScreen(level: _selectedLevel),
                                      ),
                                    );
                                  } else {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(content: Text('Bài luyện đọc hiểu hiện có cho N1, N2 và N3.')),
                                    );
                                  }
                                  return;
                                }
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

                            ],
                          ),
                        ),
                      ),
                      if (_foundWords.isNotEmpty)
                        if (_selectedType == 'kanji' && _isKanjiGridMode)
                          SliverToBoxAdapter(
                            child: Padding(
                              padding: const EdgeInsets.fromLTRB(12, 0, 12, 16),
                              child: _buildKanjiGridView(),
                            ),
                          )
                        else
                          SliverPadding(
                            padding: const EdgeInsets.fromLTRB(12, 0, 12, 16),
                            sliver: SliverList(
                              delegate: SliverChildBuilderDelegate(
                                (context, index) {
                                  final item = _foundWords[index];
                                  if (item['type'] == 'kanji') {
                                    return _buildKanjiCard(item, totalKanjiInLevel);
                                  }
                                  return _buildGeneralCard(item);
                                },
                                childCount: _foundWords.length,
                              ),
                            ),
                          )
                      else if (_selectedType == 'life')
                        SliverToBoxAdapter(
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(12, 0, 12, 16),
                            child: CuocSongNhatBanSection(
                              initiallyExpanded: true,
                              currentUser: _currentUser,
                              onUserChanged: (user) {
                                if (mounted) {
                                  setState(() => _currentUser = user);
                                }
                              },
                            ),
                          ),
                        )
                      else
                        SliverFillRemaining(
                          hasScrollBody: false,
                          child: Center(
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
