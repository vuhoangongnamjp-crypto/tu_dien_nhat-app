import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tu_dien_nhat/features/driving_license/driving_license_screens.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('driving-license home loads topic lessons without errors', (tester) async {
    // Warm the JSON asset outside the widget test fake-async zone so the
    // FutureBuilder can resolve without waiting on an indeterminate spinner.
    await tester.runAsync(() async {
      await rootBundle.loadString('assets/driving_license/sample_questions.json');
    });

    await tester.pumpWidget(const MaterialApp(home: DrivingLicenseHomeScreen()));
    await tester.pump();
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 100));
    });
    await tester.pump();

    expect(find.text('Học bằng lái xe Nhật Bản'), findsOneWidget);
    final topicHeading = find.text('BÀI HỌC THEO CHỦ ĐỀ');
    await tester.scrollUntilVisible(topicHeading, 240);
    expect(topicHeading, findsOneWidget);
    for (final topic in <String>[
      'Người đi bộ và giao lộ',
      'Tốc độ và khoảng cách',
      'Xe máy và 原付',
      'Đi qua bên cạnh xe đạp',
      'Lái xe ban đêm, thời tiết xấu',
      'Tai nạn và khẩn cấp',
    ]) {
      final topicFinder = find.text(topic);
      await tester.scrollUntilVisible(topicFinder, 240);
      expect(topicFinder, findsOneWidget, reason: 'Topic lesson "$topic" should be available.');
    }
    expect(tester.takeException(), isNull);
  });
}
