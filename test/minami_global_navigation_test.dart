import 'package:material_ui/material_ui.dart';
import 'package:tu_dien_nhat/l10n/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tu_dien_nhat/screens/minami_section_navigation.dart';

void main() {
  testWidgets(
    'global section navigation stays available above pushed feature routes',
    (tester) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final navigatorKey = GlobalKey<NavigatorState>();

      await tester.pumpWidget(
        MaterialApp(
          navigatorKey: navigatorKey,
          locale: const Locale('vi'),
          supportedLocales: const [Locale('vi'), Locale('ja'), Locale('zh', 'CN')],
          localizationsDelegates: const [
            AppLocalizations.delegate,
            ...GlobalMaterialLocalizations.delegates,
          ],
          home: const Scaffold(
            body: Center(child: Text('MINAMI home')),
          ),
          onGenerateRoute: (settings) {
            final uri = Uri.tryParse(settings.name ?? '/') ?? Uri(path: '/');
            final tab = MinamiSectionNavigation.initialIndexForUri(uri);
            return MaterialPageRoute<void>(
              settings: settings,
              builder: (_) => Scaffold(
                appBar: AppBar(title: Text('Section $tab')),
                body: Center(child: Text('Section content $tab')),
              ),
            );
          },
          builder: (context, child) => Column(
            children: [
              Expanded(child: child ?? const SizedBox.shrink()),
              MinamiSectionNavigation(navigatorKey: navigatorKey),
            ],
          ),
        ),
      );
      await tester.pump();

      expect(find.byType(MinamiSectionNavigation), findsOneWidget);
      for (final label in ['Trang chủ', 'Học tập', 'Từ điển', 'Cuộc sống', 'Cá nhân']) {
        expect(find.text(label), findsOneWidget, reason: 'Missing mobile tab: $label');
      }

      navigatorKey.currentState!.push(
        MaterialPageRoute<void>(
          builder: (_) => const Scaffold(
            body: Center(child: Text('Feature deep link detail')),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Feature deep link detail'), findsOneWidget);
      expect(find.byType(MinamiSectionNavigation), findsOneWidget);

      // Every bottom tab must open its own section — especially Cuộc sống
      // (index 3), which must not bounce back to Trang chủ (index 0).
      for (var index = 0; index < 5; index++) {
        await tester.tap(find.byKey(ValueKey('minami-nav-$index')));
        await tester.pumpAndSettle();
        expect(find.text('Section $index'), findsOneWidget,
            reason: 'Tab $index did not open its section');
        expect(find.text('Section content $index'), findsOneWidget);
        expect(minamiSelectedSection.value, index);
      }
      expect(find.byType(MinamiSectionNavigation), findsOneWidget);

      // A shell-level tab change (for example the app-bar search shortcut)
      // must update the persistent bar rather than leaving a stale highlight.
      minamiSelectedSection.value = 2;
      await tester.pump();
      expect(find.byIcon(Icons.search_rounded), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('SNS deep link starts with the matching section selected',
      (tester) async {
    expect(
      MinamiSectionNavigation.initialIndexForUri(
        Uri.parse('https://tudien.nhatnguminami.online/chinese-lessons'),
      ),
      1,
    );
    expect(
      MinamiSectionNavigation.initialIndexForUri(
        Uri.parse('https://tudien.nhatnguminami.online/dictionary-ja?q=食べる'),
      ),
      2,
    );
    expect(
      MinamiSectionNavigation.initialIndexForUri(
        Uri.parse('https://tudien.nhatnguminami.online/driving-license'),
      ),
      3,
    );
    expect(
      MinamiSectionNavigation.initialIndexForUri(
        Uri.parse('https://tudien.nhatnguminami.online/driving-license/'),
      ),
      3,
    );
    expect(
      MinamiSectionNavigation.initialIndexForUri(
        Uri.parse('https://tudien.nhatnguminami.online/social'),
      ),
      4,
    );
    expect(
      MinamiSectionNavigation.initialIndexForUri(
        Uri.parse('https://tudien.nhatnguminami.online/bjt-lessons'),
      ),
      1,
    );
    expect(
      MinamiSectionNavigation.initialIndexForUri(
        Uri.parse('https://tudien.nhatnguminami.online/voice-translate?pair=zh'),
      ),
      2,
    );
    expect(
      MinamiSectionNavigation.initialIndexForUri(
        Uri.parse('https://tudien.nhatnguminami.online/japan-life'),
      ),
      3,
    );
    expect(
      MinamiSectionNavigation.initialIndexForUri(
        Uri.parse('https://tudien.nhatnguminami.online/studio-3d'),
      ),
      1,
    );
    expect(
      MinamiSectionNavigation.initialIndexForUri(
        Uri.parse('https://tudien.nhatnguminami.online/3d-studio'),
      ),
      1,
    );
    expect(
      MinamiSectionNavigation.initialIndexForUri(
        Uri.parse('https://tudien.nhatnguminami.online/?tab=4'),
      ),
      4,
    );
    // Pretty section routes map to the same sections, legacy tab included.
    expect(MinamiSectionNavigation.routeForIndex(1), '/hoc-tap');
    expect(MinamiSectionNavigation.routeForIndex(2), '/tu-dien');
    expect(
      MinamiSectionNavigation.initialIndexForUri(
        Uri.parse('https://tudien.nhatnguminami.online/hoc-tap'),
      ),
      1,
    );
    expect(
      MinamiSectionNavigation.initialIndexForUri(
        Uri.parse('https://tudien.nhatnguminami.online/cuoc-song'),
      ),
      3,
    );
    expect(
      MinamiSectionNavigation.initialIndexForUri(
        Uri.parse('https://tudien.nhatnguminami.online/ca-nhan'),
      ),
      4,
    );
  });
}
