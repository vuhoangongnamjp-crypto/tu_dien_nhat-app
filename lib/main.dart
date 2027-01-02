import 'dart:async';
import 'dart:convert';
import 'dart:ui' show PlatformDispatcher;
import 'package:material_ui/material_ui.dart';
import 'l10n/app_localizations.dart';
import 'services/minami_locale_service.dart';
import 'services/minami_ui_copy.dart';
import 'widgets/minami_language_switcher.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_web_plugins/url_strategy.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show OAuthProvider;
import 'package:ruby_text/ruby_text.dart';
import 'bilingual_dictionary_widget.dart';
import 'screens/bjt_screen.dart';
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
import 'services/minami_cjk_font.dart';
import 'social/japanese_social_hub.dart';
import 'social/minami_profile_page.dart';
import 'social/supabase_social_service.dart';
import 'social/minami_auth_config.dart';
import 'social/minami_facebook_login_button.dart';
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
    Localizations.localeOf(context); // rebuild immediately on language switch
    final text = message ??
        minamiTr('Đã xảy ra sự cố tạm thời khi hiển thị màn hình này. Bạn có thể quay lại hoặc về trang chủ để tiếp tục học.');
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
                Text(
                  minamiTr('Không thể hiển thị màn hình'),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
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
                      label: Text(minamiTr('Quay lại')),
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
                      label: Text(minamiTr('Trang chủ')),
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

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Register the bundled CJK subset before first paint so Japanese and
  // Chinese text does not flash as tofu squares on web. Never block the
  // app on it: after a short timeout, start anyway and let the font
  // apply when it finishes loading.
  // Never block first paint on the 800KB CJK font: on a phone/Facebook
  // webview that await left a white screen for up to 2.5s. Start it now,
  // paint immediately with system fallback, font applies when ready.
  unawaited(loadMinamiCjkFont().catchError((_) {}));
  // Supabase OAuth redirects back to a clean path URL. Flutter's default
  // hash URL strategy can prevent the web callback from being processed.
  // Keep the app on path URLs so Google login works after returning from
  // external browsers, including social-network in-app browsers.
  usePathUrlStrategy();
  installMinamiErrorHandlers();

  // Render the dictionary immediately. A slow or unavailable Supabase
  // initialization must never leave the Flutter web page on a blank screen.
  runApp(const JapaneseDictionaryApp());
  unawaited(MinamiLocaleService.load());
  // Warm the bundled dictionary after first paint so tapping Tra từ is
  // instant; delayed so it never competes with opening the app on a
  // phone / Facebook webview.
  Future<void>.delayed(const Duration(milliseconds: 800), () {
    MinamiDictionaryScreen.preloadBundledEntries();
  });
}

/// Wrap a route so the browser tab / shared link carries its own title
/// instead of the app-wide home title.
Widget minamiTitledPage(
  String title,
  Widget child, {
  Map<String, Object?> titleValues = const {},
}) {
  // Browser tab title follows the selected UI language and updates
  // immediately when the user switches (Vietnamese source is the fallback).
  return ValueListenableBuilder<Locale>(
    valueListenable: MinamiLocaleService.locale,
    builder: (context, locale, _) => Title(
      title: titleValues.isEmpty
          ? minamiUiCopy(locale, title)
          : minamiTrf(title, titleValues),
      color: const Color(0xFF963D43),
      child: child,
    ),
  );
}

/// Friendly page for unknown URLs (additive: replaces the old behaviour of
/// silently showing the home screen under a wrong URL, which confused
/// learners and wasted crawler visits). Every existing feature stays
/// reachable from here.
class MinamiNotFoundScreen extends StatelessWidget {
  const MinamiNotFoundScreen({super.key, this.path = ''});

  final String path;

