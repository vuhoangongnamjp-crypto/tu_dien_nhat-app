import 'dart:async';
import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tu_dien_nhat/screens/chinese_vietnamese_reader_screen.dart';
import 'package:tu_dien_nhat/screens/minami_chinese_dictionary_screen.dart';
import 'package:tu_dien_nhat/screens/minami_dictionary_screen.dart';
import 'package:tu_dien_nhat/screens/minami_voice_translate_screen.dart';
import 'package:tu_dien_nhat/services/minami_translation_service.dart';

const _sampleCedictJsonl = '''
{"traditional":"你好","simplified":"你好","pinyin":"nǐ hǎo","pinyinPlain":"nihao","meaning_en_raw":"hello; hi","glosses_en":["hello","hi"],"meaning_vi":[]}
{"traditional":"謝謝","simplified":"谢谢","pinyin":"xie4 xie5","meaning_en_raw":"to thank; thanks","glosses_en":["to thank","thanks"],"meaning_vi":[]}
{"traditional":"學習","simplified":"学习","pinyin":"xue2 xi2","meaning_en_raw":"to learn; to study","glosses_en":["to learn","to study"],"meaning_vi":[]}\n{"traditional":"3D打印机","simplified":"3D打印机","pinyin":"3D da3 yin4 ji1","meaning_en_raw":"3D printer","glosses_en":["3D printer"],"meaning_vi":[]}
''';

const _sampleGeneralCsv = '''
さくら,"1. Hoa anh đào\n2. Biểu tượng mùa xuân Nhật Bản"
こんにちは,"Xin chào (ban ngày)"
ありがとう,"Cảm ơn"
''';

http.Response _utf8Response(String body, int status) => http.Response.bytes(
      utf8.encode(body),
      status,
      headers: {'content-type': 'text/plain; charset=utf-8'},
    );

