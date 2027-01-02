/// Central configuration for A8.net affiliate programs shown in MINAMI.
///
/// Every card that uses one of these links must display the PR disclosure
/// (「PR・広告」/ "Liên kết quảng cáo") — [AffiliateCard] does that — and
/// load the 1x1 tracking pixel. To add a program later, add one constant
/// here and place an `AffiliateCard` where it helps the user.
///
/// Commission amounts are intentionally NOT stored here: they must never
/// be shown to users.
class AffiliateProgram {
  const AffiliateProgram({
    required this.id,
    required this.title,
    required this.description,
    required this.ctaLabel,
    required this.url,
    required this.pixelUrl,
  });

  final String id;
  final String title;
  final String description;
  final String ctaLabel;

  /// A8 text link (px.a8.net) opened when the user taps the card.
  final String url;

  /// A8 1x1 impression pixel (wwwNN.a8.net/0.gif) loaded with the card.
  final String pixelUrl;
}

/// 合宿免許受付センター — học lái xe nội trú tập trung.
const affiliateDrivingCamp = AffiliateProgram(
  id: 'a8-gasshuku-menkyo',
  title: 'Học lái xe nội trú tại Nhật (合宿免許)',
  description:
      'Học tập trung tại trường lái kèm chỗ ở, phù hợp khi bạn muốn lấy bằng trong thời gian ngắn. Xem trường, lịch nhập học và chi phí trên trang đối tác.',
  ctaLabel: 'Xem khóa học nội trú',
  url: 'https://px.a8.net/svt/ejp?a8mat=45K45A+DXB04Y+2C9M+699KI',
  pixelUrl: 'https://www11.a8.net/0.gif?a8mat=45K45A+DXB04Y+2C9M+699KI',
);

/// 楽天モバイル — SIM/eSIM Rakuten Mobile.
const affiliateRakutenMobile = AffiliateProgram(
  id: 'a8-rakuten-mobile',
  title: 'SIM Rakuten Mobile (楽天モバイル)',
  description:
      'Đăng ký SIM/eSIM số mới hoặc chuyển mạng giữ số MNP. Chuẩn bị thẻ cư trú và kiểm tra điện thoại có hỗ trợ hay không trước khi đăng ký.',
  ctaLabel: 'Xem gói SIM Rakuten',
  url: 'https://px.a8.net/svt/ejp?a8mat=4B3R35+54KEB6+5W58+5YJRM',
  pixelUrl: 'https://www19.a8.net/0.gif?a8mat=4B3R35+54KEB6+5W58+5YJRM',
);

/// auひかり — internet cáp quang cố định tại nhà.
const affiliateAuHikari = AffiliateProgram(
  id: 'a8-au-hikari',
  title: 'Internet nhà auひかり',
  description:
      'Cáp quang cố định cho nhà thuê tại Nhật, hợp khi học online và làm việc tại nhà. Kiểm tra khu vực có đường truyền và phí lắp đặt trước khi đăng ký.',
  ctaLabel: 'Kiểm tra auひかり',
  url: 'https://px.a8.net/svt/ejp?a8mat=4554G3+276O8I+42Y0+5YJRM',
  pixelUrl: 'https://www15.a8.net/0.gif?a8mat=4554G3+276O8I+42Y0+5YJRM',
);

/// SoftBank Air — người Việt hay gọi là "wifi con chó".
const affiliateSoftBankAir = AffiliateProgram(
  id: 'a8-softbank-air',
  title: 'SoftBank Air (wifi con chó)',
  description:
      'Người Việt hay gọi là wifi con chó — cắm điện là dùng ngay, không cần thi công đường dây, tiện khi mới chuyển nhà hoặc ở ngắn hạn. Tốc độ phụ thuộc sóng tại nơi ở.',
  ctaLabel: 'Xem wifi con chó',
  url: 'https://px.a8.net/svt/ejp?a8mat=3ZMBUR+8TXHTE+4MTU+5YJRM',
  pixelUrl: 'https://www12.a8.net/0.gif?a8mat=3ZMBUR+8TXHTE+4MTU+5YJRM',
);

/// ぽいみつ — báo giá thu gom đồ cũ/không dùng nữa.
const affiliatePoimitsu = AffiliateProgram(
  id: 'a8-poimitsu',
  title: 'Thu gom đồ cũ ぽいみつ (不用品回収)',
  description:
      'Khi chuyển nhà hoặc dọn đồ cồng kềnh như tủ lạnh, máy giặt, sofa: yêu cầu báo giá thu gom để so sánh trước khi quyết định.',
  ctaLabel: 'Yêu cầu báo giá',
  url: 'https://px.a8.net/svt/ejp?a8mat=4BGO4E+7OUL2Q+5Y1K+5YJRM',
  pixelUrl: 'https://www19.a8.net/0.gif?a8mat=4BGO4E+7OUL2Q+5Y1K+5YJRM',
);