  @override
  Widget build(BuildContext context) {
    Localizations.localeOf(context); // rebuild immediately on language switch
    return Scaffold(
      backgroundColor: const Color(0xFFFAF8F6),
      appBar: AppBar(
        title: Text(minamiTr('Không tìm thấy trang')),
        actions: const [MinamiLanguageSwitcher()],
        backgroundColor: const Color(0xFF963D43),
        foregroundColor: Colors.white,
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.travel_explore_rounded,
                  size: 52,
                  color: Color(0xFF963D43),
                ),
                const SizedBox(height: 14),
                Text(
                  minamiTr('Trang này không tồn tại hoặc đã đổi địa chỉ.'),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                      fontSize: 17, fontWeight: FontWeight.w700),
                ),
                if (path.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(
                    path,
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.black54),
                  ),
                ],
                const SizedBox(height: 18),
                Wrap(
                  spacing: 10,
                  runSpacing: 8,
                  alignment: WrapAlignment.center,
                  children: [
                    FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFF963D43),
                        foregroundColor: Colors.white,
                      ),
                      onPressed: () => Navigator.of(context)
                          .pushNamedAndRemoveUntil('/trang-chu', (route) => false),
                      icon: const Icon(Icons.home_rounded),
                      label: Text(minamiTr('Về trang chủ')),
                    ),
                    OutlinedButton.icon(
                      onPressed: () => Navigator.of(context)
                          .pushNamedAndRemoveUntil(
                            '/dictionary-ja',
                            (route) => false,
                          ),
                      icon: const Icon(Icons.search_rounded),
                      label: Text(minamiTr('Tra từ điển')),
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

class JapaneseDictionaryApp extends StatelessWidget {
  final bool enableSocialAutoInit;

  const JapaneseDictionaryApp({
    super.key,
    this.enableSocialAutoInit = true,
  });

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<Locale>(
      valueListenable: MinamiLocaleService.locale,
      builder: (context, locale, _) => MaterialApp(
      locale: locale,
      supportedLocales: MinamiLocaleService.supportedLocales,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        ...GlobalMaterialLocalizations.delegates,
      ],
      navigatorKey: minamiNavigatorKey,
      debugShowCheckedModeBanner: false,
      title: minamiUiCopy(locale, 'Học tiếng Nhật cho người Việt tại Nhật | Từ điển JLPT, BJT, HSK – MINAMI'),
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF963D43)),
        useMaterial3: true,
        // Bundled CJK subset first (no tofu flash on web), then system
        // Japanese/Chinese fonts, then the engine's downloaded fallback
        // for any glyph outside the subset.
        // Mobile/Facebook: every button is an easy thumb target.
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(minimumSize: const Size(48, 48)),
        ),
        outlinedButtonTheme: OutlinedButtonThemeData(
          style: OutlinedButton.styleFrom(minimumSize: const Size(48, 48)),
        ),
        textButtonTheme: TextButtonThemeData(
          style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
        ),
        iconButtonTheme: IconButtonThemeData(
          style: IconButton.styleFrom(
            minimumSize: const Size(48, 48),
            tapTargetSize: MaterialTapTargetSize.padded,
          ),
        ),
        chipTheme: const ChipThemeData(
          padding: EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        ),
        fontFamilyFallback: const [
          'MinamiCJK',
          'Hiragino Sans',
          'Yu Gothic',
          'Meiryo',
          'PingFang SC',
          'Microsoft YaHei',
          'Noto Sans JP',
          'Noto Sans SC',
          'sans-serif',
        ],
      ),
      builder: (context, child) {
        // Facebook/webview and system font settings can scale text far
        // beyond the layout budget and push labels off a 320-390px phone.
        // Clamp gently: still honours larger text, never breaks the layout.
        final media = MediaQuery.of(context);
        final scaler = media.textScaler.clamp(
          minScaleFactor: 0.9,
          maxScaleFactor: 1.3,
        );
        return MediaQuery(
          data: media.copyWith(textScaler: scaler),
          child: Column(
            children: [
              Expanded(child: child ?? const SizedBox.shrink()),
              MinamiSectionNavigation(
                navigatorKey: minamiNavigatorKey,
                initialIndex:
                    MinamiSectionNavigation.initialIndexForUri(Uri.base),
              ),
            ],
          ),
        );
      },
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
        final profileId = minamiProfileIdFromUri(Uri(path: path));
        if (profileId != null) {
          return MaterialPageRoute(
            settings: settings,
            builder: (_) => minamiTitledPage(
              'Hồ sơ học viên | Nhật Ngữ MINAMI',
              MinamiProfilePage(userId: profileId),
            ),
          );
        }

        MaterialPageRoute route(
          String title,
          Widget child, {
          Map<String, Object?> titleValues = const {},
        }) {
          return MaterialPageRoute(
            settings: settings,
            builder: (_) =>
                minamiTitledPage(title, child, titleValues: titleValues),
          );
        }

        switch (path) {
          case '/dictionary':
          case '/dictionary-ja':
            // /dictionary opens the lookup itself (with ?q= restored), so
            // JLPT cards and shared links land on instant search results.
            return route(
              'Từ điển Nhật – Việt | Tra JLPT N5–N1 – MINAMI',
              MinamiDictionaryScreen(entries: const [], initialQuery: q),
            );
          case '/dictionary-home':
            // The previous dictionary home screen stays available.
            return route(
              'Từ điển MINAMI | Nhật Ngữ MINAMI',
              DictionaryHomeScreen(
                enableSocialAutoInit: enableSocialAutoInit,
              ),
            );
          case '/dictionary-zh':
            return route(
              'Từ điển Trung – Việt | HSK – MINAMI',
              MinamiChineseDictionaryScreen(initialQuery: q),
            );
          case '/interpreter':
          case '/voice-translate':
            final pair = query['pair'] == 'zh'
                ? VoiceInterpreterPair.viZh
                : VoiceInterpreterPair.viJa;
            return route(
              'Phiên dịch giọng nói Việt – Nhật/Trung | MINAMI',
              MinamiVoiceTranslateScreen(initialPair: pair),
            );
          case '/chinese-lessons':
            return route(
              'Học tiếng Trung HSK 1–9 | Nhật Ngữ MINAMI',
              const MinamiChineseLessonsScreen(),
            );
          case '/chinese-reader':
            return route(
              'Đọc tiếng Trung có phiên âm | MINAMI',
              const ChineseVietnameseReaderScreen(),
            );
          case '/bjt':
          case '/bjt-lessons':
            return route(
              'Học BJT – tiếng Nhật thương mại | MINAMI',
              const MinamiBjtLessonsScreen(),
            );
          case '/luyen-thi-bjt':
            // Practice/exam screen, distinct from the BJT lessons above.
            return route(
              'Luyện thi BJT | Nhật Ngữ MINAMI',
              const BjtScreen(),
            );
          case '/driving-license':
            return route(
              'Thi thử bằng lái xe Nhật Bản | MINAMI',
              const DrivingLicenseHomeScreen(),
            );
          case '/japan-life':
          case '/cuoc-song':
            return route(
              'Cuộc sống tại Nhật Bản | MINAMI',
              const MinamiHomeShell(initialIndex: 3),
            );
          case '/hoc-tap':
            return route(
              'Học tập JLPT, BJT, HSK | Nhật Ngữ MINAMI',
              const MinamiHomeShell(initialIndex: 1),
            );
          case '/tu-dien':
            return route(
              'Từ điển Nhật – Việt, Trung – Việt | MINAMI',
              const MinamiHomeShell(initialIndex: 2),
            );
          case '/ca-nhan':
            return route(
              'Cá nhân | Nhật Ngữ MINAMI',
              const MinamiHomeShell(initialIndex: 4),
            );
          case '/social':
            return route(
              'Cộng đồng MINAMI | Tìm bạn học tại Nhật',
              const JapaneseSocialHub(),
            );
          case '/profile':
            return route(
              'Hồ sơ học viên | Nhật Ngữ MINAMI',
              const MinamiProfilePage(),
            );
          case '/dokkai':
            final level = (query['level'] ?? 'N3').toUpperCase();
            return route(
              'Đọc hiểu JLPT {level} | Nhật Ngữ MINAMI',
              DokkaiScreen(level: level),
              titleValues: {'level': level},
            );
          case '/3d-studio':
          case '/studio-3d':
            return route(
              'MINAMI 3D Studio | Nhật Ngữ MINAMI',
              const Minami3DStudioScreen(),
            );
          case '/register':
            return route(
              'Đăng ký | Nhật Ngữ MINAMI',
              DictionaryHomeScreen(
                enableSocialAutoInit: enableSocialAutoInit,
                openAuthOnStart: true,
              ),
            );
          case '/':
          case '/trang-chu':
            if (q.isNotEmpty) {
              return route(
                'Từ điển Nhật – Việt | Tra JLPT N5–N1 – MINAMI',
                MinamiDictionaryScreen(entries: const [], initialQuery: q),
              );
            }
            // Legacy /?tab=<index> links keep opening the same section.
            final requestedTab = int.tryParse(query['tab'] ?? '') ?? 0;
            final initialTab = requestedTab.clamp(0, 4);
            return route(
              'Học tiếng Nhật cho người Việt tại Nhật | Từ điển JLPT, BJT, HSK – MINAMI',
              MinamiHomeShell(initialIndex: initialTab),
            );
          default:
            return route(
              'Không tìm thấy trang | Nhật Ngữ MINAMI',
              MinamiNotFoundScreen(path: path),
            );
        }
      },
      onUnknownRoute: (settings) => MaterialPageRoute(
        settings: settings,
        builder: (_) => minamiTitledPage(
          'Không tìm thấy trang | Nhật Ngữ MINAMI',
          MinamiNotFoundScreen(path: settings.name ?? ''),
        ),
      ),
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
  Timer? _searchDebounce;

  List<WordItem> _allWords = [];
  List<WordItem> _foundWords = [];
  bool _isLoading = true;
  String? _errorMessage;

  String _selectedLevel = 'N1';
  String _selectedType = 'kanji';
  bool _isKanjiGridMode = false;
  UserAccountProfile? _currentUser;
  bool _googleLoginLoading = false;
  bool _facebookLoginLoading = false;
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
          SnackBar(
            content: Text(
              minamiTr('Bạn có thể đăng nhập để truy cập đầy đủ cộng đồng MINAMI.'),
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


  Future<void> _continueWithOAuth(OAuthProvider provider) async {
    final isFacebook = provider == OAuthProvider.facebook;
    if (_googleLoginLoading || _facebookLoginLoading) return;
    if (isFacebook && !minamiFacebookLoginEnabled) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(minamiTr(minamiFacebookLoginComingSoonMessage)),
          duration: Duration(seconds: 6),
        ),
      );
      return;
    }
    setState(() {
      if (isFacebook) {
        _facebookLoginLoading = true;
      } else {
        _googleLoginLoading = true;
      }
    });
    try {
      await SupabaseSocialService.initialize();
      if (isFacebook) {
        await SupabaseSocialService.instance.signInWithFacebook();
      } else {
        await SupabaseSocialService.instance.signInWithGoogle();
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString().replaceFirst('Exception: ', '')),
          duration: const Duration(seconds: 10),
          action: SnackBarAction(
            label: 'Đăng nhập Email',
            onPressed: () => _openMainAccount(),
          ),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _googleLoginLoading = false;
          _facebookLoginLoading = false;
        });
      }
    }
  }

  Future<void> _continueWithGoogle() =>
      _continueWithOAuth(OAuthProvider.google);

  Future<void> _continueWithFacebook() =>
      _continueWithOAuth(OAuthProvider.facebook);

  @override
  void dispose() {
    _searchDebounce?.cancel();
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
                title: Text(minamiTr('Đọc Song Ngữ Kanji & Từ vựng')),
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
                            ? minamiTr('Dừng đọc')
                            : minamiTr('Đọc song ngữ (Nhật + Việt)'),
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
                  minamiTrf('Âm đọc: {reading}', {'reading': hiraganaText}),
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w600,
                    color: Colors.redAccent,
                  ),
                ),
                const SizedBox(height: 8),
              ],
              Text(
                minamiTrf('Hán Việt & Nghĩa: {meaning}', {'meaning': meaningText}),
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
                Text(
                  minamiTr('Từ ghép / Ví dụ:'),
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
                        minamiTrf('Âm đọc: {reading}', {'reading': hiraganaText}),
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
                        minamiTrf('Ví dụ: {example}', {'example': exampleText}),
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
                                isBi ? minamiTr('Dừng') : minamiTr('Song ngữ'),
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
                              label: Text(
                                minamiTr('Nhật (JP)'),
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
                              label: Text(
                                minamiTr('Việt (VI)'),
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
                    minamiTr('${badge['label']}'),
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
                      tooltip: isJa ? minamiTr('Dừng đọc') : minamiTr('Nghe phát âm tiếng Nhật'),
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
                minamiTrf('Nghĩa: {meaning}', {'meaning': meaningText}),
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
                          isBi ? minamiTr('Dừng song ngữ') : minamiTr('Đọc song ngữ (JP + VI)'),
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
                        label: Text(
                          minamiTr('Nhật (JP)'),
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
                        label: Text(
                          minamiTr('Việt (VI)'),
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
                  minamiTrf('Ví dụ: {example}', {'example': exampleText}),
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
    Localizations.localeOf(context); // rebuild immediately on language switch
    final totalKanjiInLevel = _countByTypeInCurrentLevel('kanji');

    return Scaffold(
      appBar: AppBar(
        title: Text(
          minamiTrf('Tiếng Nhật JLPT ({level})', {'level': minamiTr(_selectedLevel)}),
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        backgroundColor: const Color(0xFF963D43),
        foregroundColor: Colors.white,
        actions: [
          const MinamiLanguageSwitcher(),
          if (_currentUser == null)
            IconButton(
              tooltip: minamiFacebookLoginEnabled ? minamiTr('Đăng nhập Facebook') : minamiTr(minamiFacebookLoginComingSoonLabel),
              onPressed: (_googleLoginLoading || _facebookLoginLoading)
                  ? null
                  : _continueWithFacebook,
              icon: const Icon(Icons.facebook),
            ),
          if (_currentUser == null)
            TextButton.icon(
              onPressed: (_googleLoginLoading || _facebookLoginLoading) ? null : _continueWithGoogle,
              style: TextButton.styleFrom(
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(horizontal: 8),
              ),
              icon: const Icon(Icons.g_mobiledata, size: 27),
              label: Text(
                _googleLoginLoading ? minamiTr('Đang vào...') : 'Google',
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
          PopupMenuButton<String>(
            tooltip: minamiTr('Tùy chọn MINAMI'),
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
                      SnackBar(content: Text(minamiTrf('Đăng xuất chưa thành công: {error}', {'error': e}))),
                    );
                  }
                }
                if (mounted) _syncAuthenticatedProfile();
              }
            },
            itemBuilder: (context) => [
              PopupMenuItem<String>(
                value: 'chinese-lessons',
                child: Text(minamiTr('Bài học tiếng Trung')),
              ),
              PopupMenuItem<String>(
                value: _currentUser == null ? 'auth' : 'profile',
                child: Text(_currentUser == null ? minamiTr('Đăng nhập / Tạo tài khoản') : minamiTrf('Trang cá nhân: {name}', {'name': _currentUser!.name})),
              ),
              if (_currentUser != null)
                PopupMenuItem<String>(value: 'logout', child: Text(minamiTr('Đăng xuất'))),
            ],
          ),
          IconButton(
            icon: const Icon(Icons.view_in_ar_rounded),
            tooltip: minamiTr('MINAMI 3D STUDIO – Sắp ra mắt'),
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
            tooltip: minamiTr('Mạng xã hội học tiếng Nhật'),
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const JapaneseSocialHub()),
              );
            },
          ),
          IconButton(
            icon: const Icon(Icons.menu_book_rounded),
            tooltip: minamiTr('Từ điển MINAMI tổng hợp'),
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
            tooltip: minamiTr('Từ điển tiếng Trung – Việt'),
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
            tooltip: minamiTr('Máy phiên dịch 2 chiều (Việt ⇄ Nhật / Trung)'),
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
            tooltip: minamiTr('Đọc song ngữ Kanji & Từ vựng (N5 - N1)'),
            onPressed: _openBilingualDictionaryScreen,
          ),
          if (_selectedType == 'kanji')
            IconButton(
              icon: Icon(_isKanjiGridMode ? Icons.view_list : Icons.grid_view),
              tooltip: _isKanjiGridMode
                  ? minamiTr('Chuyển sang dạng Danh sách')
                  : minamiTr('Chuyển sang dạng Lưới 400 chữ'),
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
                              Text(
                                minamiTr('Tra từ điển MINAMI'),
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
                                      minamiTr('Nhập từ tiếng Nhật, Hán tự, Pinyin hoặc nghĩa tiếng Việt…'),
                                  prefixIcon: const Icon(
                                    Icons.search,
                                    color: Color(0xFF963D43),
                                  ),
                                  suffixIcon: IconButton(
                                    tooltip: minamiTr('Xóa'),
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
                                  label: Text(minamiTr('Nhật – Việt')),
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
                                  label: Text(minamiTr('Trung – Việt')),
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
                                  label: Text(minamiTr('Phiên dịch 2 chiều')),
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
                                            minamiTr('Chào mừng bạn đến MINAMI!'),
                                            style: TextStyle(
                                              fontSize: 16,
                                              fontWeight: FontWeight.bold,
                                              color: Color(0xFF713238),
                                            ),
                                          ),
                                          SizedBox(height: 4),
                                          Text(
                                            minamiTr('Đăng nhập Google là dùng được ngay, không cần tạo tài khoản (Facebook sắp mở) để lưu tiến độ, kết nối bạn học và tìm người học tiếng Nhật quanh bạn.'),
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
                                    onPressed: (_googleLoginLoading || _facebookLoginLoading) ? null : _continueWithGoogle,
                                    icon: const Icon(Icons.g_mobiledata, size: 30),
                                    label: Text(_googleLoginLoading ? minamiTr('Đang kết nối Google...') : minamiTr('Đăng nhập Google — không cần tạo tài khoản'), maxLines: 1, softWrap: false),
                                  ),
                                ),
                                const SizedBox(height: 10),
                                MinamiFacebookLoginButton(
                                  loading: _facebookLoginLoading,
                                  onPressed: (_googleLoginLoading || _facebookLoginLoading)
                                      ? null
                                      : _continueWithFacebook,
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  minamiTr('Đăng nhập Facebook sắp mở. Hiện tại bấm Đăng nhập Google ngay tại đây, kể cả khi mở từ Facebook. Từ điển vẫn miễn phí kể cả khi chưa đăng nhập.'),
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
                                                  Text(minamiTr('Biến ảnh kỷ niệm thành mô hình 3D • Sắp ra mắt'), style: TextStyle(color: Colors.white, fontSize: 12.5, height: 1.35)),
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
                                                Text(minamiTr('CUỘC SỐNG NHẬT BẢN'), style: TextStyle(color: Color(0xFF7C2D12), fontWeight: FontWeight.bold, fontSize: 16)),
                                                SizedBox(height: 4),
                                                Text(minamiTr('SIM, nhà ở, giao thông, bằng lái và kinh nghiệm thực tế'), style: TextStyle(color: Color(0xFF7C2D12), fontSize: 12.5, height: 1.35)),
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
                                                  Text(minamiTr('HỌC TIẾNG TRUNG · HSK 1–6'), style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16)),
                                                  SizedBox(height: 4),
                                                  Text(minamiTr('Lộ trình theo cấp độ, từ vựng, Pinyin, ngữ pháp, hội thoại và luyện tập'), style: TextStyle(color: Colors.white, fontSize: 12.5, height: 1.35)),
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
                                                    minamiTr('MÁY PHIÊN DỊCH 2 CHIỀU'),
                                                    style: TextStyle(
                                                      color: Colors.white,
                                                      fontWeight:
                                                          FontWeight.bold,
                                                      fontSize: 16,
                                                    ),
                                                  ),
                                                  SizedBox(height: 4),
                                                  Text(
                                                    minamiTr('Hội thoại Việt ⇄ Nhật & Việt ⇄ Trung bằng giọng nói hoặc văn bản'),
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
                                          builder: (_) => const BjtScreen(),
                                        ),
                                      );
                                    },
                                    child: Ink(
                                      decoration: const BoxDecoration(
                                        gradient: LinearGradient(
                                          colors: [
                                            Color(0xFF284B63),
                                            Color(0xFF3C6E71),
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
                                              Icons.business_center_rounded,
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
                                                    minamiTr('LUYỆN THI BJT'),
                                                    style: TextStyle(
                                                      color: Colors.white,
                                                      fontWeight:
                                                          FontWeight.bold,
                                                      fontSize: 16,
                                                    ),
                                                  ),
                                                  SizedBox(height: 4),
                                                  Text(
                                                    minamiTr('Tiếng Nhật thương mại trích nguồn rõ & gắn nhãn mục chưa đối chiếu'),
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
                        onChanged: (value) {
                          _searchDebounce?.cancel();
                          TtsReader.stop();
                          if (value.trim().isEmpty) {
                            _applyFilters();
                            return;
                          }
                          _searchDebounce = Timer(
                            const Duration(milliseconds: 60),
                            () {
                              if (mounted) _applyFilters();
                            },
                          );
                        },
                        decoration: InputDecoration(
                          hintText:
                              minamiTr('Tìm Kanji, âm Hán Việt, số thứ tự (1-400)...'),
                          filled: true,
                          fillColor: Colors.white,
                          prefixIcon: const Icon(
                            Icons.search,
                            color: Color(0xFF963D43),
                          ),
                          suffixIcon: IconButton(
                            icon: const Icon(Icons.clear),
                            onPressed: () {
                              _searchDebounce?.cancel();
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
                              label: Text(minamiTr(level)),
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
                              label: Text('${minamiTr(cat['label']!)} ($count)'),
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
                                      SnackBar(content: Text(minamiTr('Bài luyện đọc hiểu hiện có cho N1, N2 và N3.'))),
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
                              minamiTrf('Chưa có dữ liệu cho mục này ở cấp {level}', {'level': minamiTr(_selectedLevel)}),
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