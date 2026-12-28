import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:url_launcher/url_launcher.dart';
import 'tts_reader.dart';
import 'user_account_auth.dart';
import 'social/japanese_social_hub.dart';
import 'social/supabase_social_service.dart';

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

  Widget _buildLifeTopicCard({
    required BuildContext context,
    required String assetPath,
    required IconData icon,
    required String eyebrow,
    required String title,
    required String summary,
    required String buttonLabel,
    required String url,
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
                    onPressed: () => _openExternalUrl(context, url),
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
        SnackBar(content: Text('Đăng xuất chưa thành công: $e')),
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
            child: const Column(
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
                  'Cuộc sống Nhật Bản',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                SizedBox(height: 6),
                Text(
                  'Chọn tiện ích bạn đang cần — hướng dẫn ngắn gọn, dễ xem trên điện thoại.',
                  style: TextStyle(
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
                      title: 'Chọn SIM tại Nhật',
                      summary:
                          'Tìm hiểu SIM vật lý, eSIM, đăng ký số mới và chuyển mạng giữ số MNP.',
                      buttonLabel: 'Xem gói SIM',
                      url: _rakutenUrl,
                    ),
                  ),
                  SizedBox(
                    width: cardWidth,
                    child: _buildLifeTopicCard(
                      context: context,
                      assetPath: 'assets/life/driving_license_jp.png',
                      icon: Icons.directions_car_filled_rounded,
                      eyebrow: '合宿免許 • HỌC LÁI XE',
                      title: 'Tìm khóa học lái xe',
                      summary:
                          'Khám phá hình thức học tập trung, chọn trường, thời gian và nơi học phù hợp.',
                      buttonLabel: 'Tìm khóa học',
                      url: _gasshukuUrl,
                    ),
                  ),
                ],
              );
            },
          ),
        ],
      ],
    );
  }
}
