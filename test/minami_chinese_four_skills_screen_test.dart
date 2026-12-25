import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tu_dien_nhat/screens/minami_chinese_four_skills_screen.dart';

void main() {
  testWidgets('four-skills practice exposes listening, speaking, reading and writing',
      (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: MinamiChineseFourSkillsScreen(
        lessonTitle: 'Bài thử · Chào hỏi',
        vocabulary: [
          {'hanzi': '你好', 'pinyin': 'nǐ hǎo', 'meaningVi': 'xin chào'},
        ],
        examples: [
          {
            'hanzi': '你好！',
            'pinyin': 'Nǐ hǎo!',
            'meaningVi': 'Xin chào!'
          },
        ],
      ),
    ));
    await tester.pump();

    expect(find.text('1. NGHE · 听力'), findsOneWidget);
    expect(find.text('2. NÓI · 口语'), findsOneWidget);
    expect(find.text('3. ĐỌC · 阅读'), findsOneWidget);
    expect(find.text('4. VIẾT · 写作'), findsOneWidget);
    expect(find.text('你好！'), findsWidgets);
    expect(find.byType(TextField), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
