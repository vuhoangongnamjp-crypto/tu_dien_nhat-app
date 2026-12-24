import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tu_dien_nhat/screens/minami_chinese_lessons_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('Chinese lessons screen shows the learning path', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: MinamiChineseLessonsScreen()),
    );
    await tester.pumpAndSettle();

    expect(find.text('Học tiếng Trung'), findsOneWidget);
    expect(find.text('Lộ trình tiếng Trung cơ bản'), findsOneWidget);
    expect(find.text('Bài 1 · Chào hỏi'), findsOneWidget);
    expect(find.text('Bài 2 · Giới thiệu bản thân'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('A lesson displays Hanzi, Pinyin, Vietnamese and exercises',
      (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: MinamiChineseLessonsScreen()),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Bài 1 · Chào hỏi'));
    await tester.pumpAndSettle();

    expect(find.text('你好'), findsOneWidget);
    expect(find.textContaining('nǐ hǎo'), findsOneWidget);
    expect(find.textContaining('xin chào'), findsAtLeastNWidgets(1));

    // The lesson is intentionally scrollable; reveal the exercise section
    // before asserting it exists in the lazily built ListView.
    await tester.scrollUntilVisible(find.text('LUYỆN TẬP'), 250);
    await tester.pumpAndSettle();
    expect(find.text('LUYỆN TẬP'), findsOneWidget);
    expect(find.text('你好 có nghĩa là gì?'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Completing all correct answers persists lesson progress',
      (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: MinamiChineseLessonsScreen()),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Bài 1 · Chào hỏi'));
    await tester.pumpAndSettle();

    // Reveal each question in the scrollable lesson before selecting answers.
    await tester.scrollUntilVisible(
        find.text('你好 có nghĩa là gì?'), 250);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Xin chào').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Câu tiếp theo'));
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
        find.text('Pinyin nào đúng với 谢谢?'), 250);
    await tester.pumpAndSettle();
    await tester.tap(find.text('xiè xie').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Câu tiếp theo'));
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
        find.text('再见 có nghĩa là gì?'), 250);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tạm biệt').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Xem kết quả'));
    await tester.pumpAndSettle();

    expect(find.text('Kết quả: 3/3'), findsOneWidget);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getStringList('minami_chinese_lessons_completed_v1'),
        contains('zh-basic-01'));
    expect(tester.takeException(), isNull);
  });
}
