import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tu_dien_nhat/features/driving_license/driving_license_screens.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('driving-license home loads topic lessons without errors', (tester) async {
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
    final scrollable = find.byType(Scrollable).first;
    await tester.scrollUntilVisible(topicHeading, 240, scrollable: scrollable);
    expect(topicHeading, findsOneWidget);

    final firstTopic = find.text('Người đi bộ và giao lộ');
    await tester.scrollUntilVisible(firstTopic, 180, scrollable: scrollable);
    expect(firstTopic, findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
