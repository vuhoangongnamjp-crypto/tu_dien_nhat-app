import 'package:flutter_test/flutter_test.dart';
import 'package:tu_dien_nhat/main.dart';

void main() {
  testWidgets('App loads smoke test', (WidgetTester tester) async {
    await tester.pumpWidget(const JapaneseDictionaryApp());
  });
}
