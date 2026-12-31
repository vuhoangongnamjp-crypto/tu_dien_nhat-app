import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import 'minami_logo_mark.dart';

/// Static Vietnamese guide articles for the Life (Cuộc sống) section.
///
/// General guidance only — for medical, legal, tax or financial matters
/// readers are directed to official sources (shiyakusho, tax office,
/// hospital, employer). No database/schema involvement.
class LifeGuideArticle {
  const LifeGuideArticle({
    required this.icon,
    required this.title,
    required this.summary,
    required this.points,
  });

  final IconData icon;
  final String title;
  final String summary;
  final List<String> points;
}

const lifeGuideArticles = <LifeGuideArticle>[
  LifeGuideArticle(
    icon: Icons.checklist_rounded,
    title: 'Checklist mới sang Nhật: 2 tuần đầu cần làm gì?',
    summary: 'Thứ tự việc nên làm khi mới đến Nhật để không bị rối giấy tờ.',
    points: [
      'Đăng ký địa chỉ tại shiyakusho/kuyakusho nơi ở trong vòng 14 ngày sau khi chuyển đến; mang thẻ cư trú (在留カード) và hộ chiếu.',
      'Đăng ký bảo hiểm y tế quốc dân (国民健康保険) và nenkin tại cùng quầy nếu công ty chưa tham gia bảo hiểm xã hội cho bạn.',
      'Mở tài khoản ngân hàng và đăng ký SIM điện thoại — hai thứ cần cho lương, liên lạc và mã xác minh.',
      'Đăng ký My Number (thẻ thông báo gửi về nhà), làm con dấu (印鑑) nếu nơi làm việc/ngân hàng yêu cầu.',
      'Tìm hiểu lịch đổ rác của khu vực: rác cháy được, rác không cháy, chai lọ và rác cồng kềnh có ngày riêng.',
      'Lưu số khẩn cấp: cảnh sát 110, cứu hỏa/cấp cứu 119; ghi địa chỉ nhà bằng tiếng Nhật trong điện thoại.',
    ],
  ),
  LifeGuideArticle(
    icon: Icons.account_balance_rounded,
    title: 'Mở tài khoản ngân hàng tại Nhật',
    summary: 'Giấy tờ thường cần và lưu ý cho người mới sang.',
    points: [
      'Thường cần: thẻ cư trú còn hạn, giấy tờ tùy thân, địa chỉ đã đăng ký, số điện thoại Nhật; một số ngân hàng yêu cầu thời gian cư trú tối thiểu.',
      'Hỏi công ty xem lương trả qua ngân hàng nào để mở đúng nơi, tránh phí chuyển khoản.',
      'Đăng ký internet banking và ứng dụng để kiểm tra số dư, chuyển tiền trong nước.',
      'Không cho người khác mượn tài khoản/thẻ ngân hàng — việc này vi phạm pháp luật tại Nhật và có thể bị khóa tài khoản, ảnh hưởng visa.',
      'Điều kiện mở tài khoản khác nhau theo ngân hàng; kiểm tra trang chính thức hoặc hỏi trực tiếp tại quầy.',
    ],
  ),
  LifeGuideArticle(
    icon: Icons.health_and_safety_rounded,
    title: 'Bảo hiểm y tế và đi khám bệnh tại Nhật',
    summary: 'Hiểu thẻ bảo hiểm để đi khám không lo chi phí bất ngờ.',
    points: [
      'Người cư trú tại Nhật về nguyên tắc phải tham gia bảo hiểm y tế: bảo hiểm xã hội qua công ty (社会保険) hoặc bảo hiểm y tế quốc dân (国民健康保険) tại địa phương.',
      'Khi đi khám, mang thẻ bảo hiểm (hoặc My Number đã liên kết) — bạn thường chỉ trả một phần chi phí theo quy định.',
      'Tìm phòng khám (クリニック) theo chuyên khoa gần nhà; bệnh viện lớn thường cần giấy giới thiệu, nếu không có thể mất thêm phí.',
      'Ngoài giờ hành chính, tra cứu cơ sở y tế trực cấp cứu của tỉnh/thành; trường hợp khẩn cấp gọi 119.',
      'Đây là hướng dẫn chung, không thay tư vấn y tế. Khi có triệu chứng, hãy đến cơ sở y tế.',
    ],
  ),
  LifeGuideArticle(
    icon: Icons.receipt_long_rounded,
    title: 'Thuế tại Nhật: những khoản người lao động cần biết',
    summary: 'Thuế thu nhập, thuế cư trú và điều chỉnh cuối năm.',
    points: [
      'Thuế thu nhập (所得税) thường được công ty khấu trừ hàng tháng từ lương; cuối năm công ty làm điều chỉnh thuế (年末調整) nếu bạn đủ điều kiện.',
      'Thuế cư trú (住民税) tính theo thu nhập năm trước, thường bắt đầu đóng từ năm thứ hai sống tại Nhật — hãy dự trù khoản này.',
      'Giữ phiếu lương (給与明細) và giấy chứng nhận khấu trừ thuế (源泉徴収票) để đối chiếu và làm thủ tục khi chuyển việc.',
      'Người phụ thuộc ở Việt Nam có thể liên quan đến giảm trừ; điều kiện và giấy tờ cần xác nhận với công ty hoặc cơ quan thuế.',
      'Thông tin thuế thay đổi theo hoàn cảnh cá nhân; hãy hỏi phòng thuế của shiyakusho hoặc cơ quan thuế (税務署) để được hướng dẫn chính xác.',
    ],
  ),
  LifeGuideArticle(
    icon: Icons.work_rounded,
    title: 'Việc làm và tokutei ginou: kiến thức cơ bản',
    summary: 'Hiểu tư cách lưu trú lao động để làm việc đúng luật.',
    points: [
      'Chỉ làm công việc đúng phạm vi tư cách lưu trú (visa) được cấp; đổi việc/ngành có thể cần thủ tục với Cục Xuất nhập cảnh.',
      'Tokutei ginou (特定技能) yêu cầu kỳ thi kỹ năng và tiếng Nhật theo ngành; hợp đồng, lương và chế độ hỗ trợ cần đọc kỹ trước khi ký.',
      'Kiểm tra phiếu lương: lương cơ bản, tăng ca, khấu trừ bảo hiểm/thuế có rõ ràng không; giữ hợp đồng lao động.',
      'Du học sinh làm thêm phải có giấy phép hoạt động ngoài tư cách và tuân thủ giới hạn giờ theo quy định.',
      'Khi gặp vấn đề lao động, liên hệ cơ quan giám sát tiêu chuẩn lao động (労働基準監督署) hoặc tổ chức hỗ trợ người nước ngoài tại địa phương.',
    ],
  ),
  LifeGuideArticle(
    icon: Icons.directions_car_rounded,
    title: 'Bằng lái xe tại Nhật: các con đường lấy bằng',
    summary: 'Thi mới, học nội trú hay đổi bằng nước ngoài?',
    points: [
      'Học tại trường lái (自動車学校) theo hình thức đi về (通学) hoặc nội trú tập trung (合宿免許) nếu muốn nhanh và có thời gian liên tục.',
      'Người có bằng lái Việt Nam có thể xét đổi bằng (外国免許切替) nếu đủ điều kiện cư trú và giấy tờ; thường phải thi lý thuyết và thực hành rút gọn.',
      'Luyện đề 仮免・本免・原付 bằng tiếng Việt ngay trong MINAMI trước khi thi chính thức.',
      'Điều kiện đổi bằng và lịch thi khác nhau theo tỉnh; kiểm tra trung tâm sát hạch (運転免許センター) nơi bạn cư trú.',
    ],
  ),
  LifeGuideArticle(
    icon: Icons.home_work_rounded,
    title: 'Thuê nhà tại Nhật: chi phí đầu vào cần chuẩn bị',
    summary: 'Đặt cọc, lễ kim, phí môi giới và người bảo lãnh.',
    points: [
      'Chi phí đầu vào thường gồm: tiền nhà tháng đầu, đặt cọc (敷金), lễ kim (礼金, tùy nhà), phí môi giới và bảo hiểm cháy nổ.',
      'Nhiều nhà yêu cầu người bảo lãnh hoặc công ty bảo lãnh (保証会社); chuẩn bị giấy tờ chứng minh thu nhập.',
      'Share house thường nhẹ chi phí đầu vào hơn và có sẵn đồ dùng chung — hợp giai đoạn đầu mới sang.',
      'Đọc kỹ hợp đồng: thời hạn, phí hủy sớm, quy định nuôi thú cưng, khách ở lại và trách nhiệm sửa chữa khi trả nhà.',
    ],
  ),
  LifeGuideArticle(
    icon: Icons.translate_rounded,
    title: 'Học tiếng Nhật hiệu quả khi đi làm tại Nhật',
    summary: 'Lộ trình ngắn gọn cho người bận rộn.',
    points: [
      'Đặt mục tiêu rõ: JLPT cấp nào, khi nào thi; học đều 20–30 phút mỗi ngày tốt hơn học dồn cuối tuần.',
      'Ưu tiên từ vựng và mẫu câu dùng tại nơi làm việc, bệnh viện, shiyakusho — học theo tình huống nhớ lâu hơn.',
      'Luyện nghe và nói thành tiếng mỗi ngày; ghi âm giọng mình để so sánh phát âm.',
      'Kết hợp tự học trên MINAMI với buổi học 1 kèm 1 khi cần sửa phát âm và luyện hội thoại thật.',
    ],
  ),
];

