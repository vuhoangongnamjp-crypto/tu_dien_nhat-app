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
    expect(find.text('Lộ trình tiếng Trung HSK 1–9'), findsOneWidget);
    expect(find.text('HSK 1–6 · Chữ Hán giản thể · Giải thích tiếng Việt'), findsOneWidget);
    expect(find.text('HSK 1'), findsOneWidget);
    expect(find.text('HSK 6'), findsOneWidget);
    expect(find.text('Bài 1 · Chào hỏi'), findsOneWidget);
    expect(find.text('Bài 2 · Giới thiệu bản thân'), findsOneWidget);
    expect(find.text('Bài 3 · Số đếm cơ bản'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Bài 4 · Gia đình'), 250);
    await tester.pumpAndSettle();
    expect(find.text('Bài 4 · Gia đình'), findsOneWidget);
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
    expect(find.text('NGỮ PHÁP TRỌNG TÂM'), findsOneWidget);
    expect(find.textContaining('你好 / 您好'), findsOneWidget);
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

    const answers = <(String, String)>[
      ('你好 có nghĩa là gì?', 'Xin chào'),
      ('Pinyin nào đúng với 谢谢?', 'xiè xie'),
      ('再见 có nghĩa là gì?', 'Tạm biệt'),
      ('Chọn nghĩa đúng của 辛苦了.', 'vất vả rồi'),
      ('Chọn nghĩa đúng của 慢走.', 'đi thong thả nhé'),
      ('Chọn nghĩa đúng của 请进.', 'mời vào'),
      ('Chọn nghĩa đúng của 请坐.', 'mời ngồi'),
      ('Chọn nghĩa đúng của 打扰了.', 'xin phép làm phiền'),
    ];

    for (var i = 0; i < answers.length; i++) {
      await tester.scrollUntilVisible(find.text(answers[i].$1), 250);
      await tester.pumpAndSettle();
      await tester.tap(find.text(answers[i].$2).first);
      await tester.pumpAndSettle();
      if (i < answers.length - 1) {
        await tester.tap(find.text('Câu tiếp theo'));
        await tester.pumpAndSettle();
      }
    }

    await tester.tap(find.text('Xem kết quả'));
    await tester.pumpAndSettle();
    expect(find.text('Kết quả: 8/8'), findsOneWidget);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getStringList('minami_chinese_lessons_completed_v1'), contains('zh-basic-01'));
    expect(tester.takeException(), isNull);
  });

  testWidgets('HSK 7-9 selectors load four advanced lessons and retain legacy progress', (tester) async {
    SharedPreferences.setMockInitialValues({
      'minami_chinese_lessons_completed_v1': ['zh-basic-01'],
    });
    await tester.pumpWidget(const MaterialApp(
      home: MinamiChineseLessonsScreen(initialLevel: 7),
    ));
    await tester.pumpAndSettle();
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 100));
    });
    await tester.pumpAndSettle();
    expect(find.text('HSK 7: đã hoàn thành 0/4 bài'), findsOneWidget);

    for (final level in [8, 9]) {
      await tester.tap(find.widgetWithText(ChoiceChip, 'HSK $level'));
      await tester.pump();
      await tester.runAsync(() async {
        await Future<void>.delayed(const Duration(milliseconds: 100));
      });
      await tester.pumpAndSettle();
      expect(find.text('HSK $level: đã hoàn thành 0/4 bài'), findsOneWidget);
    }

    final prefs = await SharedPreferences.getInstance();
    expect(
      prefs.getStringList('minami_chinese_lessons_completed_v1'),
      contains('zh-basic-01'),
    );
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

  testWidgets('HSK 7–9 shows twenty lessons per internal stage and review checkpoints', (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: MinamiChineseLessonsScreen(initialLevel: 7),
    ));
    await tester.pump();
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 150));
    });
    await tester.pumpAndSettle();
    expect(find.textContaining('HSK 7–9 là dải nâng cao chung'), findsOneWidget);
    expect(find.text('Bài 1 · Từ vựng nâng cao · Nhóm A'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Bài 20 · Từ vựng nâng cao · Chặng 20'), 300,
    );
    await tester.pumpAndSettle();
    expect(find.text('Bài 20 · Từ vựng nâng cao · Chặng 20'), findsOneWidget);
    expect(find.textContaining('Có kiểm tra tổng hợp'), findsAtLeastNWidgets(1));
    expect(tester.takeException(), isNull);
    await tester.scrollUntilVisible(
      find.widgetWithText(ChoiceChip, 'HSK 8'), 250,
    );
    await tester.tap(find.widgetWithText(ChoiceChip, 'HSK 8'));
    await tester.pump();
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 150));
    });
    await tester.pumpAndSettle();
    expect(find.text('Bài 1 · Từ vựng nâng cao · Nhóm J'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });


}
