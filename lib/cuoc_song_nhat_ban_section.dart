import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:url_launcher/url_launcher.dart';
import 'tts_reader.dart';
import 'user_account_auth.dart';
import 'social/japanese_social_hub.dart';
import 'social/supabase_social_service.dart';
import 'features/driving_license/driving_license_screens.dart';
import 'features/affiliate/affiliate_guides.dart';
import 'services/affiliate_links.dart';
import 'services/minami_ui_copy.dart';
import 'widgets/affiliate_card.dart';
import 'widgets/life_guide_articles.dart';

class CuocSongNhatBanSection extends StatefulWidget {
  final bool initiallyExpanded;
  final UserAccountProfile? currentUser;
  final ValueChanged<UserAccountProfile?>? onUserChanged;

  const CuocSongNhatBanSection({
    super.key,
    this.initiallyExpanded = true,
    this.currentUser,
    this.onUserChanged,
  });

  @override
  State<CuocSongNhatBanSection> createState() => _CuocSongNhatBanSectionState();
}

class _BilingualReadSegment {
  final String jaText;
  final String viText;
  const _BilingualReadSegment({required this.jaText, required this.viText});
}

class _CuocSongNhatBanSectionState extends State<CuocSongNhatBanSection> {
  static const String _rakutenUrl =
      'https://px.a8.net/svt/ejp?a8mat=4B3R35+54KEB6+5W58+5YZ75';
  static const String _gasshukuUrl =
      'https://px.a8.net/svt/ejp?a8mat=45K45A+DXB04Y+2C9M+62ENL';

  final FlutterTts _flutterTts = FlutterTts();
  late bool _isExpanded;
  bool _isReadingAll = false;
  String? _activeStatusLabel;
  int _readSessionId = 0;
  UserAccountProfile? _userProfile;

  @override
  void initState() {
    super.initState();
    _isExpanded = widget.initiallyExpanded;
    _userProfile = widget.currentUser;
    _syncSocialProfile();
    _initTts();
  }

  void _syncSocialProfile() {
    final user = SupabaseSocialService.instance.currentUser;
    if (user == null) {
      _userProfile = null;
      return;
    }
    final metadata = user.userMetadata ?? <String, dynamic>{};
    _userProfile = UserAccountProfile(
      name: (metadata['full_name'] ?? metadata['name'] ?? user.email ?? 'Học viên MINAMI').toString(),
      emailOrHandle: user.email ?? user.id,
      provider: 'Supabase',
    );
  }

