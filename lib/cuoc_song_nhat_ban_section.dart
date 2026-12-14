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
    required String prepText,
    required String stepsText,
    required String vocabAndTipsText,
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
          _buildIllustrationCard(
            assetPath: assetPath,
            icon: badgeIcon,
            heading: illustrationHeading,
            summary: illustrationSummary,
          ),
          if (buttonLabel != null && url != null) ...[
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
          ],
          const SizedBox(height: 14),
          const Text(
            '1. Chuẩn bị & nhận diện nhanh',
            style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 4),
          Text(
            prepText,
            style: const TextStyle(fontSize: 13, height: 1.45, color: Color(0xFF4B5563)),
          ),
          const SizedBox(height: 12),
          const Text(
            '2. Các bước thực hiện chi tiết',
            style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 4),
          Text(
            stepsText,
            style: const TextStyle(fontSize: 13, height: 1.45, color: Color(0xFF4B5563)),
          ),
          const SizedBox(height: 12),
          const Text(
            '3. Nội quy / từ khóa & lưu ý quan trọng',
            style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 4),
          Text(
            vocabAndTipsText,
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
            badgeIcon: Icons.home_work,
            assetPath: 'assets/life/sim_housing_vocab_jp.png',
            illustrationHeading: 'Minh họa thủ tục SIM & nhà ở Nhật Bản',
            illustrationSummary: '新規契約 • MNP/のりかえ • 本人確認書類 • 賃貸契約 • 敷金/礼金 • 転入/転居届',
            title: 'Từ vựng thủ tục đăng ký SIM & nhà ở tại Nhật',
            subtitle:
                'Tổng hợp thuật ngữ tiếng Nhật thường gặp khi đăng ký SIM điện thoại, thuê nhà và khai báo chuyển địa chỉ.',
            prepText:
                '• 新規契約 (shinki keiyaku): Đăng ký hợp đồng số mới.\n'
                '• MNP / のりかえ (norikae): Chuyển mạng giữ số điện thoại cũ.\n'
                '• 本人確認書類 (honnin kakunin shorui): Giấy tờ xác thực danh tính (在留カード / 運転免許証).\n'
                '• プラン変更 (puran henkō): Đổi gói cước • 解約 (kaiyaku): Hủy hợp đồng.',
            stepsText:
                '• 賃貸契約 (chintai keiyaku): Hợp đồng thuê nhà ở.\n'
                '• 敷金 (shikikin): Tiền đặt cọc • 礼金 (reikin): Tiền cảm ơn chủ nhà.\n'
                '• 入居審査 (nyūkyo shinsa): Xét duyệt hồ sơ đăng ký vào ở.\n'
                '• 転入届 / 転居届 (tennyū / tenkyo todoke): Khai báo chuyển đến hoặc chuyển địa chỉ.',
            vocabAndTipsText:
                '• Lưu ý khi làm thủ tục: địa chỉ trên giấy tờ tùy thân và hồ sơ đăng ký phải khớp nhau; đọc kỹ điều khoản hợp đồng và phí ban đầu trước khi ký hoặc gửi hồ sơ.',
          ),
          _buildGuideCard(
            context: context,
            badgeIcon: Icons.traffic,
            assetPath: 'assets/life/traffic_signs_jp.png',
            illustrationHeading: 'Minh họa biển báo & giao thông Nhật Bản',
            illustrationSummary: '止まれ (Dừng hẳn) • 徐行 (Đi chậm) • 一方通行 • 踏切 • 駐車禁止',
            title: 'Từ vựng biển báo & thuật ngữ giao thông Nhật Bản',
            subtitle:
                'Tổng hợp biển báo và cụm từ giao thông thường gặp khi học lý thuyết, thực hành lái xe và đi lại tại Nhật.',
            prepText:
                '• 止まれ (tomare): Dừng lại — dừng hẳn xe hoàn toàn trước vạch dừng.\n'
                '• 一時停止 (ichiji teishi): Dừng tạm thời — dừng hẳn rồi quan sát kỹ trước khi đi.\n'
                '• 徐行 (jokō): Đi chậm — chạy chậm có thể dừng ngay tại ngã khuất/đường hẹp.\n'
                '• 通行止め (tsūkō dome): Cấm lưu thông — không đi vào đoạn đường bị cấm/đóng.',
            stepsText:
                '• 一方通行 (ippō tsūkō): Đường một chiều — chú ý hướng mũi tên để tránh đi ngược chiều.\n'
                '• 駐車禁止 (chūsha kinshi): Cấm đỗ xe — chú ý quy định dừng/đỗ xe theo biển báo.\n'
                '• 踏切 (fumikiri): Đường ngang đường sắt — dừng xe, hạ kính/nghe và quan sát hai hướng.\n'
                '• 優先道路 (yūsen dōro): Đường ưu tiên — nhận diện xe được ưu tiên theo quy tắc giao thông.',
            vocabAndTipsText:
                '• Mẹo ghi nhớ nhanh: 止まれ / 一時停止 = dừng hẳn; 徐行 = đi chậm; 踏切 = đường ray tàu.\n'
                '• Lưu ý an toàn: luôn tuân thủ biển báo thực tế trên đường, quan sát điểm mù khi rẽ/chuyển làn và không lái xe khi có rượu bia hoặc dùng điện thoại.',
          ),
          _buildGuideCard(
            context: context,
            badgeIcon: Icons.directions_car,
            assetPath: 'assets/life/driving_license_jp.png',
            illustrationHeading: 'Minh họa học & thi bằng lái 合宿免許',
            illustrationSummary: 'Giai đoạn 1 (第1段階) • 仮免許 • Giai đoạn 2 (第2段階) • 本免許 / 運転免許証',
            title: 'Lộ trình học & thi bằng lái xe 合宿免許 tại Nhật',
            subtitle:
                'Chi tiết các bước từ chuẩn bị giấy tờ, học lý thuyết/thực hành, thi bằng giả định (仮免許) tới bằng chính thức (本免許) và đăng ký 合宿免許.',
            buttonLabel: 'Mở trang đăng ký 合宿免許 ngay',
            url: _gasshukuUrl,
            prepText:
                '• Giấy tờ tùy thân hợp lệ tại Nhật (在留カード còn hạn và khớp địa chỉ hiện tại; hộ chiếu hoặc bằng lái hiện có nếu có).\n'
                '• Đáp ứng tiêu chuẩn thị lực/nhận diện màu sắc và sắp xếp quỹ thời gian rảnh liên tục (thường từ khoảng 2 tuần trở lên tùy loại số AT/MT và lịch trường).\n'
                '• Làm quen trước biển báo, thuật ngữ giao thông cơ bản và bật dịch trình duyệt khi đọc giao diện tiếng Nhật nếu cần.',
            stepsText:
                '• Bước 1: Nhấn nút đăng ký 合宿免許 ở trên để chọn khóa học (AT/MT), khu vực, thời gian khởi hành và điền thông tin hồ sơ.\n'
                '• Bước 2: Xác nhận lịch nhập học, chi phí/ưu đãi và giấy tờ mang theo.\n'
                '• Bước 3: Học lý thuyết (学科) và thực hành sa hình (所内) ở Giai đoạn 1 (第1段階), sau đó thi lấy bằng giả định (仮免許).\n'
                '• Bước 4: Lái xe thực hành đường trường (路上) và hoàn thiện lý thuyết ở Giai đoạn 2 (第2段階).\n'
                '• Bước 5: Thi tốt nghiệp và làm thủ tục cấp bằng lái xe chính thức (本免許) tại trung tâm sát hạch theo hướng dẫn.\n'
                '• Bước 6: Nhận bằng lái xe (運転免許証) và luôn mang theo khi điều khiển phương tiện.',
            vocabAndTipsText:
                '• Nội quy lái xe cốt lõi: xe chạy bên trái đường, bật xi-nhan sớm & quan sát gương/điểm mù khi rẽ/chuyển làn, dừng hẳn trước biển 止まれ và đường ray 踏切, tuyệt đối không lái xe khi có rượu bia hoặc dùng điện thoại cầm tay.\n'
                '• Lưu ý: lịch mở khóa, chi phí và điều kiện ưu đãi có thể thay đổi theo mùa — kiểm tra trực tiếp trên trang đăng ký.',
          ),
          _buildGuideCard(
            context: context,
            badgeIcon: Icons.sim_card,
            assetPath: 'assets/life/rakuten_sim_jp.png',
            illustrationHeading: 'Minh họa đăng ký SIM 楽天モバイル',
            illustrationSummary: '新規 / MNP • SIMカード / eSIM • 本人確認 • Kích hoạt nhanh',
            title: 'Đăng ký SIM 楽天モバイル (Rakuten Mobile) tại Nhật',
            subtitle:
                'Hướng dẫn từng bước cho người ít hoặc chưa biết tiếng Nhật: bật dịch trang, chuẩn bị giấy tờ, đăng ký số mới/MNP và kích hoạt SIM/eSIM.',
            buttonLabel: 'Mở trang đăng ký SIM 楽天モバイル ngay',
            url: _rakutenUrl,
            prepText:
                '• Thẻ cư trú (在留カード) còn hạn và đã cập nhật đúng địa chỉ hiện tại tại Nhật.\n'
                '• Điện thoại đã mở khóa mạng (SIMフリー) hoặc hỗ trợ eSIM; nếu muốn giữ số cũ thì chuẩn bị MNP.\n'
                '• Thẻ thanh toán / phương thức thanh toán hợp lệ đứng tên người đăng ký và tài khoản Rakuten.',
            stepsText:
                '• Bước 1: Nhấn nút đăng ký 楽天モバイル ở trên để mở trang chính thức.\n'
                '• Bước 2: Bật tính năng dịch trang của trình duyệt sang tiếng Việt nếu cần hỗ trợ đọc mục.\n'
                '• Bước 3: Chọn số mới (新規) hoặc chuyển mạng giữ số (MNP), chọn SIM vật lý (SIMカード) hoặc eSIM và gói cước.\n'
                '• Bước 4: Điền chính xác họ tên (氏名), ngày sinh và địa chỉ (住所) khớp với thẻ cư trú.\n'
                '• Bước 5: Chụp ảnh xác thực danh tính (本人確認) đủ 4 góc, rõ chữ, không lóa đèn.\n'
                '• Bước 6: Kiểm tra phương thức thanh toán (お支払い方法), đối chiếu điều kiện ưu đãi rồi gửi hồ sơ và kích hoạt SIM/eSIM.',
            vocabAndTipsText:
                '• Từ khóa cần nhận diện: 新規 (số mới), MNP/のりかえ (chuyển mạng giữ số), SIMカード/eSIM, 本人確認 (xác thực danh tính), 氏名 (họ tên), 住所 (địa chỉ).\n'
                '• Lưu ý: họ tên và địa chỉ phải khớp tuyệt đối với giấy tờ; điều kiện điểm thưởng/ưu đãi kiểm tra trực tiếp trên trang đăng ký.',
          ),
        ],
      ],
    );
  }
}
