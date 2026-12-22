import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tu_dien_nhat/main.dart';

void main() {
  testWidgets('App loads home screen with dictionary and interpreter entries',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      const JapaneseDictionaryApp(enableSocialAutoInit: false),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.byType(DictionaryHomeScreen), findsOneWidget);
    expect(find.byTooltip('Máy phiên dịch 2 chiều (Việt ⇄ Nhật / Trung)'),
        findsOneWidget);
    expect(find.byTooltip('Từ điển MINAMI tổng hợp'), findsOneWidget);
    expect(find.byTooltip('Từ điển tiếng Trung – Việt'), findsOneWidget);
    expect(find.byTooltip('Mạng xã hội học tiếng Nhật'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Error fallback widget renders cleanly without grey screen',
      (WidgetTester tester) async {
    final originalBuilder = ErrorWidget.builder;
    addTearDown(() => ErrorWidget.builder = originalBuilder);

    installMinamiErrorHandlers();
    final built = ErrorWidget.builder(
      FlutterErrorDetails(exception: StateError('Boom')),
    );
    expect(built, isA<MinamiErrorFallbackWidget>());

    await tester.pumpWidget(MaterialApp(home: built));
    expect(find.text('Không thể hiển thị màn hình'), findsOneWidget);
    expect(find.text('Quay lại'), findsOneWidget);
    expect(find.text('Trang chủ'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Unknown route falls back cleanly to DictionaryHomeScreen',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      const JapaneseDictionaryApp(enableSocialAutoInit: false),
    );
    minamiNavigatorKey.currentState?.pushReplacementNamed('/some-unknown-path');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));

    expect(find.byType(DictionaryHomeScreen), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
