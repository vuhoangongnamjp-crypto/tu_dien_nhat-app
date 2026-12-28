import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tu_dien_nhat/features/affiliate/affiliate_guides.dart';

void main() {
  test('affiliate destinations remain the configured A8 tracking URLs', () {
    expect(minamiDrivingA8Url, startsWith('https://px.a8.net/svt/ejp?a8mat='));
    expect(minamiRakutenA8Url, startsWith('https://px.a8.net/svt/ejp?a8mat='));
    expect(Uri.parse(minamiDrivingA8Url).queryParameters['a8mat'], isNotEmpty);
    expect(Uri.parse(minamiRakutenA8Url).queryParameters['a8mat'], isNotEmpty);
  });

  testWidgets('driving guide shows partner directory and tracked CTA', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: A8DrivingSchoolGuideScreen()));
    expect(find.text('Danh sách trường của đối tác'), findsOneWidget);
    expect(find.text('Tất cả vùng'), findsOneWidget);
    expect(find.text('52 trường trong danh sách của nhà cung cấp'), findsNWidgets(2));
    await tester.tap(find.byType(DropdownButtonFormField<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('九州').last);
    await tester.pumpAndSettle();
    expect(find.text('人吉自動車学校'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Xem khóa học & đăng ký qua A8'), 420, scrollable: find.byType(Scrollable).first);
    expect(find.text('Xem khóa học & đăng ký qua A8'), findsOneWidget);
  });

  testWidgets('SIM guide provides Vietnamese registration instructions', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: RakutenSimGuideScreen()));
    expect(find.text('Hướng dẫn đăng ký SIM Rakuten'), findsOneWidget);
    expect(find.textContaining('在留カード'), findsOneWidget);
    await tester.scrollUntilVisible(find.textContaining('MNP'), 320, scrollable: find.byType(Scrollable).first);
    expect(find.textContaining('MNP'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Giấy tờ xác minh dành cho người nước ngoài'), 420, scrollable: find.byType(Scrollable).first);
    expect(find.text('Giấy tờ xác minh dành cho người nước ngoài'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Xem gói và đăng ký SIM qua liên kết MINAMI'), 420, scrollable: find.byType(Scrollable).first);
    expect(find.text('Xem gói và đăng ký SIM qua liên kết MINAMI'), findsOneWidget);
  });
  testWidgets('new-arrival SIM guide explains resident-card preparation and uses A8', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: RakutenNewArrivalGuideScreen()));
    expect(find.text('SIM cho người mới sang Nhật'), findsOneWidget);
    expect(find.textContaining('在留カード'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Xem gói SIM và đăng ký qua MINAMI'), 320, scrollable: find.byType(Scrollable).first);
    expect(find.text('Xem gói SIM và đăng ký qua MINAMI'), findsOneWidget);
  });

  testWidgets('MNP guide explains one-stop and preserves A8 registration route', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: RakutenMnpGuideScreen()));
    expect(find.text('Chuyển mạng giữ số MNP tại Nhật'), findsOneWidget);
    expect(find.textContaining('MNPワンストップ'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Xem gói SIM và đăng ký qua MINAMI'), 320, scrollable: find.byType(Scrollable).first);
    expect(find.text('Xem gói SIM và đăng ký qua MINAMI'), findsOneWidget);
  });

}
