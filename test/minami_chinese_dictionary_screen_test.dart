import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tu_dien_nhat/screens/minami_chinese_dictionary_screen.dart';

void main() {
  testWidgets('Chinese dictionary screen opens without downloading data', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: MinamiChineseDictionaryScreen()));
    expect(find.text('Từ điển Trung – Việt'), findsOneWidget);
    expect(find.text('Tra từ điển'), findsOneWidget);
    expect(find.byType(TextField), findsOneWidget);
    expect(find.textContaining('CC-CEDICT'), findsNWidgets(2));
  });
}
