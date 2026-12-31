import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tu_dien_nhat/features/driving_license/driving_license_screens.dart';
import 'package:tu_dien_nhat/screens/minami_3d_studio_screen.dart';

/// Regression tests for the 01/01/2027 display errors.
///
/// The app root (lib/main.dart) builds a material_ui [MaterialApp], while
/// the driving-license and MINAMI 3D screens still imported the deprecated
/// flutter/material library. Theme-dependent widgets in those screens
/// (cards, chips, text fields) threw during build on the live web build
/// and were replaced by the "Không thể hiển thị màn hình" fallback.
/// These tests therefore pump both screens inside a material_ui
/// [MaterialApp], exactly like production, at desktop and mobile sizes.
Widget _app(Widget home) => MaterialApp(
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF963D43)),
        useMaterial3: true,
        fontFamilyFallback: const ['MinamiCJK', 'sans-serif'],
      ),
      builder: (context, child) => Column(
        children: [
          Expanded(child: child ?? const SizedBox.shrink()),
          const SizedBox(height: 64, child: Center(child: Text('NAV'))),
        ],
      ),
      home: home,
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  for (final size in [const Size(1920, 1080), const Size(390, 844)]) {
    testWidgets('driving home renders fully at $size', (tester) async {
      final errors = <FlutterErrorDetails>[];
      final old = FlutterError.onError;
      FlutterError.onError = errors.add;
      addTearDown(() => FlutterError.onError = old);
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.runAsync(() async {
        await tester.pumpWidget(_app(const DrivingLicenseHomeScreen()));
        await Future<void>.delayed(const Duration(seconds: 2));
      });
      await tester.pump();

      expect(find.textContaining('Chinh phục bằng lái'), findsOneWidget);
      expect(find.text('Không thể hiển thị màn hình'), findsNothing);
      if (size.width > 600) {
        expect(find.text('仮免'), findsOneWidget);
        expect(find.text('本免'), findsOneWidget);
        expect(find.text('原付'), findsOneWidget);
        await tester.scrollUntilVisible(
          find.text('Lịch sử và câu hỏi cần ôn'),
          300,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pump();
        expect(find.text('Lịch sử và câu hỏi cần ôn'), findsOneWidget);
      }
      FlutterError.onError = old;
      expect(errors, isEmpty);
    });

    testWidgets('MINAMI 3D studio renders full form at $size', (tester) async {
      final errors = <FlutterErrorDetails>[];
      final old = FlutterError.onError;
      FlutterError.onError = errors.add;
      addTearDown(() => FlutterError.onError = old);
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(_app(const Minami3DStudioScreen()));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('minami-3d-contact-value')),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('minami-3d-notes')), findsOneWidget);
      expect(find.text('Link Facebook liên hệ'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('minami-3d-generate-btn')),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(find.text('TẠO MÔ HÌNH 3D'), findsOneWidget);
      expect(find.text('Không thể hiển thị màn hình'), findsNothing);
      FlutterError.onError = old;
      expect(errors, isEmpty);
    });
  }
}
