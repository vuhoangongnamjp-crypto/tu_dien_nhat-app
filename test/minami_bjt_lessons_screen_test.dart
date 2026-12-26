import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tu_dien_nhat/screens/minami_bjt_lessons_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('BJT learning path loads original business Japanese lessons', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: MinamiBjtLessonsScreen()));
    await tester.pump();
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 200));
    });
    await tester.pumpAndSettle();

    expect(find.text('BJT · Tiếng Nhật thương mại'), findsOneWidget);
    expect(find.text('BA KỸ NĂNG THEO ĐỊNH DẠNG BJT'), findsOneWidget);
    expect(find.text('Chào hỏi và giới thiệu trong công ty'), findsOneWidget);
    expect(find.text('Xử lý sự cố và điều chỉnh kế hoạch'), findsOneWidget);
    expect(find.text('Nhân sự, tuyển dụng và đánh giá'), findsOneWidget);
    expect(find.text('0/12 bài'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('BJT lesson shows vocabulary, honorific grammar, dialogue and practice', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: MinamiBjtLessonsScreen()));
    await tester.pump();
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 200));
    });
    await tester.pumpAndSettle();

    await tester.tap(find.text('Chào hỏi và giới thiệu trong công ty'));
    await tester.pumpAndSettle();
    expect(find.textContaining('TỪ VỰNG TRỌNG TÂM · 20 TỪ'), findsOneWidget);
    expect(find.text('NGỮ PHÁP VÀ KÍNH NGỮ'), findsOneWidget);
    expect(find.text('HỘI THOẠI CÔNG SỞ'), findsOneWidget);
    expect(find.text('ĐỌC HIỂU · VĂN BẢN CÔNG VIỆC'), findsOneWidget);
    expect(find.text('LUYỆN TẬP THEO 3 PHẦN BJT'), findsOneWidget);
    expect(find.textContaining('初めまして'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('BJT completion is saved only after all answers are correct', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: MinamiBjtLessonsScreen()));
    await tester.pump();
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 200));
    });
    await tester.pumpAndSettle();
    await tester.tap(find.text('Chào hỏi và giới thiệu trong công ty'));
    await tester.pumpAndSettle();

    final options = <String>['海外営業', '今後の協力を約束する', 'リンさんは本日着任した'];
    for (var i = 0; i < options.length; i++) {
      await tester.ensureVisible(find.text(options[i]));
      await tester.tap(find.text(options[i]));
      await tester.pumpAndSettle();
    }
    await tester.ensureVisible(find.text('Nộp bài và xem kết quả'));
    await tester.tap(find.text('Nộp bài và xem kết quả'));
    await tester.pumpAndSettle();

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getStringList('minami_bjt_lessons_completed_v1'), contains('bjt-01'));
    expect(find.text('Đã lưu tiến độ hoàn thành bài học.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
