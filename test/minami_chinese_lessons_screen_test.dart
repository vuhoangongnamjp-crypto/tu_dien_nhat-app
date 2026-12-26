import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tu_dien_nhat/screens/minami_chinese_lessons_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('Chinese lessons screen shows the HSK 1-6 learning path', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: MinamiChineseLessonsScreen()));
    await tester.pump();
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 500));
    });
    await tester.pumpAndSettle();
    expect(find.text('Học tiếng Trung'), findsOneWidget);
    expect(find.text('Lộ trình tiếng Trung cơ bản'), findsOneWidget);
    expect(find.text('HSK 1–6 · 120 bài học · Chữ Hán giản thể · Giải thích tiếng Việt'), findsOneWidget);
    expect(find.text('HSK 1'), findsOneWidget);
    expect(find.text('HSK 6'), findsOneWidget);
    expect(find.text('Bài 1 · Chào hỏi'), findsOneWidget);
    expect(find.text('Bài 2 · Giới thiệu bản thân'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Bài 20 · Ôn tập giao tiếp HSK 1'), 250);
    await tester.pumpAndSettle();
    expect(find.text('Bài 20 · Ôn tập giao tiếp HSK 1'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('HSK selector loads authored lessons for later levels', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: MinamiChineseLessonsScreen()));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ChoiceChip, 'HSK 3'));
    await tester.pump();
    // AssetBundle reads use asynchronous platform I/O. Let the pending asset
    // request complete outside the widget test's fake-async clock.
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 100));
    });
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Bài 20 · Họp nhóm và đưa ra quyết định'), 250);
    await tester.pumpAndSettle();
    expect(find.text('Bài 20 · Họp nhóm và đưa ra quyết định'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Home can open Chinese lessons directly at a selected HSK level', (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: MinamiChineseLessonsScreen(initialLevel: 3),
    ));
    await tester.pump();
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 100));
    });
    await tester.pumpAndSettle();
    expect(find.widgetWithText(ChoiceChip, 'HSK 3'), findsOneWidget);
    final selectedHsk3 = tester.widget<ChoiceChip>(
      find.widgetWithText(ChoiceChip, 'HSK 3'),
    );
    expect(selectedHsk3.selected, isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('A lesson displays Hanzi, Pinyin, Vietnamese and exercises', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: MinamiChineseLessonsScreen()));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Bài 1 · Chào hỏi'));
    await tester.pumpAndSettle();
    expect(find.text('你好'), findsOneWidget);
    expect(find.textContaining('nǐ hǎo'), findsOneWidget);
    expect(find.textContaining('xin chào'), findsAtLeastNWidgets(1));
    await tester.scrollUntilVisible(find.text('LUYỆN TẬP'), 250);
    await tester.pumpAndSettle();
    expect(find.text('LUYỆN TẬP'), findsOneWidget);
    expect(find.text('你好 có nghĩa là gì?'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('HSK 3 lesson displays grammar notes separately', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: MinamiChineseLessonsScreen()));
    await tester.pump();
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 500));
    });
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ChoiceChip, 'HSK 3'));
    await tester.pump();
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 500));
    });
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Bài 20 · Họp nhóm và đưa ra quyết định'), 250);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Bài 20 · Họp nhóm và đưa ra quyết định'));
    await tester.pumpAndSettle();
    expect(find.text('NGỮ PHÁP TRỌNG TÂM'), findsOneWidget);
    expect(find.textContaining('首先…其次…最后…'), findsOneWidget);
    expect(find.textContaining('对…来说'), findsOneWidget);
    expect(find.textContaining('如果…就…'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Completing all correct answers persists legacy progress key', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: MinamiChineseLessonsScreen()));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Bài 1 · Chào hỏi'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('你好 có nghĩa là gì?'), 250);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Xin chào').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Câu tiếp theo'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Pinyin nào đúng với 谢谢?'), 250);
    await tester.pumpAndSettle();
    await tester.tap(find.text('xiè xie').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Câu tiếp theo'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('再见 có nghĩa là gì?'), 250);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tạm biệt').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Xem kết quả'));
    await tester.pumpAndSettle();
    expect(find.text('Kết quả: 3/3'), findsOneWidget);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getStringList('minami_chinese_lessons_completed_v1'), contains('zh-basic-01'));
    expect(tester.takeException(), isNull);
  });

  testWidgets('Legacy completed IDs remain readable', (tester) async {
    SharedPreferences.setMockInitialValues({
      'minami_chinese_lessons_completed_v1': ['zh-basic-01', 'zh-basic-04'],
    });
    await tester.pumpWidget(const MaterialApp(home: MinamiChineseLessonsScreen()));
    await tester.pumpAndSettle();
    expect(find.text('Bài 1 · Chào hỏi'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Bài 4 · Gia đình'), 250);
    await tester.pumpAndSettle();
    expect(find.text('Bài 4 · Gia đình'), findsOneWidget);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getStringList('minami_chinese_lessons_completed_v1'), containsAll(['zh-basic-01', 'zh-basic-04']));
  });
}