/// Expandable article list for the Life section (mobile-first).
class LifeGuideArticleList extends StatelessWidget {
  const LifeGuideArticleList({super.key});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Row(
          children: [
            MinamiLogoMark(size: 26),
            SizedBox(width: 8),
            Expanded(
              child: Text(
                'Cẩm nang đời sống tại Nhật',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900),
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        const Text(
          'Hướng dẫn tiếng Việt cho người Việt sống tại Nhật — bấm để đọc từng chủ đề.',
          style: TextStyle(
            fontSize: 12.5,
            height: 1.45,
            color: Color(0xFF625B57),
          ),
        ),
        const SizedBox(height: 12),
        for (final article in lifeGuideArticles)
          Card(
            color: Colors.white,
            elevation: 0,
            margin: const EdgeInsets.only(bottom: 10),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: const BorderSide(color: Color(0xFFE7E2DE)),
            ),
            child: ExpansionTile(
              leading: Icon(article.icon, color: const Color(0xFF963D43)),
              title: Text(
                article.title,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  height: 1.35,
                ),
              ),
              subtitle: Text(
                article.summary,
                style: const TextStyle(fontSize: 12.5, height: 1.45),
              ),
              childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
              expandedCrossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final point in article.points)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          '•  ',
                          style: TextStyle(
                            fontWeight: FontWeight.w900,
                            color: Color(0xFF963D43),
                          ),
                        ),
                        Expanded(
                          child: Text(
                            point,
                            style: const TextStyle(fontSize: 13, height: 1.55),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

/// Mercari guide section: how to register/verify and shop for used
/// goods, with Ambassador affiliate links disclosed via PR badge.
/// NOTE: no proxy-buying (mua hộ) service is offered — repeated
/// fee-based proxy buying of used goods in Japan can require a
/// 古物商許可 (secondhand dealer license) under 古物営業法.
class MercariGuideSection extends StatelessWidget {
  const MercariGuideSection({super.key});

  static const mercariHomeUrl = 'https://jp.mercari.com/?afid=1161196326';
  static const mercariBicycleUrl =
      'https://jp.mercari.com/search?afid=1161196326&keyword=%E8%87%AA%E8%BB%A2%E8%BB%8A';

  Future<void> _open(BuildContext context, String url) async {
    final opened =
        await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
    if (!opened && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Không mở được Mercari. Bạn thử lại sau nhé.')),
      );
    }
  }

  Widget _step(String n, String text) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            CircleAvatar(
              radius: 13,
              backgroundColor: const Color(0xFF963D43),
              child: Text(n,
                  style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.w900)),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(text,
                  style: const TextStyle(fontSize: 13, height: 1.55)),
            ),
          ],
        ),
      );

  @override
  Widget build(BuildContext context) {
    return Card(
      color: Colors.white,
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: Color(0xFFE7E2DE)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const MinamiLogoMark(size: 26),
                const SizedBox(width: 8),
                Flexible(
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFF7ED),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: const Color(0xFFF3D5B5)),
                    ),
                    child: const Text(
                      'PR・広告 · Liên kết quảng cáo',
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF9A3412),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                const Spacer(),
                const Icon(Icons.shopping_bag_rounded,
                    color: Color(0xFF963D43), size: 24),
              ],
            ),
            const SizedBox(height: 10),
            const Text(
              'Mua đồ cũ trên Mercari: đăng ký và xác minh danh tính',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900, height: 1.35),
            ),
            const SizedBox(height: 6),
            const Text(
              'Mercari là chợ đồ cũ lớn tại Nhật — xe đạp, đồ điện, nội thất thường rẻ hơn mua mới nhiều. Nhiều bạn vướng ở bước xác minh danh tính; làm đúng các bước dưới đây sẽ dễ qua hơn.',
              style: TextStyle(fontSize: 13, height: 1.55, color: Color(0xFF4B5563)),
            ),
            const SizedBox(height: 12),
            const Text('Cách đăng ký và xác minh',
                style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w900)),
            const SizedBox(height: 8),
            _step('1', 'Chuẩn bị thẻ cư trú (在留カード) còn hạn, địa chỉ hiện tại đã đăng ký tại shiyakusho và số điện thoại Nhật chính chủ.'),
            _step('2', 'Đăng ký tài khoản Mercari bằng số điện thoại của bạn; nhập họ tên, ngày sinh và địa chỉ khớp đúng giấy tờ.'),
            _step('3', 'Xác minh danh tính (本人確認) theo hướng dẫn trong ứng dụng: chụp giấy tờ rõ nét, đủ sáng, không che góc; thông tin nhập phải trùng giấy tờ.'),
            _step('4', 'Nếu xác minh chưa qua, kiểm tra lại: địa chỉ trên thẻ cư trú đã cập nhật nơi ở mới chưa, tên viết đúng thứ tự chưa, ảnh có bị mờ/lóa không.'),
            _step('5', 'Khi mua đồ cũ: xem kỹ ảnh, mô tả tình trạng (傷・汚れ), phí vận chuyển (送料込み = đã gồm ship) và đánh giá người bán trước khi bấm mua.'),
            const SizedBox(height: 4),
            const Text('Lưu ý an toàn',
                style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w900)),
            const SizedBox(height: 8),
            _step('•', 'Chỉ giao dịch và thanh toán trong Mercari; không chuyển khoản ngoài ứng dụng theo lời người bán lạ.'),
            _step('•', 'Đồ cũ bán theo tình trạng mô tả; hàng đúng mô tả thường không đổi trả được, nên hỏi người bán trước khi mua nếu chưa rõ.'),
            _step('•', 'Không mua vé, tài khoản hay hàng cấm theo quy định của Mercari và pháp luật Nhật Bản.'),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: () => _open(context, mercariHomeUrl),
                icon: const Icon(Icons.open_in_new_rounded, size: 18),
                label: const Text('Tìm đồ cũ trên Mercari'),
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFF963D43),
                  minimumSize: const Size.fromHeight(48),
                  padding: const EdgeInsets.symmetric(vertical: 13),
                ),
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: () => _open(context, mercariBicycleUrl),
                icon: const Icon(Icons.directions_bike_rounded, size: 18),
                label: const Text('Xem xe đạp cũ trên Mercari'),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(48),
                  padding: const EdgeInsets.symmetric(vertical: 13),
                ),
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Liên kết Mercari là liên kết giới thiệu; MINAMI có thể nhận điểm thưởng nếu bạn mua qua liên kết, không làm tăng chi phí của bạn.',
              style: TextStyle(fontSize: 11, height: 1.45, color: Color(0xFF77716E)),
            ),
          ],
        ),
      ),
    );
  }
}
