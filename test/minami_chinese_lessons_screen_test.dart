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

    // First question: 你好 = Xin chào (option 2).
    await tester.ensureVisible(find.text('Xin chào').first);
    await tester.tap(find.text('Xin chào').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Câu tiếp theo'));
    await tester.pumpAndSettle();

    // Second question: 谢谢 = xiè xie (option 1).
    await tester.ensureVisible(find.text('xiè xie').first);
    await tester.tap(find.text('xiè xie').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Câu tiếp theo'));
    await tester.pumpAndSettle();

    // Third question: 再见 = Tạm biệt (option 3).
    await tester.ensureVisible(find.text('Tạm biệt').first);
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
