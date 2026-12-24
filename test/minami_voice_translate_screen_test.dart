import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tu_dien_nhat/screens/minami_voice_translate_screen.dart';
import 'package:tu_dien_nhat/services/minami_translation_service.dart';

class _FakeSpeechController implements InterpreterSpeechController {
  final bool available;
  bool listening = false;
  int stopCalls = 0;
  int cancelCalls = 0;
  int listenCalls = 0;
  void Function(String message)? _onError;
  String? lastLocaleId;
  void Function(String text, bool isFinal)? _onResult;
  void Function(String status)? _onStatus;

  _FakeSpeechController({required this.available});

  @override
  bool get isListening => listening;

  @override
  Future<bool> initialize({
    required void Function(String status) onStatus,
    required void Function(String message) onError,
  }) async {
    _onStatus = onStatus;
    _onError = onError;
    return available;
  }

  @override
  Future<void> listen({
    required String localeId,
    required void Function(String recognizedText, bool isFinal) onResult,
  }) async {
    listenCalls++;
    lastLocaleId = localeId;
    listening = true;
    _onResult = onResult;
    _onStatus?.call('listening');
  }

  void emitResult(String text, {bool isFinal = true}) {
    _onResult?.call(text, isFinal);
  }

  void emitError(String message) {
    listening = false;
    _onError?.call(message);
  }

  @override
  Future<void> stop() async {
    stopCalls++;
    listening = false;
    _onStatus?.call('notListening');
  }

  @override
  Future<void> cancel() async {
    cancelCalls++;
    listening = false;
  }
}