void main() {
  setUp(() {
    MinamiChineseDictionaryScreen.clearCacheForTesting();
    MinamiDictionaryScreen.clearCacheForTesting();
    MinamiTranslationService.clearCacheForTesting();
  });

  testWidgets('Chinese dictionary screen opens without downloading data',
      (tester) async {
    await tester
        .pumpWidget(const MaterialApp(home: MinamiChineseDictionaryScreen()));
    expect(find.text('Từ điển Trung – Việt'), findsOneWidget);
    expect(find.text('Tra từ điển'), findsOneWidget);
    expect(find.byType(TextField), findsOneWidget);
    expect(find.text('Phiên dịch'), findsOneWidget);
    expect(find.textContaining('CC-CEDICT'), findsNWidgets(2));
    expect(tester.takeException(), isNull);
  });

  testWidgets('Chinese dictionary searches Hanzi, tone-free Pinyin, and gloss fallback',
      (tester) async {
    final mockClient = MockClient((request) async {
      if (request.url.host.contains('raw.githubusercontent.com')) {
        return _utf8Response(_sampleCedictJsonl, 200);
      }
      if (request.url.host == 'translate.googleapis.com') {
        return _utf8Response('[[["xin chào","hello"]]]', 200);
      }
      return http.Response('error', 404);
    });

    await tester.pumpWidget(
      MaterialApp(
        home: MinamiChineseDictionaryScreen(httpClient: mockClient),
      ),
    );

    // Search with tone-free pinyin
    await tester.enterText(find.byType(TextField), 'ni hao');
    await tester.tap(find.text('Tra từ điển'));
    await tester.pumpAndSettle();

    expect(find.text('你好'), findsOneWidget);
    expect(find.textContaining('Pinyin: nǐ hǎo'), findsOneWidget);
    expect(find.textContaining('xin chào'), findsOneWidget);
    expect(tester.takeException(), isNull);

    // Search traditional Chinese
    await tester.enterText(find.byType(TextField), '謝謝');
    await tester.tap(find.text('Tra từ điển'));
    await tester.pumpAndSettle();

    expect(find.text('谢谢'), findsOneWidget);
    expect(find.textContaining('Phồn thể: 謝謝'), findsOneWidget);
    expect(find.textContaining('Pinyin: xiè xie'), findsOneWidget);

    // Numeric prefixes are preserved while numbered Pinyin is tone-marked.
    await tester.enterText(find.byType(TextField), '3D打印机');
    await tester.tap(find.text('Tra từ điển'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Pinyin: 3D dǎ yìn jī'), findsOneWidget);
    await tester.tap(find.text('3D打印机').first);
    await tester.pumpAndSettle();
    expect(find.textContaining('Pinyin: 3D dǎ yìn jī'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Chinese dictionary matches untoned and accented Pinyin on first search',
      (tester) async {
    final mockClient = MockClient((request) async {
      if (request.url.host.contains('raw.githubusercontent.com')) {
        return _utf8Response(_sampleCedictJsonl, 200);
      }
      return http.Response('translation unavailable', 503);
    });
    await tester.pumpWidget(
      MaterialApp(
        home: MinamiChineseDictionaryScreen(httpClient: mockClient),
      ),
    );

    await tester.enterText(find.byType(TextField), 'ni');
    await tester.tap(find.text('Tra từ điển'));
    await tester.pumpAndSettle();
    expect(find.text('你好'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'nǐ');
    await tester.tap(find.text('Tra từ điển'));
    await tester.pumpAndSettle();
    expect(find.text('你好'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'nihao');
    await tester.tap(find.text('Tra từ điển'));
    await tester.pumpAndSettle();
    expect(find.text('你好'), findsOneWidget);
    expect(find.textContaining('Pinyin: nǐ hǎo'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'nǐ hǎo');
    await tester.tap(find.text('Tra từ điển'));
    await tester.pumpAndSettle();
    expect(find.text('你好'), findsOneWidget);
    expect(find.textContaining('Pinyin: nǐ hǎo'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'ni3 hao3');
    await tester.tap(find.text('Tra từ điển'));
    await tester.pumpAndSettle();
    expect(find.text('你好'), findsOneWidget);

    await tester.enterText(find.byType(TextField), '你好');
    await tester.tap(find.text('Tra từ điển'));
    await tester.pumpAndSettle();
    // The query is also visible in the text field, so expect the result in
    // addition to the input rather than exactly one matching Text widget.
    expect(find.text('你好'), findsAtLeastNWidgets(2));

    // Legacy records without pinyinPlain still use the safe runtime fallback.
    await tester.enterText(find.byType(TextField), 'xiexie');
    await tester.tap(find.text('Tra từ điển'));
    await tester.pumpAndSettle();
    expect(find.text('谢谢'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('New search supersedes an older pending dataset request',
      (tester) async {
    final pendingResponse = Completer<http.Response>();
    final mockClient = MockClient((request) {
      if (request.url.host.contains('raw.githubusercontent.com')) {
        return pendingResponse.future;
      }
      return Future.value(http.Response('translation unavailable', 503));
    });

    await tester.pumpWidget(
      MaterialApp(
        home: MinamiChineseDictionaryScreen(httpClient: mockClient),
      ),
    );

    await tester.enterText(find.byType(TextField), 'nihao');
    await tester.tap(find.text('Tra từ điển'));
    await tester.pump();

    await tester.enterText(find.byType(TextField), '謝謝');
    // Typing the second query invalidates the first token immediately; the
    // debounce starts the replacement lookup without relying on a disabled
    // "Tra từ điển" button while the first download is still pending.
    await tester.pump(const Duration(milliseconds: 200));

    pendingResponse.complete(_utf8Response(_sampleCedictJsonl, 200));
    await tester.pumpAndSettle();

    expect(find.text('谢谢'), findsOneWidget);
    expect(find.textContaining('Pinyin: xiè xie'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Chinese dictionary handles translation 429 and still shows EN glosses',
      (tester) async {
    final mockClient = MockClient((request) async {
      if (request.url.host.contains('raw.githubusercontent.com')) {
        return _utf8Response(_sampleCedictJsonl, 200);
      }
      // Both Google and MyMemory rate-limited / failing
      return http.Response('rate limited', 429);
    });

    await tester.pumpWidget(
      MaterialApp(
        home: MinamiChineseDictionaryScreen(httpClient: mockClient),
      ),
    );

    await tester.enterText(find.byType(TextField), '学习');
    await tester.tap(find.text('Tra từ điển'));
    await tester.pumpAndSettle();

    expect(find.text('学习'), findsNWidgets(2));
    expect(find.textContaining('EN: to learn; to study'), findsOneWidget);
    expect(find.textContaining('429'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Chinese dictionary handles HTTP 500, timeout, CORS, and empty body',
      (tester) async {
    // HTTP 500
    final client500 = MockClient((_) async => http.Response('Server Error', 500));
    await tester.pumpWidget(
      MaterialApp(home: MinamiChineseDictionaryScreen(httpClient: client500)),
    );
    await tester.enterText(find.byType(TextField), '你好');
    await tester.tap(find.text('Tra từ điển'));
    await tester.pumpAndSettle();
    expect(find.textContaining('HTTP 500'), findsOneWidget);
    expect(find.text('Thử lại'), findsOneWidget);

    // Timeout
    MinamiChineseDictionaryScreen.clearCacheForTesting();
    final clientTimeout = MockClient((_) async => throw TimeoutException('slow'));
    await tester.pumpWidget(
      MaterialApp(home: MinamiChineseDictionaryScreen(httpClient: clientTimeout)),
    );
    await tester.enterText(find.byType(TextField), '你好');
    await tester.tap(find.text('Tra từ điển'));
    await tester.pumpAndSettle();
    expect(find.textContaining('timeout'), findsOneWidget);

    // CORS / ClientException
    MinamiChineseDictionaryScreen.clearCacheForTesting();
    final clientCors =
        MockClient((_) async => throw http.ClientException('XMLHttpRequest error'));
    await tester.pumpWidget(
      MaterialApp(home: MinamiChineseDictionaryScreen(httpClient: clientCors)),
    );
    await tester.enterText(find.byType(TextField), '你好');
    await tester.tap(find.text('Tra từ điển'));
    await tester.pumpAndSettle();
    expect(find.textContaining('CORS'), findsOneWidget);

    // Empty body
    MinamiChineseDictionaryScreen.clearCacheForTesting();
    final clientEmpty = MockClient((_) async => _utf8Response('   ', 200));
    await tester.pumpWidget(
      MaterialApp(home: MinamiChineseDictionaryScreen(httpClient: clientEmpty)),
    );
    await tester.enterText(find.byType(TextField), '你好');
    await tester.tap(find.text('Tra từ điển'));
    await tester.pumpAndSettle();
    expect(find.textContaining('không hợp lệ'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Japanese dictionary renders and searches bundled entries',
      (tester) async {
    const sampleEntries = [
      {
        'level': 'N3',
        'type': 'vocab',
        'kanji': '食べる',
        'hiragana': 'たべる',
        'romaji': 'taberu',
        'meaning': 'ăn',
        'example': 'ご飯を食べる。',
      },
      {
        'level': 'N2',
        'type': 'kanji',
        'kanji': '学',
        'hiragana': 'がく',
        'romaji': 'HỌC',
        'meaning': 'học tập',
        'example': '',
      },
    ];
    await tester.pumpWidget(
      const MaterialApp(
        home: MinamiDictionaryScreen(entries: sampleEntries),
      ),
    );
    expect(find.text('Từ điển Nhật – Việt'), findsOneWidget);
    expect(find.text('Tra từ điển'), findsOneWidget);
    expect(find.text('Phiên dịch'), findsOneWidget);
    expect(find.byType(TextField), findsOneWidget);
    expect(find.text('食べる'), findsOneWidget);
    expect(find.text('学'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'taberu');
    await tester.tap(find.text('Tra từ điển'));
    await tester.pump();

    expect(find.text('食べる'), findsOneWidget);
    expect(find.text('学'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Japanese dictionary loads remote CSV multiline entries cleanly',
      (tester) async {
    final mockClient = MockClient((_) async => _utf8Response(_sampleGeneralCsv, 200));
    await tester.pumpWidget(
      MaterialApp(
        home: MinamiDictionaryScreen(
          entries: const [],
          initialQuery: 'さくら',
          httpClient: mockClient,
        ),
      ),
    );

    expect(find.text('さくら'), findsOneWidget);
    expect(find.text('Tìm trong kho phổ thông'), findsOneWidget);

    await tester.tap(find.text('Tìm trong kho phổ thông'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Hoa anh đào'), findsOneWidget);
    expect(find.textContaining('Biểu tượng mùa xuân'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Japanese dictionary handles HTTP/CORS errors gracefully',
      (tester) async {
    final mockClient =
        MockClient((_) async => throw http.ClientException('network blocked'));
    await tester.pumpWidget(
      MaterialApp(
        home: MinamiDictionaryScreen(
          entries: const [],
          httpClient: mockClient,
        ),
      ),
    );
    await tester.tap(find.text('Phổ thông'));
    await tester.pumpAndSettle();
    expect(find.textContaining('CORS'), findsAtLeastNWidgets(1));
    expect(find.text('Dùng kho JLPT offline'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Dictionary screens show back button and open Voice Interpreter',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ElevatedButton(
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => const MinamiDictionaryScreen(entries: []),
                      ),
                    ),
                    child: const Text('Open JA'),
                  ),
                  ElevatedButton(
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => const MinamiChineseDictionaryScreen(),
                      ),
                    ),
                    child: const Text('Open ZH'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open JA'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Quay lại'), findsOneWidget);
    expect(find.byTooltip('Máy phiên dịch Việt ⇄ Nhật'), findsOneWidget);
    await tester.tap(find.byTooltip('Quay lại'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Open ZH'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Quay lại'), findsOneWidget);
    expect(find.byTooltip('Máy phiên dịch Việt ⇄ Trung'), findsOneWidget);
    await tester.tap(find.byTooltip('Máy phiên dịch Việt ⇄ Trung'));
    await tester.pumpAndSettle();
    expect(find.byType(MinamiVoiceTranslateScreen), findsOneWidget);
    expect(find.text('Hội thoại 2 chiều Việt ⇄ Trung'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Chinese-Vietnamese reader renders cleanly in material_ui app',
      (tester) async {
    await tester
        .pumpWidget(const MaterialApp(home: ChineseVietnameseReaderScreen()));
    expect(find.text('Trình đọc song ngữ Trung – Việt'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
