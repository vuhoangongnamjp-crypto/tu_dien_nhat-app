import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tu_dien_nhat/screens/chinese_vietnamese_reader_screen.dart';
import 'package:tu_dien_nhat/screens/minami_chinese_dictionary_screen.dart';
import 'package:tu_dien_nhat/screens/minami_dictionary_screen.dart';

void main() {
  testWidgets('Chinese dictionary screen opens without downloading data',
      (tester) async {
    await tester
        .pumpWidget(const MaterialApp(home: MinamiChineseDictionaryScreen()));
    expect(find.text('Từ điển Trung – Việt'), findsOneWidget);
    expect(find.text('Tra từ điển'), findsOneWidget);
    expect(find.byType(TextField), findsOneWidget);
    expect(find.textContaining('CC-CEDICT'), findsNWidgets(2));
    expect(tester.takeException(), isNull);
  });

  testWidgets('Japanese dictionary screen renders and searches bundled entries',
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

  testWidgets('Japanese dictionary honors initialQuery and shows fallback CTA',
      (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: MinamiDictionaryScreen(
          entries: [],
          initialQuery: 'さくら',
        ),
      ),
    );
    expect(find.text('さくら'), findsOneWidget);
    expect(find.text('Tìm trong kho phổ thông'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Chinese-Vietnamese reader renders cleanly in material_ui app',
      (tester) async {
    await tester
        .pumpWidget(const MaterialApp(home: ChineseVietnameseReaderScreen()));
    expect(find.text('Trình đọc song ngữ Trung – Việt'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Dictionary screens handle HTTP errors without crashing',
      (tester) async {
    await tester
        .pumpWidget(const MaterialApp(home: MinamiChineseDictionaryScreen()));
    await tester.enterText(find.byType(TextField), '你好');
    await tester.tap(find.text('Tra từ điển'));
    await tester.pumpAndSettle();
    expect(find.text('Thử lại'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(
      const MaterialApp(home: MinamiDictionaryScreen(entries: [])),
    );
    await tester.tap(find.text('Phổ thông'));
    await tester.pumpAndSettle();
    expect(find.text('Dùng kho JLPT offline'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
