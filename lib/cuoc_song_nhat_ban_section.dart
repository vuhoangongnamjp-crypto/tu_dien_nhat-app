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
  late bool _isExpanded;

  @override
  void initState() {
    super.initState();
    _isExpanded = widget.initiallyExpanded;
  }

  Future<void> _openRegister(BuildContext context) async {
    final uri = Uri.parse(_rakutenUrl);
    try {
      final ok = await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
        webOnlyWindowName: '_blank',
      );
      if (!ok && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Link đăng ký: $_rakutenUrl')),
        );
      }
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Link đăng ký: $_rakutenUrl')),
        );
      }
    }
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
        if (_isExpanded)
          Container(
            width: double.infinity,
            margin: const EdgeInsets.only(top: 10),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFF3D5D5)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Đăng ký SIM 楽天モバイル (Rakuten Mobile) tại Nhật',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Hướng dẫn chuẩn bị giấy tờ, đăng ký số mới hoặc chuyển mạng giữ số (MNP) và kích hoạt SIM/eSIM tại Nhật.',
                  style: TextStyle(fontSize: 13.5, color: Color(0xFF374151)),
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
                    onPressed: () => _openRegister(context),
                    icon: const Icon(Icons.open_in_new, size: 18),
                    label: const Text(
                      'Mở trang đăng ký SIM 楽天モバイル ngay',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                const Text(
                  '1. Chuẩn bị trước khi đăng ký',
                  style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 4),
                const Text(
                  '• Tài khoản Rakuten để quản lý hợp đồng và tích điểm.\n'
                  '• Giấy tờ tùy thân hợp lệ tại Nhật (thẻ cư trú 在留カード còn hạn và đúng địa chỉ, hoặc bằng lái xe 運転免許証).\n'
                  '• Phương thức thanh toán (thẻ tín dụng/ghi nợ đứng tên bạn hoặc tài khoản ngân hàng được hỗ trợ).\n'
                  '• Điện thoại đã mở khóa mạng (SIMフリー) hoặc hỗ trợ eSIM; nếu giữ số cũ thì chuẩn bị thủ tục MNP.',
                  style: TextStyle(fontSize: 13, height: 1.45, color: Color(0xFF4B5563)),
                ),
                const SizedBox(height: 12),
                const Text(
                  '2. Các bước đăng ký online',
                  style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 4),
                const Text(
                  '• Bước 1: Nhấn nút đăng ký 楽天モバイル ở trên để vào trang chính thức.\n'
                  '• Bước 2: Chọn đăng ký số mới hoặc MNP, chọn SIM vật lý hoặc eSIM và gói cước.\n'
                  '• Bước 3: Đăng nhập tài khoản Rakuten, nhập chính xác họ tên, ngày sinh và địa chỉ cư trú.\n'
                  '• Bước 4: Tải ảnh xác thực danh tính (本人確認) rõ nét và khớp địa chỉ trên giấy tờ.\n'
                  '• Bước 5: Chọn phương thức thanh toán, kiểm tra điều kiện ưu đãi và gửi hồ sơ.\n'
                  '• Bước 6: Sau khi duyệt, kích hoạt eSIM trực tiếp trên máy hoặc lắp SIM vật lý và kiểm tra sóng/data.',
                  style: TextStyle(fontSize: 13, height: 1.45, color: Color(0xFF4B5563)),
                ),
                const SizedBox(height: 12),
                const Text(
                  '3. Lưu ý thực tế',
                  style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 4),
                const Text(
                  '• Tên và địa chỉ trên giấy tờ phải khớp thông tin đăng ký để tránh bị trả hồ sơ xác thực.\n'
                  '• Điều kiện điểm thưởng/chiến dịch áp dụng theo từng thời điểm — nên kiểm tra trực tiếp trên trang đăng ký.\n'
                  '• Nên kiểm tra chất lượng sóng thực tế tại khu vực ở và nơi làm việc hằng ngày.',
                  style: TextStyle(fontSize: 13, height: 1.45, color: Color(0xFF4B5563)),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
