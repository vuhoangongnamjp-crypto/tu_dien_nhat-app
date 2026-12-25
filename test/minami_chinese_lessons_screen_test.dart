import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tu_dien_nhat/screens/minami_chinese_lessons_screen.dart';

Future<void> _pumpUntilLevelReady(WidgetTester tester, int level) async {
  final loading = find.text('Đang tải nội dung HSK ' + level.toString() + '…');
  for (var attempt = 0; attempt < 100; attempt++) {
    if (loading.evaluate().isEmpty) return;
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await tester.pump();
  }
  expect(loading, findsNothing,
      reason: 'HSK $level asset loading did not finish within 2 seconds');
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('Chinese lessons screen shows the HSK 1-6 learning path', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: MinamiChineseLessonsScreen()));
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

  testWidgets('HSK 2 shows four lessons and keeps the remaining roadmap locked', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: MinamiChineseLessonsScreen()));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ChoiceChip, 'HSK 2'));
    await tester.pump();
    await _pumpUntilLevelReady(tester, 2);
    await tester.scrollUntilVisible(find.text('Bài 1 · Thói quen hằng ngày'), 250);
    await tester.pumpAndSettle();
    expect(find.text('Bài 1 · Thói quen hằng ngày'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Bài 4 · Mô tả ngoại hình'), 250);
    await tester.pumpAndSettle();
    expect(find.text('Bài 4 · Mô tả ngoại hình'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Bài 5 · Tính cách và cảm xúc'), 250);
    await tester.pumpAndSettle();
    expect(find.text('Bài 5 · Tính cách và cảm xúc'), findsOneWidget);
    expect(find.text('Nội dung đang biên soạn'), findsAtLeastNWidgets(1));
    expect(tester.takeException(), isNull);
  });

  testWidgets('HSK 2 lesson opens and saves completion with the legacy progress key', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: MinamiChineseLessonsScreen()));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ChoiceChip, 'HSK 2'));
    await _pumpUntilVisible(tester, find.textContaining('HSK 2: đã hoàn thành'));
    await tester.scrollUntilVisible(find.text('Bài 1 · Thói quen hằng ngày'), 250);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Bài 1 · Thói quen hằng ngày'));
    await tester.pumpAndSettle();
    expect(find.text('起床'), findsOneWidget);
    expect(find.textContaining('qǐchuáng'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('起床 có nghĩa là gì?'), 250);
    await tester.pumpAndSettle();
    await tester.tap(find.text('thức dậy'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Câu tiếp theo'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('早上 chỉ thời điểm nào?'), 250);
    await tester.pumpAndSettle();
    await tester.tap(find.text('buổi sáng'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Câu tiếp theo'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Pinyin nào đúng với 休息?'), 250);
    await tester.pumpAndSettle();
    await tester.tap(find.text('xiūxi'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Xem kết quả'));
    await tester.pumpAndSettle();
    expect(find.text('Kết quả: 3/3'), findsOneWidget);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getStringList('minami_chinese_lessons_completed_v1'), contains('zh-hsk2-01'));
    expect(tester.takeException(), isNull);
  });

  testWidgets('HSK 3-6 retain twenty roadmap slots without lesson content', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: MinamiChineseLessonsScreen()));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ChoiceChip, 'HSK 3'));
    await tester.pump();
    await _pumpUntilLevelReady(tester, 3);
    expect(find.textContaining('HSK 3: 20 bài'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Bài 20 · Ôn tập giao tiếp HSK 3'), 250);
    await tester.pumpAndSettle();
    expect(find.text('Bài 20 · Ôn tập giao tiếp HSK 3'), findsOneWidget);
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
