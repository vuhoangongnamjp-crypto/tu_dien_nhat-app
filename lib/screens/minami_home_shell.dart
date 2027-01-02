import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../cuoc_song_nhat_ban_section.dart';
import '../social/japanese_social_hub.dart';
import '../social/minami_profile_page.dart';
import '../social/supabase_social_service.dart';
import '../social/minami_browser_info.dart';
import '../social/minami_auth_config.dart';
import '../social/minami_facebook_login_button.dart';
import '../tts_reader.dart';
import 'dokkai_screen.dart';
import 'minami_chinese_dictionary_screen.dart';
import 'minami_chinese_lessons_screen.dart';
import 'minami_bjt_lessons_screen.dart';
import 'minami_voice_translate_screen.dart';
import 'minami_3d_studio_screen.dart';
import 'minami_kagoshima_roleplay_screen.dart';
import 'minami_section_navigation.dart';
import '../features/driving_license/driving_license_screens.dart';
import '../services/affiliate_links.dart';
import '../services/minami_ui_copy.dart';
import '../widgets/affiliate_card.dart';
import '../widgets/minami_logo_mark.dart';
import '../l10n/app_localizations.dart';
import '../widgets/minami_language_switcher.dart';

/// New, additive MINAMI information architecture. Existing feature screens
/// remain intact and are opened through their established widgets/routes.
class MinamiHomeShell extends StatefulWidget {
  const MinamiHomeShell({
    super.key,
    this.initialIndex = 0,
    this.socialInAppBrowser,
  });

  final int initialIndex;

  /// Override Facebook/Instagram webview detection (used in tests).
  final bool? socialInAppBrowser;

  @override
  State<MinamiHomeShell> createState() => _MinamiHomeShellState();
}

class _MinamiHomeShellState extends State<MinamiHomeShell> {
  late int _selectedIndex = widget.initialIndex.clamp(0, 4);

  // Mobile/Facebook startup: only build a tab the first time it is opened,
  // then keep it alive. Building home+learn+dictionary+life+personal (and
  // their data loads) up front made first paint slow in the FB webview.
  late final Set<int> _visitedTabs = {_selectedIndex};

  void _selectTab(int index) {
    setState(() {
      _selectedIndex = index;
      _visitedTabs.add(index);
    });
    minamiSelectedSection.value = index;
  }

