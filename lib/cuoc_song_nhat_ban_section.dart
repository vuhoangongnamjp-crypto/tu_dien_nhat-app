import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

class CuocSongNhatBanSection extends StatefulWidget {
  final bool initiallyExpanded;
  const CuocSongNhatBanSection({super.key, this.initiallyExpanded = true});

  @override
  State<CuocSongNhatBanSection> createState() => _CuocSongNhatBanSectionState();
}

class _CuocSongNhatBanSectionState extends State<CuocSongNhatBanSection> {
  static const String _rakutenUrl =
      'https://px.a8.net/svt/ejp?a8mat=4B3R35+54KEB6+5W58+5YZ75';
  static const String _gasshukuUrl =
      'https://px.a8.net/svt/ejp?a8mat=45K45A+DXB04Y+2C9M+62ENL';

  late bool _isExpanded;

  @override
  void initState() {
    super.initState();
    _isExpanded = widget.initiallyExpanded;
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

  Widget _buildGuideCard({
    required BuildContext context,
    required IconData badgeIcon,
    required String title,
    required String subtitle,
    required String buttonLabel,
    required String url,
    required String bodyText,
  }) {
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
                child: Icon(badgeIcon, color: const Color(0xFFDC2626), size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      subtitle,
                      style: const TextStyle(fontSize: 13.5, color: Color(0xFF374151)),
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
                backgroundColor: const Color(0xFFDC2626),
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 14),
              ),
              onPressed: () => _openExternalUrl(context, url),
              icon: const Icon(Icons.open_in_new, size: 18),
              label: Text(
                buttonLabel,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            bodyText,
            style: const TextStyle(fontSize: 13, height: 1.45, color: Color(0xFF4B5563)),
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
        ChoiceChip(
          label: const Text('Cuộc sống Nhật Bản'),
          selected: _isExpanded,
          selectedColor: const Color(0xFFDC2626),
          labelStyle: TextStyle(
            color: _isExpanded ? Colors.white : const Color(0xFFB91C1C),
            fontWeight: FontWeight.w600,
          ),
          onSelected: (v) => setState(() => _isExpanded = v),
        ),
        if (_isExpanded) ...[
          const SizedBox(height: 10),
          _buildGuideCard(
            context: context,
            badgeIcon: Icons.directions_car,
            title: 'Học bằng lái xe & nội quy lái xe tại Nhật',
            subtitle:
                'Tổng hợp lộ trình học bằng lái, quy tắc giao thông cốt lõi và đăng ký khóa học 合宿免許.',
            buttonLabel: 'Mở trang đăng ký 合宿免許 ngay',
            url: _gasshukuUrl,
            bodyText:
                '• Lộ trình & chuẩn bị: chọn học gần nhà hoặc khóa tập trung 合宿免許; chuẩn bị 在留カード còn hạn & đúng địa chỉ, vốn tiếng Nhật biển báo/lý thuyết và lịch rảnh phù hợp.\n'
                '• Nội quy lái xe quan trọng: đi bên trái đường, quan sát gương & điểm mù khi rẽ/chuyển làn, dừng hẳn trước biển 止まれ và đường ray tàu hỏa (踏切), luôn mang bằng lái & giấy tờ tùy thân, không lái xe khi có rượu bia hoặc dùng điện thoại cầm tay.\n'
                '• Lưu ý: kiểm tra trực tiếp lịch mở khóa, loại số AT/MT, chi phí và điều kiện ưu đãi trên trang đăng ký tại thời điểm đặt.',
          ),
          _buildGuideCard(
            context: context,
            badgeIcon: Icons.sim_card,
            title: 'Đăng ký SIM 楽天モバイル (Rakuten Mobile) tại Nhật',
            subtitle:
                'Hướng dẫn chuẩn bị giấy tờ, đăng ký số mới hoặc chuyển mạng giữ số (MNP) và kích hoạt SIM/eSIM tại Nhật.',
            buttonLabel: 'Mở trang đăng ký SIM 楽天モバイル ngay',
            url: _rakutenUrl,
            bodyText:
                '• Chuẩn bị: tài khoản Rakuten, giấy tờ tùy thân tại Nhật (在留カード / 運転免許証), phương thức thanh toán, máy hỗ trợ SIM/eSIM hoặc mã MNP.\n'
                '• Các bước: bấm nút đăng ký ở trên -> chọn số mới/MNP & SIM/eSIM -> đăng nhập Rakuten & điền thông tin -> xác thực danh tính (本人確認) -> thanh toán & kích hoạt.\n'
                '• Lưu ý: họ tên và địa chỉ phải khớp giấy tờ; đối chiếu điều kiện ưu đãi trực tiếp trên trang đăng ký.',
          ),
        ],
      ],
    );
  }
}
