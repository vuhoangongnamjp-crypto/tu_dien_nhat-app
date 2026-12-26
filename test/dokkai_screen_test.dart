import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tu_dien_nhat/screens/dokkai_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Dokkai screen exposes authored JLPT reading levels', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: DokkaiScreen()));
    await tester.pumpAndSettle();

    expect(find.text('Đọc hiểu N3 (Dokkai)'), findsOneWidget);
    expect(find.widgetWithText(ChoiceChip, 'JLPT N1'), findsOneWidget);
    expect(find.widgetWithText(ChoiceChip, 'JLPT N2'), findsOneWidget);
    expect(find.widgetWithText(ChoiceChip, 'JLPT N3'), findsOneWidget);

    await tester.tap(find.widgetWithText(ChoiceChip, 'JLPT N1'));
    await tester.pumpAndSettle();
    expect(find.text('Đọc hiểu N1 (Dokkai)'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
