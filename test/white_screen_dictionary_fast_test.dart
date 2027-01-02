import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tu_dien_nhat/screens/minami_dictionary_screen.dart';

void main() {
  setUp(MinamiDictionaryScreen.clearCacheForTesting);

  test('general CSV auto-load policy keeps common search instant', () {
    // Offline result already on screen: never auto-download ~9.8MB CSV.
    expect(
      dictionaryShouldAutoLoadGeneral(
        generalLoaded: false,
        generalLevelSelected: false,
        hasLocalResults: true,
      ),
      isFalse,
    );
    // No offline result, general tab, or CSV already downloaded: search.
    expect(
      dictionaryShouldAutoLoadGeneral(
        generalLoaded: false,
        generalLevelSelected: false,
        hasLocalResults: false,
      ),
      isTrue,
    );
    expect(
      dictionaryShouldAutoLoadGeneral(
        generalLoaded: false,
        generalLevelSelected: true,
        hasLocalResults: true,
      ),
      isTrue,
    );
    expect(
      dictionaryShouldAutoLoadGeneral(
        generalLoaded: true,
        generalLevelSelected: false,
        hasLocalResults: true,
      ),
      isTrue,
    );
  });

  test('bootstrap loads Flutter without deprecated service worker', () {
    final bootstrap = File('web/flutter_bootstrap.js').readAsStringSync();
    expect(bootstrap, contains('{{flutter_js}}'));
    expect(bootstrap, contains('{{flutter_build_config}}'));
    expect(bootstrap, contains('_flutter.loader.load();'));
    // Passing serviceWorkerSettings is what made Flutter's worker
    // unregister + force-reload clients once minami_sw existed (v7
    // white screen / slow dictionary on phones and Facebook webview).
    expect(bootstrap, isNot(contains('serviceWorkerSettings:')));
    expect(bootstrap, isNot(contains('flutter_service_worker')));

    final sw = File('web/minami_sw.js').readAsStringSync();
    expect(sw, contains("minami-assets-v9"));
    // CanvasKit must never be served stale next to a fresh bundle.
    expect(sw, isNot(contains(r'/\/canvaskit\//')));
    expect(sw, contains('dictionary'));
  });

  for (final (query, expected) in [('gakkou', '学校'), ('koohii', 'コーヒー')]) {
    testWidgets('$query shows $expected instantly, no CSV download', (
      tester,
    ) async {
      var requests = 0;
      final client = MockClient((request) async {
        requests++;
        return http.Response('', 500);
      });
      await tester.pumpWidget(
        MaterialApp(
          home: MinamiDictionaryScreen(
            entries: const [],
            initialQuery: query,
            httpClient: client,
          ),
        ),
      );
      await tester.pump();
      expect(find.text(expected), findsOneWidget);
      // Let the post-frame auto-search decision + bundled load settle.
      await tester.pump(const Duration(milliseconds: 700));
      await tester.pump();
      expect(find.text(expected), findsWidgets);
      expect(requests, 0, reason: 'common search must not download CSV');
      expect(find.text('Tìm thêm trong kho phổ thông'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
