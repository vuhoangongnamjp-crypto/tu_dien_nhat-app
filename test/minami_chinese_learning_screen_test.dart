import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tu_dien_nhat/screens/minami_chinese_learning_screen.dart';

void main() {
  testWidgets('Chinese learning screen shows HSK 2.0 starter vocabulary',
      (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: MinamiChineseLearningScreen()),
    );

    expect(find.text('MINAMI · Học tiếng Trung'), findsOneWidget);
    expect(find.text('HSK 2.0'), findsOneWidget);
    expect(find.text('你好'), findsOneWidget);
    expect(find.text('nǐ hǎo'), findsOneWidget);
    expect(find.text('Học từ vựng từng bước, bằng tiếng Việt'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Chinese learning switches to separate HSK 3.0 placeholder',
      (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: MinamiChineseLearningScreen()),
    );

    await tester.tap(find.text('HSK 3.0'));
    await tester.pumpAndSettle();

    expect(find.text('Bộ dữ liệu HSK 3.0 đang được chuẩn bị'), findsOneWidget);
    expect(find.text('你好'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Chinese learning reveals Vietnamese meaning and example',
      (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: MinamiChineseLearningScreen()),
    );

    await tester.tap(find.text('Xem nghĩa & ví dụ'));
    await tester.pump();

    expect(find.text('xin chào'), findsOneWidget);
    expect(find.text('Ví dụ: 你好！'), findsOneWidget);
    expect(find.text('Xin chào!'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