/// 即モバ — SIM không cần thẻ tín dụng, thanh toán tại combini.
const affiliateSokumoba = AffiliateProgram(
  id: 'a8-sokumoba',
  title: 'SIM 即モバ — không cần thẻ tín dụng',
  description:
      'Phù hợp khi bạn chưa có thẻ tín dụng tại Nhật: có thể thanh toán tại cửa hàng tiện lợi (combini). Kiểm tra gói cước và giấy tờ cần thiết trước khi đăng ký.',
  ctaLabel: 'Xem SIM 即モバ',
  url: 'https://px.a8.net/svt/ejp?a8mat=4GT7ZL+D8W8C2+5XO8+5ZEMQ',
  pixelUrl: 'https://www10.a8.net/0.gif?a8mat=4GT7ZL+D8W8C2+5XO8+5ZEMQ',
);

/// Cross eSIM — eSIM dùng tại Nhật.
const affiliateCrossEsim = AffiliateProgram(
  id: 'a8-cross-esim',
  title: 'Cross eSIM tại Nhật',
  description:
      'eSIM kích hoạt online, tiện khi điện thoại hỗ trợ eSIM và bạn cần mạng nhanh khi mới sang Nhật hoặc đi lại. Kiểm tra máy có tương thích eSIM không nhé.',
  ctaLabel: 'Xem Cross eSIM',
  url: 'https://px.a8.net/svt/ejp?a8mat=4GT7ZL+DOYXO2+2W74+NTJWY',
  pixelUrl: 'https://www14.a8.net/0.gif?a8mat=4GT7ZL+DOYXO2+2W74+NTJWY',
);

/// XROSS HOUSE — nhà ở chia sẻ (share house) tại Nhật.
const affiliateXrossHouse = AffiliateProgram(
  id: 'a8-xross-house',
  title: 'XROSS HOUSE — share house tại Nhật',
  description:
      'Ở ghép share house giúp giảm chi phí ban đầu khi mới sang Nhật và dễ làm quen bạn mới. Xem khu vực, tiền nhà và điều kiện vào ở trên trang đối tác.',
  ctaLabel: 'Xem XROSS HOUSE',
  url: 'https://px.a8.net/svt/ejp?a8mat=4GT7ZL+DQR8HE+4EZ2+BZO4I',
  pixelUrl: 'https://www14.a8.net/0.gif?a8mat=4GT7ZL+DQR8HE+4EZ2+BZO4I',
);

/// オークハウス — share house tại Nhật.
const affiliateOakhouse = AffiliateProgram(
  id: 'a8-oakhouse',
  title: 'オークハウス — share house tại Nhật',
  description:
      'Thêm lựa chọn share house để so sánh vị trí, tiền nhà và tiện ích chung trước khi quyết định nơi ở tại Nhật.',
  ctaLabel: 'Xem オークハウス',
  url: 'https://px.a8.net/svt/ejp?a8mat=4GT7ZL+DA33JM+41A0+5YJRM',
  pixelUrl: 'https://www17.a8.net/0.gif?a8mat=4GT7ZL+DA33JM+41A0+5YJRM',
);

/// italki — học ngoại ngữ 1 kèm 1 với giáo viên.
const affiliateItalki = AffiliateProgram(
  id: 'a8-italki',
  title: 'italki — học 1 kèm 1 với giáo viên',
  description:
      'Luyện nói tiếng Nhật hoặc tiếng Trung trực tiếp với giáo viên theo lịch của bạn, bổ sung cho lộ trình JLPT/HSK trên MINAMI.',
  ctaLabel: 'Xem giáo viên italki',
  url: 'https://px.a8.net/svt/ejp?a8mat=4GT7ZL+DTQEIA+5NSE+5YRHE',
  pixelUrl: 'https://www19.a8.net/0.gif?a8mat=4GT7ZL+DTQEIA+5NSE+5YRHE',
);

/// All A8 programs currently integrated into MINAMI.
const affiliatePrograms = <AffiliateProgram>[
  affiliateDrivingCamp,
  affiliateRakutenMobile,
  affiliateAuHikari,
  affiliateSoftBankAir,
  affiliatePoimitsu,
  affiliateSokumoba,
  affiliateCrossEsim,
  affiliateXrossHouse,
  affiliateOakhouse,
  affiliateItalki,
];
