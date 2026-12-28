import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../cuoc_song_nhat_ban_section.dart';
import '../social/japanese_social_hub.dart';
import '../social/minami_profile_page.dart';
import '../social/supabase_social_service.dart';
import '../tts_reader.dart';
import 'dokkai_screen.dart';
import 'minami_chinese_dictionary_screen.dart';
import 'minami_chinese_lessons_screen.dart';
import 'minami_bjt_lessons_screen.dart';
import 'minami_voice_translate_screen.dart';
import 'minami_3d_studio_screen.dart';
import '../features/driving_license/driving_license_screens.dart';

/// New, additive MINAMI information architecture. Existing feature screens
/// remain intact and are opened through their established widgets/routes.
class MinamiHomeShell extends StatefulWidget {
  const MinamiHomeShell({super.key, this.initialIndex = 0});

  final int initialIndex;

  @override
  State<MinamiHomeShell> createState() => _MinamiHomeShellState();
}

class _MinamiHomeShellState extends State<MinamiHomeShell> {
  late int _selectedIndex = widget.initialIndex.clamp(0, 4);
  bool _googleLoginLoading = false;
  bool _socialInitializationComplete = false;
  // OAuth redirects reload Flutter Web. Supabase restores the session as
  // initialSession (not signedIn), so remember whether this page load is the
  // OAuth callback before Supabase cleans the callback URL.
  late final bool _isOAuthCallback =
      SupabaseSocialService.isOAuthCallbackUri(Uri.base);
  StreamSubscription<AuthState>? _authSubscription;

  @override
  void initState() {
    super.initState();
    // Capture the callback URL synchronously before Supabase initialization
    // exchanges the PKCE code and cleans the browser URL.
    final isOAuthCallback = _isOAuthCallback;
    debugPrint('MINAMI OAuth callback detected: $isOAuthCallback');
    _prepareSocialAuth();
  }

  // Initialize Supabase before the visitor taps Google. On mobile in-app
  // browsers, awaiting initialization inside the tap handler can consume the
  // browser's temporary user activation and cause the OAuth popup to be blocked.
  Future<void> _prepareSocialAuth() async {
    await SupabaseSocialService.initialize();
    if (!mounted) return;

    final service = SupabaseSocialService.instance;
    // Subscribe immediately after initialize. On recent supabase_flutter
    // versions, a web OAuth callback is exchanged just after initialize
    // completes, so currentSession can still be null at that exact moment.
    _authSubscription = service.authStateChanges?.listen(
      (authState) {
        if (!mounted) return;
        final hasSession =
            authState.session != null || service.currentSession != null;

        final completedOAuthCallback =
            authState.event == AuthChangeEvent.initialSession &&
            _isOAuthCallback &&
            hasSession;
        if ((authState.event == AuthChangeEvent.signedIn && hasSession) ||
            completedOAuthCallback) {
          // Always finish authentication on the learning home. In a browser
          // OAuth round-trip, the restored session arrives as initialSession;
          // treating it like signedIn prevents stale profile/deep-link routes
          // from being restored after Google sends the browser back to MINAMI.
          final navigator = Navigator.of(context);
          if (navigator.canPop()) {
            navigator.popUntil((route) => route.isFirst);
          }
          if (mounted) setState(() => _selectedIndex = 0);
          return;
        }

        // Rebuild the account button after initial session restoration,
        // token refresh, sign-out, and other auth-state changes.
        setState(() {});
      },
      onError: (Object error) {
        debugPrint('MINAMI auth state stream error: $error');
      },
    );

    if (mounted) {
      setState(() => _socialInitializationComplete = true);
    }
  }

  @override
  void dispose() {
    _authSubscription?.cancel();
    super.dispose();
  }

