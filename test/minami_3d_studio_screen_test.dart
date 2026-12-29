import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tu_dien_nhat/screens/minami_3d_studio_screen.dart';

void main() {
  testWidgets('3D studio explains image requirements and waits for an image',
      (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: Minami3DStudioScreen()),
    );

    expect(find.text('MINAMI 3D STUDIO'), findsOneWidget);
    expect(find.text('1. Chọn ảnh người thật'), findsOneWidget);
    expect(find.text('JPG • PNG • WEBP • TIFF'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('TẠO MÔ HÌNH 3D'),
      250,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    expect(find.text('TẠO MÔ HÌNH 3D'), findsOneWidget);
    expect(find.textContaining('Chỉ dùng một ảnh'), findsOneWidget);
    final createButton = tester.widget<FilledButton>(
      find.ancestor(
        of: find.text('TẠO MÔ HÌNH 3D'),
        matching: find.byType(FilledButton),
      ),
    );
    expect(createButton.onPressed, isNull);
    expect(tester.takeException(), isNull);
  });
}