  @override
  void didUpdateWidget(covariant CuocSongNhatBanSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.currentUser != oldWidget.currentUser) {
      _userProfile = widget.currentUser;
    }
  }

  Future<void> _initTts() async {
    try {
      await _flutterTts.awaitSpeakCompletion(true);
      await _flutterTts.setSpeechRate(0.46);
      await _flutterTts.setPitch(1.0);
    } catch (_) {}
  }

  @override
  void dispose() {
    _readSessionId++;
    _flutterTts.stop();
    TtsReader.stop();
    super.dispose();
  }

  Future<void> _stopSpeaking({bool resetUi = true}) async {
    _readSessionId++;
    await TtsReader.stop();
    try {
      await _flutterTts.stop();
    } catch (_) {}
    if (resetUi && mounted) {
      setState(() {
        _isReadingAll = false;
        _activeStatusLabel = null;
      });
    }
  }

  Future<void> _speakSingle({
    required String text,
    required String langCode,
    required String statusLabel,
  }) async {
    final cleaned = text.trim();
    if (cleaned.isEmpty) return;
    await _stopSpeaking(resetUi: false);
    final int session = ++_readSessionId;
    if (mounted) {
      setState(() {
        _isReadingAll = false;
        _activeStatusLabel = statusLabel;
      });
    }
    try {
      await _flutterTts.setLanguage(langCode);
      await _flutterTts.speak(cleaned);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              kIsWeb
                  ? minamiTrf('Trình duyệt chưa hỗ trợ giọng đọc trực tiếp cho {lang}: {text}', {'lang': langCode, 'text': cleaned})
                  : minamiTrf('Không thể phát âm thanh ({lang}). Hãy kiểm tra gói giọng đọc trên thiết bị.', {'lang': langCode}),
            ),
          ),
        );
      }
    } finally {
      if (mounted && _readSessionId == session) {
        setState(() {
          _activeStatusLabel = null;
        });
      }
    }
  }

  Future<void> _readFullArticle({
    required String cardTitle,
    required List<_BilingualReadSegment> segments,
  }) async {
    if (_isReadingAll) {
      await _stopSpeaking(resetUi: true);
      return;
    }
    await _stopSpeaking(resetUi: false);
    final int session = ++_readSessionId;
    if (mounted) {
      setState(() {
        _isReadingAll = true;
        _activeStatusLabel = minamiTrf('Đang đọc toàn bộ: {title}', {'title': cardTitle});
      });
    }

    try {
      for (int i = 0; i < segments.length; i++) {
        if (!mounted || _readSessionId != session) break;
        final seg = segments[i];

        if (seg.jaText.trim().isNotEmpty) {
          if (mounted && _readSessionId == session) {
            setState(() {
              _activeStatusLabel = minamiTrf(
                  '[{title} • {current}/{total}] Đọc tiếng Nhật (ja-JP): {text}',
                  {'title': cardTitle, 'current': i + 1, 'total': segments.length, 'text': seg.jaText});
            });
          }
          await _flutterTts.setLanguage('ja-JP');
          await _flutterTts.speak(seg.jaText.trim());
        }

        if (!mounted || _readSessionId != session) break;

        if (seg.viText.trim().isNotEmpty) {
          if (mounted && _readSessionId == session) {
            setState(() {
              _activeStatusLabel = minamiTrf(
                  '[{title} • {current}/{total}] Đọc tiếng Việt (vi-VN): {text}',
                  {'title': cardTitle, 'current': i + 1, 'total': segments.length, 'text': seg.viText});
            });
          }
          await _flutterTts.setLanguage('vi-VN');
          await _flutterTts.speak(seg.viText.trim());
        }
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              minamiTr('Không thể đọc toàn bộ bằng TTS trên môi trường này. Hãy kiểm tra cài đặt giọng đọc ja-JP / vi-VN.'),
            ),
          ),
        );
      }
    } finally {
      if (mounted && _readSessionId == session) {
        setState(() {
          _isReadingAll = false;
          _activeStatusLabel = null;
        });
      }
    }
  }

  Future<void> _openExternalUrl(BuildContext context, String rawUrl) async {
    final uri = Uri.parse(rawUrl);
    try {
      final ok = await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
        webOnlyWindowName: '_blank',
      );
      if (!ok && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(minamiTrf('Link đăng ký: {url}', {'url': rawUrl}))),
        );
      }
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(minamiTrf('Link đăng ký: {url}', {'url': rawUrl}))),
        );
      }
    }
  }

  Widget _buildIllustrationCard({
    required String assetPath,
    required IconData icon,
    required String heading,
    required String summary,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(10),
        gradient: const LinearGradient(
          colors: [Color(0xFFFEE2E2), Color(0xFFFFF1F2)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        border: Border.all(color: const Color(0xFFFECACA)),
      ),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: SizedBox(
              width: 72,
              height: 72,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Image.asset(
                    assetPath,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) =>
                        Container(color: const Color(0xFFFECACA)),
                  ),
                  Container(
                    color: const Color(0xFFDC2626).withValues(alpha: 0.14),
                    alignment: Alignment.center,
                    child: Icon(icon, color: const Color(0xFFB91C1C), size: 32),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  heading,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF7F1D1D),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  summary,
                  style: const TextStyle(
                    fontSize: 12.5,
                    color: Color(0xFF991B1B),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBilingualBlock({
    required String sectionTitle,
    required List<_BilingualReadSegment> items,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 12),
        Text(
          sectionTitle,
          style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 6),
        ...items.map(
          (item) => Container(
            width: double.infinity,
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: const Color(0xFFFAFAFA),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: const Color(0xFFE5E7EB)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.jaText,
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF111827),
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  item.viText,
                  style: const TextStyle(
                    fontSize: 13,
                    height: 1.4,
                    color: Color(0xFF4B5563),
                  ),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                        foregroundColor: const Color(0xFFDC2626),
                      ),
                      onPressed: () => _speakSingle(
                        text: item.jaText,
                        langCode: 'ja-JP',
                        statusLabel: minamiTrf('Đọc tiếng Nhật: {text}', {'text': item.jaText}),
                      ),
                      icon: const Icon(Icons.volume_up, size: 15),
                      label: Text(minamiTr('Đọc Nhật'),
                          style: const TextStyle(fontSize: 12)),
                    ),
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                        foregroundColor: const Color(0xFF1D4ED8),
                      ),
                      onPressed: () => _speakSingle(
                        text: item.viText,
                        langCode: 'vi-VN',
                        statusLabel: minamiTrf('Đọc tiếng Việt: {text}', {'text': item.viText}),
                      ),
                      icon: const Icon(Icons.record_voice_over, size: 15),
                      label: Text(minamiTr('Đọc Việt'),
                          style: const TextStyle(fontSize: 12)),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildGuideCard({
    required BuildContext context,
    required IconData badgeIcon,
    required String assetPath,
    required String illustrationHeading,
    required String illustrationSummary,
    required String title,
    required String subtitle,
    String? buttonLabel,
    String? url,
    required List<_BilingualReadSegment> prepItems,
    required List<_BilingualReadSegment> stepItems,
    required List<_BilingualReadSegment> tipItems,
  }) {
    final allSegments = <_BilingualReadSegment>[
      _BilingualReadSegment(jaText: title, viText: subtitle),
      ...prepItems,
      ...stepItems,
      ...tipItems,
    ];

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFF3D5D5)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CircleAvatar(
                radius: 22,
                backgroundColor: const Color(0xFFFEE2E2),
                child:
                    Icon(badgeIcon, color: const Color(0xFFDC2626), size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                          fontSize: 16.5, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      subtitle,
                      style: const TextStyle(
                          fontSize: 13.5, color: Color(0xFF374151)),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _buildIllustrationCard(
            assetPath: assetPath,
            icon: badgeIcon,
            heading: illustrationHeading,
            summary: illustrationSummary,
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFFB91C1C),
                  foregroundColor: Colors.white,
                ),
                onPressed: () => _readFullArticle(
                  cardTitle: title,
                  segments: allSegments,
                ),
                icon: Icon(
                  _isReadingAll ? Icons.stop_circle : Icons.play_circle_fill,
                  size: 18,
                ),
                label: Text(
                  _isReadingAll
                      ? minamiTr('Dừng đọc toàn bộ')
                      : minamiTr('Đọc toàn bộ (Nhật + Việt)'),
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
              if (_activeStatusLabel != null)
                OutlinedButton.icon(
                  onPressed: () => _stopSpeaking(resetUi: true),
                  icon: const Icon(Icons.stop, size: 16),
                  label: Text(minamiTr('Tắt âm thanh')),
                ),
            ],
          ),
          if (_activeStatusLabel != null) ...[
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: const Color(0xFFFEF2F2),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                _activeStatusLabel!,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF991B1B),
                ),
              ),
            ),
          ],
          if (buttonLabel != null && url != null) ...[
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFFDC2626),
                  foregroundColor: Colors.white,
                  padding:
                      const EdgeInsets.symmetric(vertical: 12, horizontal: 14),
                ),
                onPressed: () => _openExternalUrl(context, url),
                icon: const Icon(Icons.open_in_new, size: 18),
                label: Text(
                  buttonLabel,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
            ),
          ],
          _buildBilingualBlock(
            sectionTitle: minamiTr('1. Chuẩn bị & nhận diện nhanh'),
            items: prepItems,
          ),
          _buildBilingualBlock(
            sectionTitle: minamiTr('2. Các bước thực hiện chi tiết'),
            items: stepItems,
          ),
          _buildBilingualBlock(
            sectionTitle: minamiTr('3. Nội quy / từ khóa & lưu ý quan trọng'),
            items: tipItems,
          ),
        ],
      ),
    );
  }

  Widget _buildLifeTopicCard({
    required BuildContext context,
    required String assetPath,
    required IconData icon,
    required String eyebrow,
    required String title,
    required String summary,
    required String buttonLabel,
    required String url,
    VoidCallback? onPressedOverride,
  }) {
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE5E7EB)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0D111827),
            blurRadius: 12,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            height: 132,
            width: double.infinity,
            child: Stack(
              fit: StackFit.expand,
              children: [
                Image.asset(
                  assetPath,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => Container(
                    color: const Color(0xFFEFF6FF),
                    child: Icon(icon, size: 48, color: const Color(0xFF1D4ED8)),
                  ),
                ),
                Positioned(
                  left: 10,
                  top: 10,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.94),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      eyebrow,
                      style: const TextStyle(
                        color: Color(0xFF1E3A8A),
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 13, 14, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF111827),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  summary,
                  style: const TextStyle(
                    fontSize: 12.5,
                    height: 1.45,
                    color: Color(0xFF4B5563),
                  ),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: onPressedOverride ?? () => _openExternalUrl(context, url),
                    icon: const Icon(Icons.arrow_outward_rounded, size: 17),
                    label: Text(buttonLabel),
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFF1D4ED8),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDrivingEntryCard({
    required BuildContext context,
    required IconData icon,
    required String eyebrow,
    required String title,
    required String summary,
    required String buttonLabel,
    required VoidCallback onPressed,
    required List<Color> colors,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: colors,
        ),
        boxShadow: [
          BoxShadow(
            color: colors.first.withValues(alpha: 0.16),
            blurRadius: 14,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: Colors.white, size: 25),
              const SizedBox(width: 9),
              Expanded(
                child: Text(
                  eyebrow,
                  style: const TextStyle(
                    color: Colors.white70,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.5,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            title,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 20,
              height: 1.2,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 7),
          Text(
            summary,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 13,
              height: 1.45,
            ),
          ),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: onPressed,
              icon: const Icon(Icons.arrow_forward_rounded, size: 18),
              label: Text(
                buttonLabel,
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
              style: FilledButton.styleFrom(
                backgroundColor: Colors.white,
                foregroundColor: colors.first,
                padding: const EdgeInsets.symmetric(vertical: 13),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _openAccountDialog() async {
    await showDialog<bool>(
      context: context,
      builder: (_) => const SocialAuthDialog(),
    );
    if (!mounted) return;
    setState(_syncSocialProfile);
    widget.onUserChanged?.call(_userProfile);
  }

  Future<void> _logoutAccount() async {
    try {
      await SupabaseSocialService.instance.signOut();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(minamiTrf('Đăng xuất chưa thành công: {error}', {'error': e}))),
      );
    }
    if (mounted) {
      setState(() => _userProfile = null);
      widget.onUserChanged?.call(null);
    }
  }

  Widget _buildLifeSupportActionsBar(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFFFFBFB),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFF3D5D5)),
      ),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          OutlinedButton.icon(
            onPressed: _openAccountDialog,
            icon: const Icon(Icons.account_circle, size: 18),
            label: Text(
              _userProfile == null
                  ? minamiTr('Tài khoản')
                  : minamiTrf('Tài khoản: {name}', {'name': _userProfile!.name}),
            ),
          ),
          if (_userProfile != null)
            TextButton.icon(
              onPressed: _logoutAccount,
              icon: const Icon(Icons.logout, size: 16),
              label: Text(minamiTr('Đăng xuất')),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    Localizations.localeOf(context); // rebuild immediately on language switch
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (_isExpanded) ...[
          Container(
            width: double.infinity,
            margin: const EdgeInsets.only(bottom: 14),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFFFFF7ED),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFF3D5B5)),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.info_outline_rounded, color: Color(0xFF9A3412), size: 20),
                SizedBox(width: 9),
                Expanded(
                  child: Text(
                    minamiTr('Một số bài hướng dẫn có chứa liên kết tiếp thị liên kết (affiliate). MINAMI có thể nhận hoa hồng nếu bạn đăng ký qua liên kết, không làm tăng chi phí của bạn. Hãy tự kiểm tra điều kiện và giá mới nhất trên trang nhà cung cấp.'),
                    style: const TextStyle(fontSize: 12.5, height: 1.45, color: Color(0xFF7C2D12)),
                  ),
                ),
              ],
            ),
          ),
          _buildLifeSupportActionsBar(context),
          _buildDrivingEntryCard(
            context: context,
            icon: Icons.quiz_rounded,
            eyebrow: minamiTr('THI THỬ • 仮免 / 本免 / 原付'),
            title: minamiTr('Thi thử bằng lái xe tại Nhật'),
            summary: minamiTr(
                'Chọn hạng bằng, luyện câu hỏi tiếng Việt kèm thuật ngữ Nhật, xem kết quả và lưu tiến độ ôn tập.'),
            buttonLabel: minamiTr('Vào khu vực thi thử'),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => const DrivingLicenseHomeScreen(),
              ),
            ),
            colors: const [Color(0xFF963D43), Color(0xFF5C2934)],
          ),
          const SizedBox(height: 12),
          _buildDrivingEntryCard(
            context: context,
            icon: Icons.location_on_rounded,
            eyebrow: 'GPS • 通学 / 合宿免許',
            title: minamiTr('Tìm trường lái xe gần bạn'),
            summary: minamiTr(
                'Bật vị trí để gợi ý trường phù hợp hoặc tự chọn tỉnh/thành. Xem lựa chọn học đi về và học nội trú.'),
            buttonLabel: minamiTr('Tìm trường phù hợp'),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => const A8DrivingSchoolGuideScreen(),
              ),
            ),
            colors: const [Color(0xFF1D4ED8), Color(0xFF172554)],
          ),
          const SizedBox(height: 4),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(16, 18, 16, 16),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              gradient: const LinearGradient(
                colors: [Color(0xFF172554), Color(0xFF1D4ED8)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '暮らしをもっと便利に',
                  style: TextStyle(
                    color: Color(0xFFBFDBFE),
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.5,
                  ),
                ),
                SizedBox(height: 6),
                Text(
                  minamiTr('Cuộc sống Nhật Bản'),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                SizedBox(height: 6),
                Text(
                  minamiTr('Chọn tiện ích bạn đang cần — hướng dẫn ngắn gọn, dễ xem trên điện thoại.'),
                  style: const TextStyle(
                    color: Color(0xFFE0E7FF),
                    fontSize: 13,
                    height: 1.45,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          LayoutBuilder(
            builder: (context, constraints) {
              final cardWidth = constraints.maxWidth >= 680
                  ? (constraints.maxWidth - 12) / 2
                  : constraints.maxWidth;
              return Wrap(
                spacing: 12,
                runSpacing: 12,
                children: [
                  SizedBox(
                    width: cardWidth,
                    child: _buildLifeTopicCard(
                      context: context,
                      assetPath: 'assets/life/rakuten_sim_jp.png',
                      icon: Icons.sim_card_rounded,
                      eyebrow: 'SIM / eSIM',
                      title: minamiTr('Chọn SIM tại Nhật'),
                      summary: minamiTr(
                          'Tìm hiểu SIM vật lý, eSIM, đăng ký số mới và chuyển mạng giữ số MNP.'),
                      buttonLabel: minamiTr('Xem gói SIM'),
                      url: _rakutenUrl,
                      onPressedOverride: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const RakutenSimGuideScreen())),
                    ),
                  ),
                  SizedBox(
                    width: cardWidth,
                    child: _buildLifeTopicCard(
                      context: context,
                      assetPath: 'assets/life/driving_license_jp.png',
                      icon: Icons.directions_car_filled_rounded,
                      eyebrow: minamiTr('合宿免許 • HỌC LÁI XE'),
                      title: minamiTr('Tìm khóa học lái xe'),
                      summary: minamiTr(
                          'Khám phá hình thức học tập trung, chọn trường, thời gian và nơi học phù hợp.'),
                      buttonLabel: minamiTr('Tìm khóa học'),
                      url: _gasshukuUrl,
                      onPressedOverride: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const A8DrivingSchoolGuideScreen())),
                    ),
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: 18),
          const LifeGuideArticleList(),
          const MercariGuideSection(),
          const SizedBox(height: 10),
          Text(
            minamiTr('Dịch vụ hỗ trợ đời sống tại Nhật'),
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900),
          ),
          const SizedBox(height: 4),
          Text(
            minamiTr('SIM, internet, nhà ở và thu gom đồ cũ khi chuyển nhà — chọn dịch vụ phù hợp với nơi ở và nhu cầu của bạn.'),
            style: const TextStyle(fontSize: 12.5, height: 1.45, color: Color(0xFF625B57)),
          ),
          const SizedBox(height: 14),
          const Text('Mới sang Nhật: chọn SIM không cần thẻ tín dụng', style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w900, height: 1.35)),
          const SizedBox(height: 4),
          const Text('Người mới sang thường chưa có thẻ tín dụng Nhật. Hãy so sánh: SIM trả tại combini nếu chưa có thẻ, eSIM nếu điện thoại hỗ trợ và cần mạng ngay, hoặc SIM nhà mạng lớn khi đã có giấy tờ và phương thức thanh toán. Luôn kiểm tra thẻ cư trú, địa chỉ nhận SIM và máy có bị khóa mạng hay không.', style: TextStyle(fontSize: 12.5, height: 1.55, color: Color(0xFF4B5563))),
          const SizedBox(height: 8),
          const AffiliateCard(
            program: affiliateRakutenMobile,
            icon: Icons.sim_card_rounded,
            accentColor: Color(0xFF1D4ED8),
          ),
          const AffiliateCard(
            program: affiliateSokumoba,
            icon: Icons.storefront_rounded,
            accentColor: Color(0xFF0F766E),
          ),
          const AffiliateCard(
            program: affiliateCrossEsim,
            icon: Icons.phone_iphone_rounded,
            accentColor: Color(0xFF76506C),
          ),
          const SizedBox(height: 6),
          const Text('Internet nhà khi thuê nhà tại Nhật', style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w900, height: 1.35)),
          const SizedBox(height: 4),
          const Text('Nhà thuê dài hạn thường hợp cáp quang cố định; ở ngắn hạn hoặc không muốn chờ thi công thì WiFi cắm điện tiện hơn. Trước khi đăng ký, kiểm tra tòa nhà có đường truyền không, phí lắp đặt, thời hạn hợp đồng và phí hủy sớm.', style: TextStyle(fontSize: 12.5, height: 1.55, color: Color(0xFF4B5563))),
          const SizedBox(height: 8),
          const AffiliateCard(
            program: affiliateAuHikari,
            icon: Icons.wifi_rounded,
            accentColor: Color(0xFF0F766E),
          ),
          const AffiliateCard(
            program: affiliateSoftBankAir,
            icon: Icons.router_rounded,
            accentColor: Color(0xFF334155),
          ),
          const SizedBox(height: 6),
          const Text('Tìm nhà / share house cho người nước ngoài', style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w900, height: 1.35)),
          const SizedBox(height: 4),
          const Text('Share house giúp giảm tiền đầu vào (đặt cọc, lễ kim) và có sẵn đồ dùng chung, phù hợp giai đoạn mới sang. Hãy xem kỹ vị trí đi làm/đi học, tiền nhà gồm điện nước wifi chưa, quy định khách thăm và thời hạn ở tối thiểu.', style: TextStyle(fontSize: 12.5, height: 1.55, color: Color(0xFF4B5563))),
          const SizedBox(height: 8),
          const AffiliateCard(
            program: affiliateXrossHouse,
            icon: Icons.home_rounded,
            accentColor: Color(0xFF963D43),
          ),
          const AffiliateCard(
            program: affiliateOakhouse,
            icon: Icons.house_rounded,
            accentColor: Color(0xFFB56B35),
          ),
          const SizedBox(height: 6),
          const Text('Thu gom đồ cũ khi chuyển nhà', style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w900, height: 1.35)),
          const SizedBox(height: 4),
          const Text('Tủ lạnh, máy giặt, sofa cồng kềnh không bỏ rác thường được. Hãy yêu cầu báo giá thu gom, hỏi rõ phí theo món, lịch đến lấy và có cần tháo/dọn ra cửa hay không để tránh phát sinh.', style: TextStyle(fontSize: 12.5, height: 1.55, color: Color(0xFF4B5563))),
          const SizedBox(height: 8),
          const AffiliateCard(
            program: affiliatePoimitsu,
            icon: Icons.local_shipping_rounded,
            accentColor: Color(0xFF9A3412),
          ),
        ],
      ],
    );
  }
}
