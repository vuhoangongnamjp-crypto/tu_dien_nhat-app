import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tu_dien_nhat/screens/minami_bjt_lessons_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<void> loadBjtScreen(WidgetTester tester) async {
    await tester.pumpWidget(const MaterialApp(home: MinamiBjtLessonsScreen()));
    await tester.pump();
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 250));
    });
    // Advance a bounded frame instead of pumpAndSettle: the page contains
    // scrollable/animated material widgets that need not become idle.
    await tester.pump(const Duration(milliseconds: 400));
  }

  Future<void> openFirstLesson(WidgetTester tester) async {
    final lesson = find.text('Chào hỏi và giới thiệu trong công ty');

    // Wait for the FutureBuilder to replace its loading state. Use the hero
    // copy near the top of the loaded page rather than a lower section title:
    // that title may not be built yet by ListView's lazy child delegate.
    final loadedHero = find.text('Tiếng Nhật dùng được\nngay tại nơi làm việc.');
    var attempts = 0;
    while (loadedHero.evaluate().isEmpty && attempts < 50) {
      await tester.pump(const Duration(milliseconds: 100));
      attempts++;
    }
    expect(loadedHero, findsOneWidget);

    final scrollable = find.byType(Scrollable).first;
    await tester.scrollUntilVisible(
      lesson,
      280,
      scrollable: scrollable,
    );
    expect(lesson, findsOneWidget);

    await tester.ensureVisible(lesson);
    await tester.pump();
    await tester.tap(lesson);
    await tester.pump(const Duration(milliseconds: 450));
  }

  testWidgets('BJT learning path loads original business Japanese lessons', (tester) async {
    await loadBjtScreen(tester);

    expect(find.text('BJT · Tiếng Nhật thương mại'), findsOneWidget);
    expect(find.text('BA KỸ NĂNG THEO ĐỊNH DẠNG BJT'), findsOneWidget);
    expect(find.text('0/12 bài'), findsOneWidget);

    for (final title in <String>[
      'Chào hỏi và giới thiệu trong công ty',
      'Xử lý sự cố và điều chỉnh kế hoạch',
      'Nhân sự, tuyển dụng và đánh giá',
    ]) {
      await tester.scrollUntilVisible(
        find.text(title),
        280,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text(title), findsOneWidget);
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('BJT lesson shows vocabulary, honorific grammar, dialogue and practice', (tester) async {
    await loadBjtScreen(tester);
    await openFirstLesson(tester);

    expect(find.textContaining('TỪ VỰNG TRỌNG TÂM · 20 TỪ'), findsOneWidget);
    expect(find.text('NGỮ PHÁP VÀ KÍNH NGỮ'), findsOneWidget);
    expect(find.text('HỘI THOẠI CÔNG SỞ'), findsOneWidget);
    expect(find.text('ĐỌC HIỂU · VĂN BẢN CÔNG VIỆC'), findsOneWidget);
    expect(find.text('LUYỆN TẬP THEO 3 PHẦN BJT'), findsOneWidget);
    expect(find.textContaining('初めまして'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('BJT completion is saved only after all answers are correct', (tester) async {
    await loadBjtScreen(tester);
    await openFirstLesson(tester);

    final options = <String>[
      '海外営業',
      '今後の協力を約束する',
      'リンさんは本日着任した',
    ];
    for (final option in options) {
      await tester.ensureVisible(find.text(option));
      await tester.tap(find.text(option));
      await tester.pump(const Duration(milliseconds: 120));
    }
    await tester.ensureVisible(find.text('Nộp bài và xem kết quả'));
    await tester.tap(find.text('Nộp bài và xem kết quả'));
    await tester.pump(const Duration(milliseconds: 250));

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getStringList('minami_bjt_lessons_completed_v1'), contains('bjt-01'));
    expect(find.text('Đã lưu tiến độ hoàn thành bài học.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
