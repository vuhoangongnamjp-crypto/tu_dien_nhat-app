import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tu_dien_nhat/screens/minami_bjt_lessons_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('flutter_tts'), (call) async => 1);
  });

  Future<void> loadBjtScreen(WidgetTester tester) async {
    // Warm the real asset bundle outside the widget test's fake-async zone.
    // This avoids intermittent platform-I/O timing failures when each test
    // creates a fresh screen and independently reads the same JSON asset.
    await tester.runAsync(() async {
      await rootBundle.loadString('assets/bjt/business_japanese_lessons.json');
    });
    await tester.pumpWidget(const MaterialApp(home: MinamiBjtLessonsScreen()));
    await tester.pump();
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 250));
    });
    await tester.pump();
    expect(find.byType(ListView), findsOneWidget);
    expect(find.text('BJT · Tiếng Nhật thương mại'), findsOneWidget);
  }

  Future<void> openFirstLesson(WidgetTester tester) async {
    final lesson = find.text('Chào hỏi và giới thiệu trong công ty');

    // Lesson cards are lazily built by ListView. Scroll first so Flutter
    // materializes the off-screen item, then assert and open it.
    final scrollable = find.byType(Scrollable).first;
    await tester.scrollUntilVisible(
      lesson,
      280,
      scrollable: scrollable,
    );
    expect(lesson, findsOneWidget);

    final lessonCard = find.ancestor(
      of: lesson,
      matching: find.byType(ListTile),
    );
    expect(lessonCard, findsOneWidget);
    await tester.ensureVisible(lessonCard);
    await tester.pump();
    // Tap the complete ListTile hit target rather than the title Text alone.
    await tester.tap(lessonCard);
    await tester.pumpAndSettle();

    // Verify the pushed lesson route before querying its lazy content.
    expect(find.text('TỪ VỰNG TRỌNG TÂM · 20 TỪ'), findsOneWidget);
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

    final detailScroll = find.descendant(
      of: find.byType(Scaffold).last,
      matching: find.byType(Scrollable),
    ).first;
    for (final heading in <String>[
      'TỪ VỰNG TRỌNG TÂM · 20 TỪ',
      'NGỮ PHÁP VÀ KÍNH NGỮ',
      'HỘI THOẠI CÔNG SỞ',
      'ĐỌC HIỂU · VĂN BẢN CÔNG VIỆC',
      'LUYỆN TẬP THEO 3 PHẦN BJT',
    ]) {
      await tester.scrollUntilVisible(
        find.text(heading),
        260,
        scrollable: detailScroll,
      );
      expect(find.text(heading), findsOneWidget);
    }
    await tester.scrollUntilVisible(
      find.textContaining('初めまして'),
      260,
      scrollable: detailScroll,
    );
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
      await tester.scrollUntilVisible(
        find.text(option),
        260,
        scrollable: find.descendant(
          of: find.byType(Scaffold).last,
          matching: find.byType(Scrollable),
        ).first,
      );
      await tester.tap(find.text(option));
      await tester.pumpAndSettle();
    }
    await tester.scrollUntilVisible(
      find.text('Nộp bài và xem kết quả'),
      260,
      scrollable: find.descendant(
        of: find.byType(Scaffold).last,
        matching: find.byType(Scrollable),
      ).first,
    );
    await tester.tap(find.text('Nộp bài và xem kết quả'));
    await tester.pumpAndSettle();

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getStringList('minami_bjt_lessons_completed_v1'), contains('bjt-01'));
    expect(find.text('Đã lưu tiến độ hoàn thành bài học.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