void main() {
  test('normalizes speech locales to BCP-47 only for web', () {
    expect(
      normalizeInterpreterSpeechLocale('vi_VN', forWeb: true),
      'vi-VN',
    );
    expect(
      normalizeInterpreterSpeechLocale('ja_JP', forWeb: true),
      'ja-JP',
    );
    expect(
      normalizeInterpreterSpeechLocale('zh_CN', forWeb: true),
      'zh-CN',
    );
    expect(
      normalizeInterpreterSpeechLocale('ja_JP', forWeb: false),
      'ja_JP',
    );
  });

  setUp(() {
    MinamiTranslationService.clearCacheForTesting();
  });

  test('detectInterpreterSourceLocale detects kana, CJK, and Vietnamese', () {
    expect(
      detectInterpreterSourceLocale(
        'こんにちは',
        pair: VoiceInterpreterPair.viJa,
        fallbackLocale: 'vi-VN',
      ),
      'ja-JP',
    );
    expect(
      detectInterpreterSourceLocale(
        '你好朋友',
        pair: VoiceInterpreterPair.viZh,
        fallbackLocale: 'vi-VN',
      ),
      'zh-CN',
    );
    expect(
      detectInterpreterSourceLocale(
        'Xin chào bạn rất vui được gặp',
        pair: VoiceInterpreterPair.viJa,
        fallbackLocale: 'ja-JP',
      ),
      'vi-VN',
    );
    expect(
      detectInterpreterSourceLocale(
        'hello',
        pair: VoiceInterpreterPair.viZh,
        fallbackLocale: 'zh-CN',
      ),
      'zh-CN',
    );
  });

  testWidgets('Shows clear fallback notice and text input when mic unsupported',
      (tester) async {
    final mockClient = MockClient((request) async {
      return http.Response.bytes(
        utf8.encode('[[["こんにちは","Xin chào"]]]'),
        200,
      );
    });
    final fakeSpeech = _FakeSpeechController(available: false);

    await tester.pumpWidget(
      MaterialApp(
        home: MinamiVoiceTranslateScreen(
          initialPair: VoiceInterpreterPair.viJa,
          speechController: fakeSpeech,
          httpClient: mockClient,
          speakHandler: (_, __, ___) async {},
          stopSpeakHandler: () async {},
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Máy phiên dịch 2 chiều'), findsOneWidget);
    expect(find.textContaining('chưa hỗ trợ'), findsOneWidget);
    expect(find.byKey(const Key('interpreter_text_input')), findsOneWidget);
    expect(find.byKey(const Key('interpreter_mic_vi')), findsOneWidget);
    expect(find.byKey(const Key('interpreter_mic_partner')), findsOneWidget);

    await tester.enterText(
      find.byKey(const Key('interpreter_text_input')),
      'Xin chào',
    );
    await tester.tap(find.byKey(const Key('interpreter_translate_button')));
    await tester.pumpAndSettle();

    expect(find.text('こんにちは'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Switches pairs, runs STT->Translate->TTS, and prevents TTS loop',
      (tester) async {
    final events = <String>[];
    final fakeSpeech = _FakeSpeechController(available: true);
    final mockClient = MockClient((request) async {
      final sl = request.url.queryParameters['sl'];
      final tl = request.url.queryParameters['tl'];
      if (sl == 'zh-CN' && tl == 'vi') {
        return http.Response.bytes(
          utf8.encode('[[["Xin chào bạn","你好"]]]'),
          200,
        );
      }
      return http.Response.bytes(
        utf8.encode('[[["你好","Xin chào"]]]'),
        200,
      );
    });

    bool? wasListeningDuringSpeak;
    await tester.pumpWidget(
      MaterialApp(
        home: MinamiVoiceTranslateScreen(
          initialPair: VoiceInterpreterPair.viJa,
          speechController: fakeSpeech,
          httpClient: mockClient,
          speakHandler: (text, langCode, _) async {
            // Confirm STT is stopped before TTS runs (no echo loop).
            wasListeningDuringSpeak = fakeSpeech.isListening;
            events.add('speak:$langCode:$text');
          },
          stopSpeakHandler: () async {
            events.add('stopSpeak');
          },
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Switch to Vietnamese <-> Chinese
    await tester.tap(find.text('🇻🇳 Việt ⇄ 🇨🇳 Trung'));
    await tester.pumpAndSettle();
    expect(find.text('Hội thoại 2 chiều Việt ⇄ Trung'), findsOneWidget);

    // Start partner mic (zh-CN)
    await tester.tap(find.byKey(const Key('interpreter_mic_partner')));
    await tester.pump();
    // The recognizer must start immediately from the tap, without waiting for
    // asynchronous TTS/STT shutdown that can lose iOS browser user activation.
    expect(fakeSpeech.lastLocaleId, 'zh_CN');
    expect(fakeSpeech.isListening, isTrue);

    // Emit final recognized Chinese text
    fakeSpeech.emitResult('你好', isFinal: true);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pumpAndSettle();

    expect(find.text('Xin chào bạn'), findsOneWidget);
    expect(wasListeningDuringSpeak, isFalse);
    expect(events, contains('speak:vi-VN:Xin chào bạn'));
    expect(fakeSpeech.stopCalls, greaterThanOrEqualTo(1));

    // TTS completion hands the same listening direction back after a short
    // guard interval instead of leaving the opposite speaker's mic stopped.
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump();
    expect(fakeSpeech.isListening, isTrue);

    // Clear history
    await tester.tap(find.byTooltip('Xóa lịch sử'));
    await tester.pumpAndSettle();
    expect(find.text('Xin chào bạn'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Retries transient speech errors with backoff and no double start',
      (tester) async {
    final fakeSpeech = _FakeSpeechController(available: true);
    await tester.pumpWidget(
      MaterialApp(
        home: MinamiVoiceTranslateScreen(
          speechController: fakeSpeech,
          speakHandler: (_, __, ___) async {},
          stopSpeakHandler: () async {},
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('interpreter_mic_vi')));
    await tester.pump();
    expect(fakeSpeech.listenCalls, 1);

    fakeSpeech.emitError('no-speech');
    await tester.pump();
    expect(fakeSpeech.listenCalls, 1);
    await tester.pump(const Duration(milliseconds: 399));
    expect(fakeSpeech.listenCalls, 1);
    await tester.pump(const Duration(milliseconds: 1));
    await tester.pump();
    expect(fakeSpeech.listenCalls, 2);

    // A second transient error uses the longer backoff, not an immediate
    // recursive start. The start lock prevents overlapping recognizers.
    fakeSpeech.emitError('network');
    await tester.pump();
    expect(fakeSpeech.listenCalls, 2);
    await tester.pump(const Duration(milliseconds: 999));
    expect(fakeSpeech.listenCalls, 2);
    await tester.pump(const Duration(milliseconds: 1));
    await tester.pump();
    expect(fakeSpeech.listenCalls, 3);

    // Explicit user cancellation invalidates the session and stops retries.
    await tester.tap(find.byKey(const Key('interpreter_mic_vi')));
    await tester.pumpAndSettle();
    expect(fakeSpeech.isListening, isFalse);
    await tester.pump(const Duration(seconds: 3));
    expect(fakeSpeech.listenCalls, 3);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Falls back to MyMemory when Google returns HTTP 429',
      (tester) async {
    final fakeSpeech = _FakeSpeechController(available: false);
    final mockClient = MockClient((request) async {
      if (request.url.host == 'translate.googleapis.com') {
        return http.Response('Too Many Requests', 429);
      }
      if (request.url.host == 'api.mymemory.translated.net') {
        return http.Response.bytes(
          utf8.encode(
            '{"responseStatus":200,"responseData":{"translatedText":"Xin chào từ MyMemory"}}',
          ),
          200,
        );
      }
      return http.Response('error', 500);
    });

    await tester.pumpWidget(
      MaterialApp(
        home: MinamiVoiceTranslateScreen(
          initialPair: VoiceInterpreterPair.viJa,
          speechController: fakeSpeech,
          httpClient: mockClient,
          speakHandler: (_, __, ___) async {},
          stopSpeakHandler: () async {},
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const Key('interpreter_text_input')),
      'こんにちは',
    );
    await tester.tap(find.byKey(const Key('interpreter_translate_button')));
    await tester.pumpAndSettle();

    expect(find.text('Xin chào từ MyMemory'), findsOneWidget);
    expect(find.text('Nguồn dịch dự phòng: MyMemory'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Shows clear error when both translation providers fail',
      (tester) async {
    final fakeSpeech = _FakeSpeechController(available: false);
    final mockClient =
        MockClient((_) async => throw http.ClientException('offline'));

    await tester.pumpWidget(
      MaterialApp(
        home: MinamiVoiceTranslateScreen(
          initialPair: VoiceInterpreterPair.viZh,
          speechController: fakeSpeech,
          httpClient: mockClient,
          speakHandler: (_, __, ___) async {},
          stopSpeakHandler: () async {},
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const Key('interpreter_text_input')),
      '你好',
    );
    await tester.tap(find.byKey(const Key('interpreter_translate_button')));
    await tester.pumpAndSettle();

    expect(find.textContaining('CORS'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
