import 'package:flutter/material.dart';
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
          home: const Scaffold(
            body: Center(child: Text('MINAMI home')),
          ),
          onGenerateRoute: (settings) {
            final uri = Uri.tryParse(settings.name ?? '/');
            final tab = int.tryParse(uri?.queryParameters['tab'] ?? '') ?? 0;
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

      await tester.tap(find.byKey(const ValueKey('minami-nav-3')));
      await tester.pumpAndSettle();

      expect(find.text('Section 3'), findsOneWidget);
      expect(find.text('Section content 3'), findsOneWidget);
      expect(find.byType(MinamiSectionNavigation), findsOneWidget);
      expect(minamiSelectedSection.value, 3);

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
        Uri.parse('https://tudien.nhatnguminami.online/?tab=4'),
      ),
      4,
    );
    expect(
      MinamiSectionNavigation.initialIndexForUri(
        Uri.parse('https://tudien.nhatnguminami.online/driving-license?fbclid=IwARexample&utm_source=facebook'),
      ),
      3,
      reason: 'Facebook tracking parameters must not change the destination section.',
    );
    expect(
      MinamiSectionNavigation.initialIndexForUri(
        Uri.parse('https://tudien.nhatnguminami.online/driving-license/?fbclid=IwARexample'),
      ),
      3,
      reason: 'A trailing slash and fbclid must not break the direct route.',
    );
  });
}
