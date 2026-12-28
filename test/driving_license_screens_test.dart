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
    expect(find.textContaining('150 câu luyện tập hiện có'), findsNWidgets(3));
    expect(find.textContaining('Luyện mở rộng 100 câu · đề thi chính thức 95 câu'), findsOneWidget);
    expect(find.textContaining('50 câu · 30 phút'), findsOneWidget);
    expect(find.textContaining('48 câu · 30 phút'), findsOneWidget);
  });

  testWidgets('school finder keeps manual area selection available', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: DrivingSchoolFinderScreen()));
    await tester.pumpAndSettle();
    expect(find.text('Tìm trường lái xe'), findsOneWidget);
    expect(find.text('HOẶC CHỌN KHU VỰC THỦ CÔNG'), findsOneWidget);
    expect(find.text('Tìm trường theo khu vực'), findsOneWidget);
    expect(find.text('Tìm trường gần vị trí hiện tại'), findsOneWidget);
    expect(find.text('ĐĂNG KÝ KHÓA HỌC QUA A8'), findsOneWidget);
    expect(find.textContaining('Liên kết này dùng đúng mã tracking A8 trong bài học 合宿免許'), findsOneWidget);
    final affiliateButton = tester.widget<FilledButton>(
      find.widgetWithText(FilledButton, 'Xem khóa học / đăng ký qua A8'),
    );
    expect(affiliateButton.onPressed, isNotNull,
        reason: 'The exact A8 Gasshuku tracking URL already used in the Japan-life lesson must remain available.');
  });
}
