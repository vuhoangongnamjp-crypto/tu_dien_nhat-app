import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tu_dien_nhat/screens/minami_japanese_four_skills_screen.dart';

void main() {
  testWidgets('Japanese reading practice exposes all four skills', (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: MinamiJapaneseFourSkillsScreen(
        level: 'N3',
        title: '駅前の新しい自転車置き場',
        passage: '駅の前には、新しい自転車置き場があります。',
        translation: 'Trước nhà ga có một bãi để xe đạp mới.',
      ),
    ));
    await tester.pump();

    for (final heading in [
      '1. NGHE · 聴解',
      '2. NÓI · 会話・発話',
      '3. ĐỌC · 読解',
      '4. VIẾT · 作文',
    ]) {
      await tester.scrollUntilVisible(find.text(heading), 250);
      expect(find.text(heading), findsOneWidget);
    }
    await tester.scrollUntilVisible(find.byType(TextField), 250);
    expect(find.byType(TextField), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
