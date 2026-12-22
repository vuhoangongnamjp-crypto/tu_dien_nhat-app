import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tu_dien_nhat/screens/chinese_vietnamese_reader_screen.dart';

void main() {
  testWidgets('Chinese-Vietnamese bilingual reader renders both text areas',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: ChineseVietnameseReaderScreen()),
    );

    expect(find.text('Trình đọc song ngữ Trung – Việt'), findsOneWidget);
    expect(find.text('Tiếng Trung (普通话)'), findsOneWidget);
    expect(find.text('Tiếng Việt'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Chỉ đọc tiếng Việt'),
      250,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.byType(FilledButton), findsOneWidget);
    expect(find.byType(OutlinedButton), findsNWidgets(2));
    expect(find.byType(TextField), findsNWidgets(2));
  });
}