  Future<void> _continueWithGoogle() async {
    if (_googleLoginLoading) return;
    final social = SupabaseSocialService.instance;
    if (social.isLoggedIn) {
      _open(const MinamiProfilePage());
      return;
    }
    setState(() => _googleLoginLoading = true);
    try {
      if (!_socialInitializationComplete || social.client == null) {
        throw Exception('MINAMI đang chuẩn bị đăng nhập. Vui lòng thử lại sau giây lát.');
      }
      // Keep this call directly in the original tap flow; do not await any
      // setup/network work before Supabase starts the OAuth navigation.
      await social.signInWithGoogle();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Không thể kết nối Google: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _googleLoginLoading = false);
    }
  }

  void _openDictionary() {
    TtsReader.stop();
    Navigator.of(context).pushNamed('/dictionary');
  }

  void _open(Widget page) {
    TtsReader.stop();
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));
  }

  Widget _featureCard({
    required IconData icon,
    required String title,
    required String subtitle,
    required Color color,
    required VoidCallback onTap,
  }) {
    return Card(
      elevation: 0,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(color: Color(0xFFE8E5E2)),
      ),
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: .10),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(icon, color: color, size: 26),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 4),
                    Text(subtitle, style: const TextStyle(fontSize: 12.5, color: Color(0xFF686868), height: 1.35)),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right_rounded, color: Color(0xFF858585)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _home() {
    final screenWidth = MediaQuery.sizeOf(context).width;
    final horizontalPadding = screenWidth < 360 ? 14.0 : 18.0;
    final heroPadding = screenWidth < 360 ? 18.0 : 22.0;
    final heroTitleSize = screenWidth < 360 ? 24.0 : 27.0;
    return ListView(
      padding: EdgeInsets.fromLTRB(horizontalPadding, 12, horizontalPadding, 28),
      children: [
        Container(
          padding: EdgeInsets.all(heroPadding),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            gradient: const LinearGradient(
              colors: [Color(0xFF963D43), Color(0xFF642E38)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('MINAMI', style: TextStyle(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.w700, letterSpacing: 2)),
              SizedBox(height: 10),
              Text('Học ngôn ngữ,\nmở rộng tương lai.', style: TextStyle(color: Colors.white, fontSize: heroTitleSize, height: 1.15, fontWeight: FontWeight.w800)),
              SizedBox(height: 10),
              Text('Tiếng Nhật · Tiếng Trung · Cuộc sống tại Nhật', style: TextStyle(color: Colors.white, fontSize: 13)),
              SizedBox(height: 18),
              Align(
                alignment: Alignment.centerLeft,
                child: SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: (_googleLoginLoading || !_socialInitializationComplete) ? null : _continueWithGoogle,
                  style: FilledButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: Color(0xFF762F39),
                    padding: EdgeInsets.symmetric(horizontal: 18, vertical: 13),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(14))),
                  ),
                  icon: Icon(Icons.g_mobiledata_rounded, size: 28),
                    label: Text(
                      _googleLoginLoading
                          ? 'Đang kết nối Google...'
                          : (SupabaseSocialService.instance.isLoggedIn
                              ? 'Tài khoản của tôi'
                              : (_socialInitializationComplete
                                  ? 'Đăng nhập bằng Google'
                                  : 'Đang chuẩn bị đăng nhập...')),
                      style: TextStyle(fontWeight: FontWeight.w800),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        const Text('BẮT ĐẦU NHANH', style: TextStyle(fontSize: 12, letterSpacing: 1.1, fontWeight: FontWeight.w800, color: Color(0xFF77716E))),
        const SizedBox(height: 10),
        _featureCard(
          icon: Icons.search_rounded,
          title: 'Tra từ điển Nhật – Việt',
          subtitle: 'Kanji, từ vựng, ngữ pháp và JLPT N5–N1',
          color: const Color(0xFF963D43),
          onTap: _openDictionary,
        ),
        _featureCard(
          icon: Icons.business_center_rounded,
          title: 'Học tiếng Nhật thương mại BJT',
          subtitle: 'Luyện giao tiếp công sở, kính ngữ, nghe hiểu và đọc tài liệu',
          color: const Color(0xFF3D5368),
          onTap: () => _open(const MinamiBjtLessonsScreen()),
        ),
        _featureCard(
          icon: Icons.translate_rounded,
          title: 'Từ điển Trung – Việt',
          subtitle: 'Tra chữ Hán, Pinyin và nghĩa tiếng Việt',
          color: const Color(0xFF1E5A78),
          onTap: () => _open(const MinamiChineseDictionaryScreen()),
        ),
        _featureCard(
          icon: Icons.mic_rounded,
          title: 'Phiên dịch giọng nói',
          subtitle: 'Hỗ trợ hội thoại Việt ⇄ Nhật / Trung',
          color: const Color(0xFF76506C),
          onTap: () => _open(const MinamiVoiceTranslateScreen()),
        ),
        const SizedBox(height: 18),
        const Text('KHÁM PHÁ MINAMI', style: TextStyle(fontSize: 12, letterSpacing: 1.1, fontWeight: FontWeight.w800, color: Color(0xFF77716E))),
        const SizedBox(height: 10),
        _featureCard(
          icon: Icons.school_rounded,
          title: 'Tiếng Nhật JLPT & đọc hiểu',
          subtitle: 'Từ vựng, Kanji, ngữ pháp N5–N1 và đọc hiểu theo cấp độ',
          color: const Color(0xFF963D43),
          onTap: () => setState(() => _selectedIndex = 1),
        ),
        const SizedBox(height: 10),
        const Text('ĐỌC HIỂU JLPT THEO CẤP ĐỘ',
            style: TextStyle(fontSize: 11, letterSpacing: 1, fontWeight: FontWeight.w800, color: Color(0xFF77716E))),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: ['N1', 'N2', 'N3'].map((level) => ActionChip(
            avatar: const Icon(Icons.menu_book_rounded, size: 17),
            label: Text('JLPT $level'),
            onPressed: () => _open(DokkaiScreen(level: level)),
          )).toList(),
        ),
        const SizedBox(height: 14),
        const Text('TIẾNG TRUNG HSK THEO CẤP ĐỘ',
            style: TextStyle(fontSize: 11, letterSpacing: 1, fontWeight: FontWeight.w800, color: Color(0xFF77716E))),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: List.generate(6, (index) {
            final level = index + 1;
            return ActionChip(
              avatar: const Icon(Icons.translate_rounded, size: 17),
              label: Text('HSK $level'),
              onPressed: () => _open(MinamiChineseLessonsScreen(initialLevel: level)),
            );
          }),
        ),
        _featureCard(
          icon: Icons.menu_book_rounded,
          title: 'Lộ trình tiếng Trung HSK 1–6',
          subtitle: 'Từ vựng, mẫu câu và bài luyện theo cấp độ',
          color: const Color(0xFF1E5A78),
          onTap: () => _open(const MinamiChineseLessonsScreen()),
        ),
        _featureCard(
          icon: Icons.view_in_ar_rounded,
          title: 'MINAMI 3D Studio',
          subtitle: 'Khám phá không gian thiết kế và mô hình 3D',
          color: const Color(0xFF476A78),
          onTap: () => _open(const Minami3DStudioScreen()),
        ),
        _featureCard(
          icon: Icons.travel_explore_rounded,
          title: 'Cuộc sống Nhật Bản',
          subtitle: 'SIM, Internet, nhà ở, bằng lái và thủ tục',
          color: const Color(0xFFB56B35),
          onTap: () => _open(const _MinamiLifePage()),
        ),
        _featureCard(
          icon: Icons.directions_car_filled_rounded,
          title: 'Thi bằng lái xe Nhật Bản',
          subtitle: '仮免・本免・原付, thi thử, ôn câu sai và tìm trường lái xe',
          color: const Color(0xFF293D43),
          onTap: () => _open(const DrivingLicenseHomeScreen()),
        ),
      ],
    );
  }

  Widget _learning() => ListView(
    padding: const EdgeInsets.fromLTRB(18, 12, 18, 28),
    children: [
      const Text('Lộ trình học tập', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800)),
      const SizedBox(height: 6),
      const Text('Chọn mục tiêu phù hợp. MINAMI sẽ tiếp tục mở rộng bài học và theo dõi tiến bộ theo kỹ năng.'),
      const SizedBox(height: 18),
      _featureCard(icon: Icons.flag_rounded, title: 'JLPT N5–N1', subtitle: 'Từ vựng, Kanji, ngữ pháp và đọc hiểu theo cấp độ', color: const Color(0xFF963D43), onTap: _openDictionary),
      const SizedBox(height: 8),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: ['N1', 'N2', 'N3'].map((level) => ActionChip(
          label: Text('Đọc hiểu $level'),
          onPressed: () => _open(DokkaiScreen(level: level)),
        )).toList(),
      ),
      _featureCard(icon: Icons.business_center_rounded, title: 'BJT – tiếng Nhật thương mại', subtitle: '12 bài học thực tế: kính ngữ, email, họp, khách hàng và đàm phán', color: const Color(0xFF3D5368), onTap: () => _open(const MinamiBjtLessonsScreen())),
      _featureCard(icon: Icons.chat_rounded, title: 'Giao tiếp tiếng Nhật', subtitle: 'Luyện tình huống thực tế tại Nhật', color: const Color(0xFFB56B35), onTap: () => _open(const MinamiVoiceTranslateScreen())),
      _featureCard(icon: Icons.school_rounded, title: 'HSK 1–6', subtitle: 'Lộ trình tiếng Trung theo cấp độ', color: const Color(0xFF1E5A78), onTap: () => _open(const MinamiChineseLessonsScreen())),
      const SizedBox(height: 8),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: List.generate(6, (index) {
          final level = index + 1;
          return ActionChip(
            label: Text('HSK $level'),
            onPressed: () => _open(MinamiChineseLessonsScreen(initialLevel: level)),
          );
        }),
      ),
      _featureCard(icon: Icons.record_voice_over_rounded, title: 'Từ điển Trung – Việt', subtitle: 'Tra cứu và nghe phát âm', color: const Color(0xFF1E5A78), onTap: () => _open(const MinamiChineseDictionaryScreen())),
    ],
  );

  Widget _dictionary() => ListView(
    padding: const EdgeInsets.fromLTRB(18, 12, 18, 28),
    children: [
      const Text('Từ điển MINAMI', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800)),
      const SizedBox(height: 6),
      const Text('Tra cứu, nghe phát âm và học qua ngữ cảnh.'),
      const SizedBox(height: 18),
      _featureCard(icon: Icons.menu_book_rounded, title: 'Từ điển Nhật – Việt', subtitle: 'Kanji, từ vựng, ngữ pháp và JLPT', color: const Color(0xFF963D43), onTap: _openDictionary),
      _featureCard(icon: Icons.language_rounded, title: 'Từ điển Trung – Việt', subtitle: 'Chữ Hán, Pinyin và nghĩa tiếng Việt', color: const Color(0xFF1E5A78), onTap: () => _open(const MinamiChineseDictionaryScreen())),
      _featureCard(icon: Icons.record_voice_over_rounded, title: 'Phiên dịch hai chiều', subtitle: 'Việt ⇄ Nhật và Việt ⇄ Trung', color: const Color(0xFF76506C), onTap: () => _open(const MinamiVoiceTranslateScreen())),
    ],
  );

  Widget _personal() => ListView(
    padding: const EdgeInsets.fromLTRB(18, 12, 18, 28),
    children: [
      const Text('Không gian cá nhân', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800)),
      const SizedBox(height: 6),
      const Text('Quản lý tài khoản, kết nối cộng đồng và theo dõi hành trình học.'),
      const SizedBox(height: 18),
      _featureCard(icon: Icons.account_circle_rounded, title: 'Hồ sơ học viên', subtitle: 'Thông tin tài khoản và cá nhân', color: const Color(0xFF963D43), onTap: () => _open(const MinamiProfilePage())),
      _featureCard(icon: Icons.groups_rounded, title: 'Cộng đồng MINAMI', subtitle: 'Kết nối và trao đổi cùng người học', color: const Color(0xFF1E5A78), onTap: () => _open(const JapaneseSocialHub())),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final pages = [_home(), _learning(), _dictionary(), const _MinamiLifePage(), _personal()];
    final titles = ['Trang chủ', 'Học tập', 'Từ điển', 'Cuộc sống', 'Cá nhân'];
    return Scaffold(
      backgroundColor: const Color(0xFFFAF8F6),
      appBar: AppBar(
        title: Text(titles[_selectedIndex], style: const TextStyle(fontWeight: FontWeight.w800)),
        backgroundColor: const Color(0xFFFAF8F6),
        surfaceTintColor: Colors.transparent,
        actions: [
          IconButton(
            tooltip: 'Tìm kiếm từ điển',
            icon: const Icon(Icons.search_rounded),
            onPressed: () => setState(() => _selectedIndex = 2),
          ),
        ],
      ),
      body: SafeArea(child: IndexedStack(index: _selectedIndex, children: pages)),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedIndex,
        onDestinationSelected: (index) => setState(() => _selectedIndex = index),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home_rounded), label: 'Trang chủ'),
          NavigationDestination(icon: Icon(Icons.school_outlined), selectedIcon: Icon(Icons.school_rounded), label: 'Học tập'),
          NavigationDestination(icon: Icon(Icons.search_outlined), selectedIcon: Icon(Icons.search_rounded), label: 'Từ điển'),
          NavigationDestination(icon: Icon(Icons.explore_outlined), selectedIcon: Icon(Icons.explore_rounded), label: 'Cuộc sống'),
          NavigationDestination(icon: Icon(Icons.person_outline_rounded), selectedIcon: Icon(Icons.person_rounded), label: 'Cá nhân'),
        ],
      ),
    );
  }
}

class _MinamiLifePage extends StatelessWidget {
  const _MinamiLifePage();

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xFFFAF8F6),
    body: ListView(
      padding: const EdgeInsets.fromLTRB(18, 12, 18, 28),
      children: const [
        Text('Sống tốt hơn tại Nhật', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800)),
        SizedBox(height: 6),
        Text('Hướng dẫn thực tế, dễ hiểu và có thể áp dụng ngay.'),
        SizedBox(height: 14),
        CuocSongNhatBanSection(initiallyExpanded: true),
      ],
    ),
  );
}
