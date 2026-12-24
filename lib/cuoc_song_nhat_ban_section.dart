import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:url_launcher/url_launcher.dart';
import 'tts_reader.dart';
import 'user_account_auth.dart';
import 'social/japanese_social_hub.dart';
import 'social/supabase_social_service.dart';
import 'life_article_cms.dart';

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
  static const String _adminFacebookUrl =
      'https://www.facebook.com/Vuhoangongnam/?locale=vi_VN';
  static const String _gasshukuUrl =
      'https://px.a8.net/svt/ejp?a8mat=45K45A+DXB04Y+2C9M+62ENL';

  final FlutterTts _flutterTts = FlutterTts();
  late bool _isExpanded;
  bool _isReadingAll = false;
  String? _activeStatusLabel;
  int _readSessionId = 0;
  UserAccountProfile? _userProfile;
  bool _isLifeAdmin = false;

  @override
  void initState() {
    super.initState();
    _isExpanded = widget.initiallyExpanded;
    _userProfile = widget.currentUser;
    _syncSocialProfile();
    _checkLifeAdmin();
    _initTts();
  }

  Future<void> _checkLifeAdmin() async {
    final client = SupabaseSocialService.instance.client;
    final user = client?.auth.currentUser;
    if (client == null || user == null) return;
    try {
      final grant = await client
          .from('life_article_admins')
          .select('user_id')
          .eq('user_id', user.id)
          .maybeSingle();
      if (mounted) setState(() => _isLifeAdmin = grant != null);
    } catch (_) {
      if (mounted) setState(() => _isLifeAdmin = false);
    }
  }

  void _openLifeArticleAdmin() {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const LifeArticleAdminScreen()),
    );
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
                  ? 'Trình duyệt chưa hỗ trợ giọng đọc trực tiếp cho $langCode: $cleaned'
                  : 'Không thể phát âm thanh ($langCode). Hãy kiểm tra gói giọng đọc trên thiết bị.',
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
        _activeStatusLabel = 'Đang đọc toàn bộ: $cardTitle';
      });
    }

    try {
      for (int i = 0; i < segments.length; i++) {
        if (!mounted || _readSessionId != session) break;
        final seg = segments[i];

        if (seg.jaText.trim().isNotEmpty) {
          if (mounted && _readSessionId == session) {
            setState(() {
              _activeStatusLabel =
                  '[$cardTitle • ${i + 1}/${segments.length}] Đọc tiếng Nhật (ja-JP): ${seg.jaText}';
            });
          }
          await _flutterTts.setLanguage('ja-JP');
          await _flutterTts.speak(seg.jaText.trim());
        }

        if (!mounted || _readSessionId != session) break;

        if (seg.viText.trim().isNotEmpty) {
          if (mounted && _readSessionId == session) {
            setState(() {
              _activeStatusLabel =
                  '[$cardTitle • ${i + 1}/${segments.length}] Đọc tiếng Việt (vi-VN): ${seg.viText}';
            });
          }
          await _flutterTts.setLanguage('vi-VN');
          await _flutterTts.speak(seg.viText.trim());
        }
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Không thể đọc toàn bộ bằng TTS trên môi trường này. Hãy kiểm tra cài đặt giọng đọc ja-JP / vi-VN.',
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
          SnackBar(content: Text('Link đăng ký: $rawUrl')),
        );
      }
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Link đăng ký: $rawUrl')),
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
                        statusLabel: 'Đọc tiếng Nhật: ${item.jaText}',
                      ),
                      icon: const Icon(Icons.volume_up, size: 15),
                      label: const Text('Đọc Nhật',
                          style: TextStyle(fontSize: 12)),
                    ),
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                        foregroundColor: const Color(0xFF1D4ED8),
                      ),
                      onPressed: () => _speakSingle(
                        text: item.viText,
                        langCode: 'vi-VN',
                        statusLabel: 'Đọc tiếng Việt: ${item.viText}',
                      ),
                      icon: const Icon(Icons.record_voice_over, size: 15),
                      label: const Text('Đọc Việt',
                          style: TextStyle(fontSize: 12)),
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
                      ? 'Dừng đọc toàn bộ'
                      : 'Đọc toàn bộ (Nhật + Việt)',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
              if (_activeStatusLabel != null)
                OutlinedButton.icon(
                  onPressed: () => _stopSpeaking(resetUi: true),
                  icon: const Icon(Icons.stop, size: 16),
                  label: const Text('Tắt âm thanh'),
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
            sectionTitle: '1. Chuẩn bị & nhận diện nhanh',
            items: prepItems,
          ),
          _buildBilingualBlock(
            sectionTitle: '2. Các bước thực hiện chi tiết',
            items: stepItems,
          ),
          _buildBilingualBlock(
            sectionTitle: '3. Nội quy / từ khóa & lưu ý quan trọng',
            items: tipItems,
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
    _checkLifeAdmin();
    widget.onUserChanged?.call(_userProfile);
  }

  Future<void> _logoutAccount() async {
    try {
      await SupabaseSocialService.instance.signOut();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Đăng xuất chưa thành công: $e')),
      );
    }
    if (mounted) {
      setState(() {
        _userProfile = null;
        _isLifeAdmin = false;
      });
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
                  ? 'Tài khoản'
                  : 'Tài khoản: ${_userProfile!.name}',
            ),
          ),
          if (_userProfile != null)
            TextButton.icon(
              onPressed: _logoutAccount,
              icon: const Icon(Icons.logout, size: 16),
              label: const Text('Đăng xuất'),
            ),
          OutlinedButton.icon(
            onPressed: () => _openExternalUrl(context, _adminFacebookUrl),
            icon: const Icon(Icons.support_agent, size: 18),
            label: const Text('Liên hệ với Admin'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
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
            child: const Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.info_outline_rounded, color: Color(0xFF9A3412), size: 20),
                SizedBox(width: 9),
                Expanded(
                  child: Text(
                    'Một số bài hướng dẫn có chứa liên kết tiếp thị liên kết (affiliate). MINAMI có thể nhận hoa hồng nếu bạn đăng ký qua liên kết, không làm tăng chi phí của bạn. Hãy tự kiểm tra điều kiện và giá mới nhất trên trang nhà cung cấp.',
                    style: TextStyle(fontSize: 12.5, height: 1.45, color: Color(0xFF7C2D12)),
                  ),
                ),
              ],
            ),
          ),
          _buildLifeSupportActionsBar(context),
          if (_isLifeAdmin) ...[
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: _openLifeArticleAdmin,
                icon: const Icon(Icons.admin_panel_settings),
                label: const Text('Quản trị bài viết MINAMI'),
              ),
            ),
            const SizedBox(height: 12),
          ],
          const PublishedLifeArticles(),
          _buildGuideCard(
            context: context,
            badgeIcon: Icons.support_agent,
            assetPath: 'assets/life/sim_housing_vocab_jp.png',
            illustrationHeading: 'Hỏi đáp trực tiếp Admin • Vũ Hoàng Ông Nam',
            illustrationSummary:
                'Chưa rõ thủ tục SIM, nhà ở, bằng lái hay cách dùng app? Nhắn tin hỏi trực tiếp',
            title: 'Nhắn tin hỏi trực tiếp Admin (Vũ Hoàng Ông Nam)',
            subtitle:
                'Nếu trong quá trình đăng ký SIM, thuê nhà, học lái xe hoặc sử dụng từ điển có chỗ chưa hiểu, bấm nút bên dưới để mở trang cá nhân Facebook và nhắn tin hỏi trực tiếp.',
            buttonLabel: 'Nhắn tin hỏi Admin trên Facebook ngay',
            url: _adminFacebookUrl,
            prepItems: const [
              _BilingualReadSegment(
                jaText: 'わからない点があれば、いつでも管理者に質問してください',
                viText:
                    'Chuẩn bị câu hỏi cụ thể hoặc ảnh chụp màn hình chỗ bạn đang vướng mắc để trao đổi nhanh.',
              ),
            ],
            stepItems: const [
              _BilingualReadSegment(
                jaText: '公式ページを開いて、メッセージを送信してください',
                viText:
                    'Nhấn nút mở trang cá nhân Facebook của Admin rồi gửi tin nhắn nêu rõ mục bạn cần hỗ trợ.',
              ),
            ],
            tipItems: const [
              _BilingualReadSegment(
                jaText: '最新の手順や条件は必要に応じて直接ご確認ください',
                viText:
                    'Lưu ý: thông tin chi tiết về hồ sơ, gói cước hoặc lịch khóa học có thể thay đổi theo thời điểm.',
              ),
            ],
          ),
          _buildGuideCard(
            context: context,
            badgeIcon: Icons.home_work,
            assetPath: 'assets/life/sim_housing_vocab_jp.png',
            illustrationHeading: 'Minh họa thủ tục SIM & nhà ở Nhật Bản',
            illustrationSummary:
                '新規契約 • MNP/のりかえ • 本人確認書類 • 賃貸契約 • 敷金/礼金 • 転入/転居届',
            title: 'Từ vựng thủ tục đăng ký SIM & nhà ở tại Nhật',
            subtitle:
                'Tổng hợp thuật ngữ tiếng Nhật thường gặp khi đăng ký SIM điện thoại, thuê nhà và khai báo chuyển địa chỉ.',
            prepItems: const [
              _BilingualReadSegment(
                jaText: '新規契約（しんきけいやく）と MNP・のりかえ',
                viText:
                    'Đăng ký hợp đồng số mới và chuyển mạng giữ số điện thoại cũ.',
              ),
              _BilingualReadSegment(
                jaText: '本人確認書類（在留カード・運転免許証）',
                viText:
                    'Giấy tờ xác thực danh tính còn hạn và khớp địa chỉ hiện tại.',
              ),
              _BilingualReadSegment(
                jaText: 'プラン変更（ぷらんへんこう）と 解約（かいやく）',
                viText:
                    'Đổi gói cước dịch vụ và hủy hợp đồng khi không còn nhu cầu.',
              ),
            ],
            stepItems: const [
              _BilingualReadSegment(
                jaText: '賃貸契約（ちんたいけいやく）と 入居審査（にゅうきょしんさ）',
                viText:
                    'Hợp đồng thuê nhà ở và bước xét duyệt hồ sơ đăng ký vào ở.',
              ),
              _BilingualReadSegment(
                jaText: '敷金（しききん）と 礼金（れいきん）',
                viText:
                    'Tiền đặt cọc và tiền cảm ơn chủ nhà khi thuê nhà tại Nhật.',
              ),
              _BilingualReadSegment(
                jaText: '転入届（てんにゅうとどけ）・転居届（てんきょとどけ）',
                viText:
                    'Khai báo chuyển đến hoặc chuyển địa chỉ khi đổi nơi ở.',
              ),
            ],
            tipItems: const [
              _BilingualReadSegment(
                jaText: '住所と氏名は本人確認書類と一致させてください',
                viText:
                    'Họ tên và địa chỉ trên hồ sơ phải khớp giấy tờ tùy thân; kiểm tra kỹ phí ban đầu và điều khoản trước khi ký.',
              ),
            ],
          ),
          _buildGuideCard(
            context: context,
            badgeIcon: Icons.traffic,
            assetPath: 'assets/life/traffic_signs_jp.png',
            illustrationHeading: 'Minh họa biển báo & giao thông Nhật Bản',
            illustrationSummary:
                '止まれ (Dừng hẳn) • 徐行 (Đi chậm) • 一方通行 • 踏切 • 駐車禁止',
            title: 'Từ vựng biển báo & thuật ngữ giao thông Nhật Bản',
            subtitle:
                'Tổng hợp biển báo và cụm từ giao thông thường gặp khi học lý thuyết, thực hành lái xe và đi lại tại Nhật.',
            prepItems: const [
              _BilingualReadSegment(
                jaText: '止まれ（とまれ）・一時停止（いちじていし）',
                viText:
                    'Dừng lại / dừng tạm thời — dừng hẳn xe hoàn toàn trước vạch dừng.',
              ),
              _BilingualReadSegment(
                jaText: '徐行（じょこう）・通行止め（つうこうどめ）',
                viText:
                    'Đi chậm an toàn và cấm lưu thông qua đoạn đường đóng/cấm.',
              ),
            ],
            stepItems: const [
              _BilingualReadSegment(
                jaText: '一方通行（いっぽうつうこう）・駐車禁止（ちゅうしゃきんし）',
                viText: 'Đường một chiều và khu vực cấm đỗ xe theo biển báo.',
              ),
              _BilingualReadSegment(
                jaText: '踏切（ふみきり）・優先道路（ゆうせんどうろ）',
                viText:
                    'Đường ngang đường sắt phải dừng quan sát kỹ và đường ưu tiên.',
              ),
            ],
            tipItems: const [
              _BilingualReadSegment(
                jaText: '安全確認を徹底し、飲酒運転やながら運転は厳禁です',
                viText:
                    'Luôn tuân thủ biển báo, quan sát điểm mù và tuyệt đối không lái xe khi có rượu bia hoặc dùng điện thoại.',
              ),
            ],
          ),
          _buildGuideCard(
            context: context,
            badgeIcon: Icons.directions_car,
            assetPath: 'assets/life/driving_license_jp.png',
            illustrationHeading: 'Minh họa học & thi bằng lái 合宿免許',
            illustrationSummary:
                'Giai đoạn 1 (第1段階) • 仮免許 • Giai đoạn 2 (第2段階) • 本免許 / 運転免許証',
            title: 'Lộ trình học & thi bằng lái xe 合宿免許 tại Nhật',
            subtitle:
                'Bài hướng dẫn dành cho người Việt muốn học bằng lái theo hình thức 合宿免許: hiểu cách học tập trung, chuẩn bị giấy tờ, chọn trường, dự trù chi phí và các bước từ 仮免許 đến bằng chính thức.',
            buttonLabel: 'Mở trang đăng ký 合宿免許 ngay',
            url: _gasshukuUrl,
            prepItems: const [
              _BilingualReadSegment(
                jaText: '合宿免許とは？短期間で教習所に通い、宿泊しながら免許取得を目指すプランです。',
                viText: '合宿免許 là hình thức học lái xe tập trung: học viên ở tại hoặc gần trường dạy lái, học lý thuyết và thực hành theo lịch dày trong một khoảng thời gian liên tục. Đây là lựa chọn đáng cân nhắc nếu bạn có thể nghỉ làm/nghỉ học trong thời gian khóa học.',
              ),
              _BilingualReadSegment(
                jaText: '申込み前に在留カード・本人確認書類・住所・滞在可能期間を確認しましょう。',
                viText: 'Trước khi đăng ký, hãy kiểm tra tư cách lưu trú, giấy tờ tùy thân, địa chỉ hiện tại và khoảng thời gian bạn có thể ở lại địa điểm học.',
              ),
              _BilingualReadSegment(
                jaText: '料金には教習費・宿泊費・食事代などが含まれる場合があります。',
                viText: 'Một số gói có thể bao gồm học phí, chỗ ở và bữa ăn; phạm vi bao gồm, phí phát sinh và điều kiện hoàn tiền tùy từng trường.',
              ),
            ],
            stepItems: const [
              _BilingualReadSegment(
                jaText: '希望地域・入校日・部屋タイプ・予算を選びます。',
                viText: 'Chọn khu vực, ngày nhập học, loại phòng và ngân sách. Nếu chưa tự tin tiếng Nhật, hãy hỏi trước trường về khả năng hỗ trợ học viên nước ngoài.',
              ),
              _BilingualReadSegment(
                jaText: '申込条件・追加料金・キャンセル規定を確認して予約します。',
                viText: 'Đọc kỹ điều kiện đăng ký, phí bổ sung, quy định hủy/đổi lịch và giấy tờ cần nộp trước khi xác nhận đặt chỗ.',
              ),
              _BilingualReadSegment(
                jaText: '第1段階で学科・所内技能を学び、仮免許試験を受けます。',
                viText: 'Giai đoạn 1 học luật giao thông và thực hành trong sân tập, sau đó tham gia kỳ thi lấy bằng tạm thời (仮免許).',
              ),
              _BilingualReadSegment(
                jaText: '第2段階で路上教習を行い、卒業検定・本免許手続きへ進みます。',
                viText: 'Giai đoạn 2 thực hành ngoài đường, thi tốt nghiệp tại trường rồi hoàn tất thủ tục thi/nhận bằng chính thức theo quy định.',
              ),
            ],
            tipItems: const [
              _BilingualReadSegment(
                jaText: '最短日数は目安です。試験結果や延長条件によって変わることがあります。',
                viText: 'Thời gian quảng cáo là dự kiến; có thể kéo dài nếu trượt bài thi, cần học bổ sung hoặc phát sinh ngày nghỉ.',
              ),
              _BilingualReadSegment(
                jaText: '外国語サポート・教材の言語・試験言語を事前に確認してください。',
                viText: 'Hỏi rõ ngôn ngữ giáo trình, ngôn ngữ thi, hỗ trợ tiếng Việt và yêu cầu trình độ tiếng Nhật. Không phải trường nào cũng có hỗ trợ giống nhau.',
              ),
              _BilingualReadSegment(
                jaText: '最新の料金・空室・入校条件は申込先の公式情報で確認しましょう。',
                viText: 'Giá, lịch còn chỗ, điều kiện độ tuổi/cư trú và chính sách hoàn tiền thay đổi theo trường và thời điểm. Hãy xác nhận trực tiếp trước khi thanh toán.',
              ),
            ],
          ),
          _buildGuideCard(
            context: context,
            badgeIcon: Icons.sim_card,
            assetPath: 'assets/life/rakuten_sim_jp.png',
            illustrationHeading: 'Minh họa đăng ký SIM 楽天モバイル',
            illustrationSummary:
                '新規 / MNP • SIMカード / eSIM • 本人確認 • Kích hoạt nhanh',
            title: 'Đăng ký SIM 楽天モバイル (Rakuten Mobile) tại Nhật',
            subtitle:
                'Bài giới thiệu dành cho người Việt đang sống tại Nhật: tìm hiểu Rakuten Mobile, phân biệt SIM và eSIM, chuẩn bị giấy tờ, đăng ký số mới hoặc MNP và tự kiểm tra điều kiện trước khi ký hợp đồng.',
            buttonLabel: 'Mở trang đăng ký SIM 楽天モバイル ngay',
            url: _rakutenUrl,
            prepItems: const [
              _BilingualReadSegment(
                jaText: '楽天モバイルは、スマートフォン向けの携帯電話サービスです。',
                viText: 'Rakuten Mobile là nhà mạng di động tại Nhật. Người dùng có thể tìm hiểu gói cước, vùng phủ sóng, SIM vật lý và eSIM trên trang chính thức trước khi quyết định.',
              ),
              _BilingualReadSegment(
                jaText: '在留カード・本人確認書類・支払い方法・対応端末を準備します。',
                viText: 'Chuẩn bị thẻ cư trú/giấy tờ xác minh hợp lệ, phương thức thanh toán và kiểm tra điện thoại có hỗ trợ băng tần, SIM hoặc eSIM tương ứng.',
              ),
              _BilingualReadSegment(
                jaText: '新しい電話番号を取得するか、MNPで現在の番号を引き継ぐか決めます。',
                viText: 'Xác định bạn muốn đăng ký số mới hay chuyển mạng giữ số (MNP). Nếu chuyển mạng, hãy kiểm tra thông tin thuê bao hiện tại phải trùng khớp giấy tờ.',
              ),
            ],
            stepItems: const [
              _BilingualReadSegment(
                jaText: '公式ページで料金プラン・通信エリア・注意事項を確認します。',
                viText: 'Đọc kỹ giá cước, khu vực phủ sóng, điều kiện sử dụng và các khoản phí có thể phát sinh tại trang chính thức.',
              ),
              _BilingualReadSegment(
                jaText: 'SIMカードまたはeSIMを選び、契約者情報を入力します。',
                viText: 'Chọn SIM vật lý hoặc eSIM, nhập họ tên, ngày sinh, địa chỉ và thông tin liên hệ chính xác theo giấy tờ.',
              ),
              _BilingualReadSegment(
                jaText: '本人確認を完了し、申込み内容を送信します。',
                viText: 'Hoàn tất xác minh danh tính, kiểm tra lại gói cước và toàn bộ thông tin trước khi gửi đơn đăng ký.',
              ),
              _BilingualReadSegment(
                jaText: 'SIM到着またはeSIM開通後、案内に従って初期設定を行います。',
                viText: 'Khi SIM được giao hoặc eSIM sẵn sàng, làm theo hướng dẫn kích hoạt, cài đặt APN nếu cần và thử gọi/nhắn tin/dữ liệu di động.',
              ),
            ],
            tipItems: const [
              _BilingualReadSegment(
                jaText: '通信エリアや速度は場所・建物・時間帯・端末によって異なります。',
                viText: 'Chất lượng sóng và tốc độ có thể khác nhau theo địa điểm, trong nhà/ngoài trời, thời điểm và thiết bị. Hãy kiểm tra khu vực bạn thường sinh sống và làm việc.',
              ),
              _BilingualReadSegment(
                jaText: 'キャンペーンには適用条件・期間・対象者の制限があります。',
                viText: 'Khuyến mãi/điểm thưởng có thể có thời hạn, điều kiện áp dụng và yêu cầu đăng ký riêng. Không mặc định mọi khách hàng đều nhận được ưu đãi.',
              ),
              _BilingualReadSegment(
                jaText: '最新の料金・対応端末・本人確認条件は公式サイトで確認してください。',
                viText: 'Thông tin giá, thiết bị tương thích, giấy tờ và quy trình có thể thay đổi. Hãy xem thông tin mới nhất từ Rakuten trước khi đăng ký; MINAMI không đảm bảo điều kiện của nhà mạng.',
              ),
            ],
          ),
        ],
      ],
    );
  }
}
