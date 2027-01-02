import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tu_dien_nhat/services/affiliate_links.dart';
import 'package:tu_dien_nhat/widgets/affiliate_card.dart';

void main() {
  group('affiliate link constants', () {
    test('all programs use exact A8 text links and pixels', () {
      expect(affiliateDrivingCamp.url,
          'https://px.a8.net/svt/ejp?a8mat=45K45A+DXB04Y+2C9M+699KI');
      expect(affiliateDrivingCamp.pixelUrl,
          'https://www11.a8.net/0.gif?a8mat=45K45A+DXB04Y+2C9M+699KI');
      expect(affiliateRakutenMobile.url,
          'https://px.a8.net/svt/ejp?a8mat=4B3R35+54KEB6+5W58+5YJRM');
      expect(affiliateRakutenMobile.pixelUrl,
          'https://www19.a8.net/0.gif?a8mat=4B3R35+54KEB6+5W58+5YJRM');
      expect(affiliateAuHikari.url,
          'https://px.a8.net/svt/ejp?a8mat=4554G3+276O8I+42Y0+5YJRM');
      expect(affiliateAuHikari.pixelUrl,
          'https://www15.a8.net/0.gif?a8mat=4554G3+276O8I+42Y0+5YJRM');
      expect(affiliateSoftBankAir.url,
          'https://px.a8.net/svt/ejp?a8mat=3ZMBUR+8TXHTE+4MTU+5YJRM');
      expect(affiliateSoftBankAir.pixelUrl,
          'https://www12.a8.net/0.gif?a8mat=3ZMBUR+8TXHTE+4MTU+5YJRM');
      expect(affiliateSoftBankAir.title, 'SoftBank Air (wifi con chó)');
      expect(affiliateSoftBankAir.description, contains('wifi con chó'));
      expect(affiliateSoftBankAir.description, contains('cắm điện là dùng ngay'));
      expect(affiliateSoftBankAir.ctaLabel, 'Xem wifi con chó');
      expect(affiliatePoimitsu.url,
          'https://px.a8.net/svt/ejp?a8mat=4BGO4E+7OUL2Q+5Y1K+5YJRM');
      expect(affiliatePoimitsu.pixelUrl,
          'https://www19.a8.net/0.gif?a8mat=4BGO4E+7OUL2Q+5Y1K+5YJRM');
      expect(affiliateSokumoba.url,
          'https://px.a8.net/svt/ejp?a8mat=4GT7ZL+D8W8C2+5XO8+5ZEMQ');
      expect(affiliateCrossEsim.url,
          'https://px.a8.net/svt/ejp?a8mat=4GT7ZL+DOYXO2+2W74+NTJWY');
      expect(affiliateXrossHouse.url,
          'https://px.a8.net/svt/ejp?a8mat=4GT7ZL+DQR8HE+4EZ2+BZO4I');
      expect(affiliateXrossHouse.title, contains('XROSS HOUSE'));
      expect(affiliateOakhouse.url,
          'https://px.a8.net/svt/ejp?a8mat=4GT7ZL+DA33JM+41A0+5YJRM');
      expect(affiliateItalki.url,
          'https://px.a8.net/svt/ejp?a8mat=4GT7ZL+DTQEIA+5NSE+5YRHE');
      expect(affiliatePrograms, hasLength(10));
      for (final program in affiliatePrograms) {
        expect(Uri.parse(program.url).host, 'px.a8.net');
        expect(program.pixelUrl, contains('/0.gif?a8mat='));
        // Same a8mat in link and pixel.
        expect(program.pixelUrl.split('a8mat=').last,
            program.url.split('a8mat=').last);
      }
    });
  });

  testWidgets('cards render PR badge, title, CTA and pixel at 390px',
      (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    Uri? opened;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              for (final program in affiliatePrograms)
                AffiliateCard(
                  program: program,
                  icon: Icons.open_in_new_rounded,
                  onOpen: (uri) async => opened = uri,
                ),
            ],
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('PR・広告 · Liên kết quảng cáo'), findsWidgets);
    expect(find.text(affiliateDrivingCamp.title), findsOneWidget);
    expect(find.text(affiliateDrivingCamp.ctaLabel), findsOneWidget);
    // 1x1 tracking pixel image per rendered card.
    expect(find.byType(Image), findsWidgets);
    expect(tester.takeException(), isNull);

    await tester.tap(find.text(affiliateDrivingCamp.ctaLabel));
    await tester.pump();
    expect(opened.toString(), affiliateDrivingCamp.url);
  });
}