  bool get _inAppBrowser =>
      widget.socialInAppBrowser ?? isMinamiSocialInAppBrowser;
  bool _googleLoginLoading = false;
  bool _facebookLoginLoading = false;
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
    minamiSelectedSection.value = _selectedIndex;
    final oauthError = SupabaseSocialService.oauthCallbackErrorMessage(Uri.base);
    if (oauthError != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(oauthError), duration: const Duration(seconds: 10)),
        );
      });
    }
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

        // Only an actual OAuth callback may reset navigation to Trang chủ.
        // Supabase replays signedIn/initialSession when a logged-in user
        // switches bottom tabs (new shell subscribes again); treating that
        // replay as a fresh login yanked Cuộc sống/Học tập/... back home.
        final completedOAuthCallback = _isOAuthCallback &&
            hasSession &&
            (authState.event == AuthChangeEvent.initialSession ||
                authState.event == AuthChangeEvent.signedIn);
        if (completedOAuthCallback) {
          // Always finish authentication on the learning home. In a browser
          // OAuth round-trip, the restored session arrives as initialSession;
          // treating it like signedIn prevents stale profile/deep-link routes
          // from being restored after Google sends the browser back to MINAMI.
          final navigator = Navigator.of(context);
          if (navigator.canPop()) {
            navigator.popUntil((route) => route.isFirst);
          }
          if (mounted) {
            setState(() => _selectedIndex = 0);
            minamiSelectedSection.value = 0;
          }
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

  Future<void> _continueWithOAuth(OAuthProvider provider) async {
    final locale = Localizations.localeOf(context);
    final isFacebook = provider == OAuthProvider.facebook;
    if (_googleLoginLoading || _facebookLoginLoading) return;
    if (isFacebook && !minamiFacebookLoginEnabled) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(minamiFacebookLoginComingSoonMessage),
          duration: Duration(seconds: 6),
        ),
      );
      return;
    }
    final social = SupabaseSocialService.instance;
    if (social.isLoggedIn) {
      _open(const MinamiProfilePage());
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
      if (!_socialInitializationComplete || social.client == null) {
        throw Exception('MINAMI đang chuẩn bị đăng nhập. Vui lòng thử lại sau giây lát.');
      }
      // Keep this call directly in the original tap flow; do not await any
      // setup/network work before Supabase starts the OAuth navigation.
      if (isFacebook) {
        await social.signInWithFacebook();
      } else {
        await social.signInWithGoogle();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.toString().replaceFirst('Exception: ', '')),
            duration: const Duration(seconds: 10),
            action: SnackBarAction(
              label: minamiUiCopy(locale, 'Đăng nhập Email'),
              onPressed: () => _openEmailLogin(),
            ),
          ),
        );
      }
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

  Future<void> _openEmailLogin({
    int communityTab = JapaneseSocialHub.tabFeed,
    bool startWithSignUp = false,
  }) async {
    final signedIn = await showDialog<bool>(
      context: context,
      builder: (_) => SocialAuthDialog(
        startWithSignUp: startWithSignUp,
        socialInAppBrowser: _inAppBrowser,
      ),
    );
    if (!mounted) return;
    setState(() {});
    if (signedIn == true &&
        SupabaseSocialService.instance.isLoggedIn) {
      _open(JapaneseSocialHub(initialTab: communityTab));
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

  Widget _communityHomeCard() {
    final locale = Localizations.localeOf(context);
    return Card(
      key: const Key('home-community-card'),
      elevation: 0,
      clipBehavior: Clip.antiAlias,
      color: const Color(0xFFEFF6F8),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: const BorderSide(color: Color(0xFFCFE0E8)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const MinamiLogoMark(size: 42),
                const SizedBox(width: 12),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        minamiUiCopy(locale, 'Cộng đồng MINAMI'),
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF174A63),
                        ),
                      ),
                      SizedBox(height: 3),
                      Text(
                        minamiUiCopy(locale, 'Bảng tin · Thành viên · Bạn bè — tìm bạn học và chat cùng người Việt tại Nhật'),
                        style: TextStyle(
                          fontSize: 12.5,
                          height: 1.35,
                          color: Color(0xFF4A6572),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                key: const Key('home-community-open-button'),
                onPressed: () => _open(const JapaneseSocialHub()),
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFF1E5A78),
                  foregroundColor: Colors.white,
                  minimumSize: const Size.fromHeight(50),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                icon: const Icon(Icons.groups_rounded),
                label: Text(minamiUiCopy(locale, 'Vào Cộng đồng MINAMI'),
                  style: TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    key: const Key('home-community-nearby-button'),
                    onPressed: () => _open(
                      const JapaneseSocialHub(
                        initialTab: JapaneseSocialHub.tabNearby,
                      ),
                    ),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFF963D43),
                      side: const BorderSide(color: Color(0xFF963D43)),
                      minimumSize: const Size.fromHeight(50),
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    icon: const Icon(Icons.location_on_rounded, size: 20),
                    label: Text(minamiUiCopy(locale, 'Tìm quanh đây'),
                      maxLines: 1,
                      softWrap: false,
                      style: TextStyle(fontWeight: FontWeight.w800),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    key: const Key('home-community-chat-button'),
                    onPressed: () => _open(
                      const JapaneseSocialHub(
                        initialTab: JapaneseSocialHub.tabChat,
                      ),
                    ),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFF1E5A78),
                      side: const BorderSide(color: Color(0xFF1E5A78)),
                      minimumSize: const Size.fromHeight(50),
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    icon: const Icon(Icons.chat_bubble_rounded, size: 20),
                    label: const Text(
                      'Chat',
                      maxLines: 1,
                      softWrap: false,
                      style: TextStyle(fontWeight: FontWeight.w800),
                    ),
                  ),
                ),
              ],
            ),
            if (!SupabaseSocialService.instance.isLoggedIn) ...[
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  key: const Key('home-community-google-login-button'),
                  onPressed: (_googleLoginLoading || _facebookLoginLoading || !_socialInitializationComplete) ? null : _continueWithGoogle,
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF963D43),
                    foregroundColor: Colors.white,
                    minimumSize: const Size.fromHeight(56),
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                  icon: const Icon(Icons.g_mobiledata_rounded, size: 28),
                  label: Text(
                    _googleLoginLoading ? minamiUiCopy(locale, 'Đang nối Google...') : minamiUiCopy(locale, 'Đăng nhập Google — không cần tạo tài khoản'),
                    maxLines: 1,
                    softWrap: false,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800),
                  ),
                ),
              ),
            ],
            const SizedBox(height: 8),
            Text(minamiUiCopy(locale, 'Tìm quanh đây chỉ lấy vị trí khi bạn bấm nút trong trang Cộng đồng. Chưa đăng nhập, bấm Đăng nhập Google ở trên là dùng Chat/Tìm quanh đây được ngay.'),
              style: TextStyle(fontSize: 11.5, height: 1.35, color: Color(0xFF5B737D)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _home() {
    final locale = Localizations.localeOf(context);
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
              Row(
                children: [
                  const MinamiLogoMark(size: 40),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Text(
                      'NHẬT NGỮ MINAMI',
                      style: TextStyle(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.w700, letterSpacing: 2),
                    ),
                  ),
                ],
              ),
              SizedBox(height: 14),
              Text(
                minamiUiCopy(locale, 'Học tiếng Nhật & tiếng Trung cho người Việt sống tại Nhật'),
                style: TextStyle(color: Colors.white, fontSize: heroTitleSize, height: 1.2, fontWeight: FontWeight.w800),
              ),
              SizedBox(height: 10),
              Text(
                minamiUiCopy(locale, 'JLPT N5–N1, BJT đi làm, HSK 1–9, thi thử bằng lái và hướng dẫn cuộc sống tại Nhật — miễn phí, học thử ngay không cần đăng nhập.'),
                style: TextStyle(color: Colors.white, fontSize: 13.5, height: 1.45),
              ),
              SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: () {
                    _selectTab(1);
                  },
                  style: FilledButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: const Color(0xFF762F39),
                    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
                    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(14))),
                  ),
                  icon: const Icon(Icons.school_rounded, size: 22),
                  label: Text(minamiUiCopy(locale, 'Học thử miễn phí — không cần đăng nhập'),
                    style: TextStyle(fontWeight: FontWeight.w800),
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
              if (!SupabaseSocialService.instance.isLoggedIn) ...[
                SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    key: const Key('home-google-login-button'),
                    onPressed: (_googleLoginLoading || _facebookLoginLoading || !_socialInitializationComplete) ? null : _continueWithGoogle,
                    style: FilledButton.styleFrom(
                      backgroundColor: Colors.white,
                      foregroundColor: const Color(0xFF762F39),
                      minimumSize: const Size.fromHeight(56),
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(14))),
                    ),
                    icon: const Icon(Icons.g_mobiledata_rounded, size: 28),
                    label: Text(
                      _googleLoginLoading ? minamiUiCopy(locale, 'Đang nối Google...') : (_socialInitializationComplete ? minamiUiCopy(locale, 'Đăng nhập Google — không cần tạo tài khoản') : minamiUiCopy(locale, 'Đang chuẩn bị đăng nhập...')),
                      maxLines: 1,
                      softWrap: false,
                      style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800),
                    ),
                  ),
                ),
              ],
              SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _openDictionary,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.white,
                        side: const BorderSide(color: Colors.white70),
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(14))),
                      ),
                      icon: const Icon(Icons.search_rounded, size: 18),
                      label: Text(minamiUiCopy(locale, 'Tra từ'), maxLines: 1, softWrap: false, style: TextStyle(fontWeight: FontWeight.w700)),
                    ),
                  ),
                  SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton.icon(
                      key: const Key('home-email-login-button'),
                      onPressed: SupabaseSocialService.instance.isLoggedIn ? null : () => _openEmailLogin(),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.white,
                        disabledForegroundColor: Colors.white54,
                        side: const BorderSide(color: Colors.white54),
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(14))),
                      ),
                      icon: const Icon(Icons.email_rounded, size: 18),
                      label: Text(minamiUiCopy(locale, 'Email'), maxLines: 1, softWrap: false, style: TextStyle(fontWeight: FontWeight.w600)),
                    ),
                  ),
                ],
              ),
              if (!SupabaseSocialService.instance.isLoggedIn) ...[
                SizedBox(height: 10),
                MinamiFacebookLoginButton(
                  loading: _facebookLoginLoading,
                  onDark: true,
                  onPressed: (_googleLoginLoading || _facebookLoginLoading || !_socialInitializationComplete)
                      ? null
                      : _continueWithFacebook,
                ),
              ],
              SizedBox(height: 10),
              Text(
                _inAppBrowser
                    ? minamiUiCopy(locale, 'Đang mở từ Facebook: bấm Đăng nhập Google ngay tại đây, không cần tạo tài khoản, không cần qua trình duyệt ngoài. Đăng nhập Facebook sắp mở.')
                    : minamiUiCopy(locale, 'Đăng nhập Google là dùng được ngay, không cần tạo tài khoản — kết bạn, chat và tìm bạn học gần mình. Đăng nhập Facebook sắp mở.'),
                style: TextStyle(color: Colors.white70, fontSize: 12.5, height: 1.4),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        _communityHomeCard(),
        const SizedBox(height: 20),
        Text(minamiUiCopy(locale, 'BẮT ĐẦU NHANH'), style: TextStyle(fontSize: 12, letterSpacing: 1.1, fontWeight: FontWeight.w800, color: Color(0xFF77716E))),
        const SizedBox(height: 10),
        _featureCard(
          icon: Icons.search_rounded,
          title: minamiUiCopy(locale, 'Tra từ điển Nhật – Việt'),
          subtitle: minamiUiCopy(locale, 'Kanji, từ vựng, ngữ pháp và JLPT N5–N1'),
          color: const Color(0xFF963D43),
          onTap: _openDictionary,
        ),
        _featureCard(
          icon: Icons.business_center_rounded,
          title: minamiUiCopy(locale, 'Học tiếng Nhật thương mại BJT · 30 bài'),
          subtitle: minamiUiCopy(locale, '30 bài học giao tiếp công sở, kính ngữ, nghe hiểu và đọc tài liệu'),
          color: const Color(0xFF3D5368),
          onTap: () => _open(const MinamiBjtLessonsScreen()),
        ),
        _featureCard(
          icon: Icons.sports_esports_rounded,
          title: minamiUiCopy(locale, 'Phố Kagoshima nhập vai'),
          subtitle: minamiUiCopy(locale, 'Đi dạo phố, bật mic nói tiếng Nhật với người bản xứ AI'),
          color: const Color(0xFF1E7A5A),
          onTap: () => _open(const MinamiKagoshimaRoleplayScreen()),
        ),
        _featureCard(
          icon: Icons.translate_rounded,
          title: minamiUiCopy(locale, 'Từ điển Trung – Việt'),
          subtitle: minamiUiCopy(locale, 'Tra chữ Hán, Pinyin và nghĩa tiếng Việt'),
          color: const Color(0xFF1E5A78),
          onTap: () => _open(const MinamiChineseDictionaryScreen()),
        ),
        _featureCard(
          icon: Icons.mic_rounded,
          title: minamiUiCopy(locale, 'Phiên dịch giọng nói'),
          subtitle: minamiUiCopy(locale, 'Hỗ trợ hội thoại Việt ⇄ Nhật / Trung'),
          color: const Color(0xFF76506C),
          onTap: () => _open(const MinamiVoiceTranslateScreen()),
        ),
        const SizedBox(height: 18),
        Text(minamiUiCopy(locale, 'KHÁM PHÁ MINAMI'), style: TextStyle(fontSize: 12, letterSpacing: 1.1, fontWeight: FontWeight.w800, color: Color(0xFF77716E))),
        const SizedBox(height: 10),
        _featureCard(
          icon: Icons.school_rounded,
          title: minamiUiCopy(locale, 'Tiếng Nhật JLPT & đọc hiểu'),
          subtitle: minamiUiCopy(locale, 'Từ vựng, Kanji, ngữ pháp N5–N1 và đọc hiểu theo cấp độ'),
          color: const Color(0xFF963D43),
          onTap: () {
            _selectTab(1);
          },
        ),
        const SizedBox(height: 10),
        Text(minamiUiCopy(locale, 'ĐỌC HIỂU JLPT THEO CẤP ĐỘ'),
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
        Text(minamiUiCopy(locale, 'TIẾNG TRUNG HSK THEO CẤP ĐỘ'),
            style: TextStyle(fontSize: 11, letterSpacing: 1, fontWeight: FontWeight.w800, color: Color(0xFF77716E))),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: List.generate(9, (index) {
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
          title: minamiUiCopy(locale, 'Lộ trình tiếng Trung HSK 1–9'),
          subtitle: minamiUiCopy(locale, 'Từ vựng, mẫu câu và bài luyện theo cấp độ'),
          color: const Color(0xFF1E5A78),
          onTap: () => _open(const MinamiChineseLessonsScreen()),
        ),
        _featureCard(
          icon: Icons.view_in_ar_rounded,
          title: minamiUiCopy(locale, 'MINAMI 3D Studio'),
          subtitle: minamiUiCopy(locale, 'Khám phá không gian thiết kế và mô hình 3D'),
          color: const Color(0xFF476A78),
          onTap: () => _open(const Minami3DStudioScreen()),
        ),
        _featureCard(
          icon: Icons.travel_explore_rounded,
          title: minamiUiCopy(locale, 'Cuộc sống Nhật Bản'),
          subtitle: minamiUiCopy(locale, 'SIM, Internet, nhà ở, bằng lái và thủ tục'),
          color: const Color(0xFFB56B35),
          onTap: () => _open(const _MinamiLifePage()),
        ),
        _featureCard(
          icon: Icons.directions_car_filled_rounded,
          title: minamiUiCopy(locale, 'Thi bằng lái xe Nhật Bản'),
          subtitle: minamiUiCopy(locale, '仮免・本免・原付, thi thử, ôn câu sai và tìm trường lái xe'),
          color: const Color(0xFF293D43),
          onTap: () => _open(const DrivingLicenseHomeScreen()),
        ),
      ],
    );
  }

  Widget _learning() {
    final locale = Localizations.localeOf(context);
    return ListView(
    padding: const EdgeInsets.fromLTRB(18, 12, 18, 28),
    children: [
      Text(AppLocalizations.of(context)!.learningTitle, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800)),
      const SizedBox(height: 6),
      Text(minamiUiCopy(locale, 'Chọn mục tiêu phù hợp. MINAMI sẽ tiếp tục mở rộng bài học và theo dõi tiến bộ theo kỹ năng.')),
      const SizedBox(height: 18),
      _featureCard(icon: Icons.flag_rounded, title: 'JLPT N5–N1', subtitle: 'Từ vựng, Kanji, ngữ pháp và đọc hiểu theo cấp độ', color: const Color(0xFF963D43), onTap: _openDictionary),
      const SizedBox(height: 8),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: ['N1', 'N2', 'N3'].map((level) => ActionChip(
          label: Text(minamiUiCopy(locale, 'Đọc hiểu $level')),
          onPressed: () => _open(DokkaiScreen(level: level)),
        )).toList(),
      ),
      _featureCard(icon: Icons.business_center_rounded, title: minamiUiCopy(locale, 'BJT – tiếng Nhật thương mại'), subtitle: minamiUiCopy(locale, '12 bài học thực tế: kính ngữ, email, họp, khách hàng và đàm phán'), color: const Color(0xFF3D5368), onTap: () => _open(const MinamiBjtLessonsScreen())),
      _featureCard(icon: Icons.sports_esports_rounded, title: minamiUiCopy(locale, 'Phố Kagoshima nhập vai'), subtitle: minamiUiCopy(locale, 'Game hội thoại: combini, ramen, ga tàu, shiyakusho — bật mic nói tiếng Nhật'), color: const Color(0xFF1E7A5A), onTap: () => _open(const MinamiKagoshimaRoleplayScreen())),
      _featureCard(icon: Icons.chat_rounded, title: minamiUiCopy(locale, 'Giao tiếp tiếng Nhật'), subtitle: minamiUiCopy(locale, 'Luyện tình huống thực tế tại Nhật'), color: const Color(0xFFB56B35), onTap: () => _open(const MinamiVoiceTranslateScreen())),
      _featureCard(icon: Icons.school_rounded, title: minamiUiCopy(locale, 'HSK 1–6'), subtitle: minamiUiCopy(locale, 'Lộ trình tiếng Trung theo cấp độ'), color: const Color(0xFF1E5A78), onTap: () => _open(const MinamiChineseLessonsScreen())),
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
      _featureCard(icon: Icons.record_voice_over_rounded, title: minamiUiCopy(locale, 'Từ điển Trung – Việt'), subtitle: minamiUiCopy(locale, 'Tra cứu và nghe phát âm'), color: const Color(0xFF1E5A78), onTap: () => _open(const MinamiChineseDictionaryScreen())),
      const SizedBox(height: 14),
      const AffiliateCard(program: affiliateItalki, icon: Icons.video_call_rounded, accentColor: Color(0xFF0F766E)),
    ],
  );
  }

  Widget _dictionary() {
    final locale = Localizations.localeOf(context);
    return ListView(
    padding: const EdgeInsets.fromLTRB(18, 12, 18, 28),
    children: [
      Text(AppLocalizations.of(context)!.dictionaryTitle, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800)),
      const SizedBox(height: 6),
      Text(minamiUiCopy(locale, 'Tra cứu, nghe phát âm và học qua ngữ cảnh.')),
      const SizedBox(height: 18),
      _featureCard(icon: Icons.menu_book_rounded, title: minamiUiCopy(locale, 'Từ điển Nhật – Việt'), subtitle: minamiUiCopy(locale, 'Kanji, từ vựng, ngữ pháp và JLPT'), color: const Color(0xFF963D43), onTap: _openDictionary),
      _featureCard(icon: Icons.language_rounded, title: minamiUiCopy(locale, 'Từ điển Trung – Việt'), subtitle: minamiUiCopy(locale, 'Chữ Hán, Pinyin và nghĩa tiếng Việt'), color: const Color(0xFF1E5A78), onTap: () => _open(const MinamiChineseDictionaryScreen())),
      _featureCard(icon: Icons.record_voice_over_rounded, title: minamiUiCopy(locale, 'Phiên dịch hai chiều'), subtitle: minamiUiCopy(locale, 'Việt ⇄ Nhật và Việt ⇄ Trung'), color: const Color(0xFF76506C), onTap: () => _open(const MinamiVoiceTranslateScreen())),
    ],
  );
  }

  Widget _personal() {
    final locale = Localizations.localeOf(context);
    return ListView(
    padding: const EdgeInsets.fromLTRB(18, 12, 18, 28),
    children: [
      Text(AppLocalizations.of(context)!.personalTitle, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800)),
      const SizedBox(height: 6),
      Text(minamiUiCopy(locale, 'Quản lý tài khoản, kết nối cộng đồng và theo dõi hành trình học.')),
      const SizedBox(height: 18),
      if (!SupabaseSocialService.instance.isLoggedIn) ...[
        SizedBox(
          width: double.infinity,
          child: FilledButton.icon(
            key: const Key('personal-google-login-button'),
            onPressed: (_googleLoginLoading || _facebookLoginLoading || !_socialInitializationComplete)
                ? null
                : _continueWithGoogle,
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(56),
                    padding: const EdgeInsets.symmetric(horizontal: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            icon: const Icon(Icons.g_mobiledata_rounded, size: 28),
            label: Text(
              _googleLoginLoading ? minamiUiCopy(locale, 'Đang nối Google...') : minamiUiCopy(locale, 'Đăng nhập Google — không cần tạo tài khoản'),
              maxLines: 1,
              softWrap: false,
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
          ),
        ),
        const SizedBox(height: 10),
        SizedBox(
          width: double.infinity,
          child: OutlinedButton.icon(
            key: const Key('personal-email-login-button'),
            onPressed: () => _openEmailLogin(),
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(44),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            icon: const Icon(Icons.email_rounded, size: 18),
            label: Text(minamiUiCopy(locale, 'Đăng nhập bằng Email'),
              style: TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
        ),
        const SizedBox(height: 10),
        MinamiFacebookLoginButton(
          loading: _facebookLoginLoading,
          onPressed: (_googleLoginLoading || _facebookLoginLoading || !_socialInitializationComplete)
              ? null
              : _continueWithFacebook,
        ),
        const SizedBox(height: 18),
      ],
      _featureCard(icon: Icons.account_circle_rounded, title: minamiUiCopy(locale, 'Hồ sơ học viên'), subtitle: minamiUiCopy(locale, 'Thông tin tài khoản và cá nhân'), color: const Color(0xFF963D43), onTap: () => _open(const MinamiProfilePage())),
      _featureCard(icon: Icons.groups_rounded, title: minamiUiCopy(locale, 'Cộng đồng MINAMI'), subtitle: minamiUiCopy(locale, 'Kết nối và trao đổi cùng người học'), color: const Color(0xFF1E5A78), onTap: () => _open(const JapaneseSocialHub())),
    ],
  );
  }

  @override
  Widget build(BuildContext context) {
    Widget pageAt(int index) {
      if (!_visitedTabs.contains(index)) return const SizedBox.shrink();
      return switch (index) {
        0 => _home(),
        1 => _learning(),
        2 => _dictionary(),
        3 => const _MinamiLifePage(),
        _ => _personal(),
      };
    }

    final pages = [for (var i = 0; i < 5; i++) pageAt(i)];
    final l10n = AppLocalizations.of(context)!;
    final titles = [l10n.navHome, l10n.navLearning, l10n.navDictionary, l10n.navLife, l10n.navPersonal];
    return Scaffold(
      backgroundColor: const Color(0xFFFAF8F6),
      appBar: AppBar(
        title: MinamiAppBarTitle(titles[_selectedIndex], style: const TextStyle(fontWeight: FontWeight.w800)),
        backgroundColor: const Color(0xFFFAF8F6),
        surfaceTintColor: Colors.transparent,
        actions: [
          const MinamiLanguageSwitcher(),
          IconButton(
            tooltip: l10n.searchDictionary,
            icon: const Icon(Icons.search_rounded),
            onPressed: () {
              _selectTab(2);
            },
          ),
        ],
      ),
      body: SafeArea(child: IndexedStack(index: _selectedIndex, children: pages)),

    );
  }
}

class _MinamiLifePage extends StatelessWidget {
  const _MinamiLifePage();

  @override
  Widget build(BuildContext context) {
    final locale = Localizations.localeOf(context);
    return Scaffold(
    backgroundColor: const Color(0xFFFAF8F6),
    body: ListView(
      padding: const EdgeInsets.fromLTRB(18, 12, 18, 28),
      children: [
        Text(AppLocalizations.of(context)!.lifeTitle, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800)),
        SizedBox(height: 6),
        Text(minamiUiCopy(locale, 'Hướng dẫn thực tế, dễ hiểu và có thể áp dụng ngay.')),
        SizedBox(height: 14),
        CuocSongNhatBanSection(initiallyExpanded: true),
      ],
    ),
  );
  }
}
