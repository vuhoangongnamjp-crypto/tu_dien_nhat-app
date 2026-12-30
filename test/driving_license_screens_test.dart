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
    expect(find.textContaining('300 câu luyện tập hiện có'), findsOneWidget);
    expect(find.textContaining('600 câu luyện tập hiện có'), findsOneWidget);
    expect(find.textContaining('288 câu luyện tập hiện có'), findsOneWidget);
    expect(find.textContaining('Luyện mở rộng 100 câu · đề thi chính thức 95 câu'), findsOneWidget);
    expect(find.textContaining('50 câu · 30 phút'), findsOneWidget);
    expect(find.textContaining('48 câu · 30 phút'), findsOneWidget);
    expect(find.text('BÀI HỌC THEO CHỦ ĐỀ'), findsOneWidget);
    for (final topic in <String>[
      'Người đi bộ và giao lộ',
      'Tốc độ và khoảng cách',
      'Xe máy và 原付',
      'Đi qua bên cạnh xe đạp',
      'Lái xe ban đêm, thời tiết xấu',
      'Tai nạn và khẩn cấp',
    ]) {
      expect(find.text(topic), findsOneWidget, reason: 'Topic lesson "$topic" should load with the driving-license home screen.');
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('karimen practice selects a 50-question attempt', (tester) async {
    await tester.pumpWidget(MaterialApp(home: DrivingLicenseExamScreen(
      category: 'karimen', storage: createDrivingLicenseStorage(),
    )));
    await tester.pumpAndSettle();
    expect(find.text('Câu 1/50'), findsOneWidget);
  });

  testWidgets('honmen practice selects a 100-question extended attempt', (tester) async {
    await tester.pumpWidget(MaterialApp(home: DrivingLicenseExamScreen(
      category: 'honmen', storage: createDrivingLicenseStorage(),
    )));
    await tester.pumpAndSettle();
    expect(find.text('Câu 1/100'), findsOneWidget);
  });

  testWidgets('gentsuki practice selects a 48-question attempt', (tester) async {
    await tester.pumpWidget(MaterialApp(home: DrivingLicenseExamScreen(
      category: 'gentsuki', storage: createDrivingLicenseStorage(),
    )));
    await tester.pumpAndSettle();
    expect(find.text('Câu 1/48'), findsOneWidget);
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
