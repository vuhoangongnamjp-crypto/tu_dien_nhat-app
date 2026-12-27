import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tu_dien_nhat/features/driving_license/driving_license_screens.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('driving-license home exposes the three license categories', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: DrivingLicenseHomeScreen()));
    await tester.pumpAndSettle();
    expect(find.text('Học bằng lái xe Nhật Bản'), findsOneWidget);
    expect(find.text('仮免'), findsOneWidget);
    expect(find.text('本免'), findsOneWidget);
    expect(find.text('原付'), findsOneWidget);
    expect(find.textContaining('12 câu luyện tập hiện có'), findsNWidgets(3));
  });

  testWidgets('school finder keeps manual area selection available', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: DrivingSchoolFinderScreen()));
    await tester.pumpAndSettle();
    expect(find.text('Tìm trường lái xe'), findsOneWidget);
    expect(find.text('HOẶC CHỌN KHU VỰC THỦ CÔNG'), findsOneWidget);
    expect(find.text('Tìm trường theo khu vực'), findsOneWidget);
    expect(find.text('Tìm trường gần vị trí hiện tại'), findsOneWidget);
    expect(find.text('ĐĂNG KÝ KHÓA HỌC QUA A8'), findsOneWidget);
    expect(find.textContaining('Chưa cấu hình link A8 dành riêng cho chương trình bằng lái'), findsOneWidget);
    final affiliateButton = tester.widget<FilledButton>(
      find.widgetWithText(FilledButton, 'Xem khóa học / đăng ký qua A8'),
    );
    expect(affiliateButton.onPressed, isNull,
        reason: 'A8 CTA must stay disabled until the exact driving-school tracking URL is configured.');
  });
}
