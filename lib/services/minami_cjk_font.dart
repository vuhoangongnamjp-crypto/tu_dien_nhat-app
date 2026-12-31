import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/services.dart' show FontLoader, rootBundle;

/// Bundled CJK subset font (kana + characters used in MINAMI content).
///
/// Flutter Web downloads its Noto fallback font from Google Fonts the
/// first time Japanese/Chinese glyphs are painted, which briefly shows
/// tofu squares. Registering this same-origin subset as the first
/// fontFamilyFallback removes that flash for app content; glyphs outside
/// the subset still fall through to system/downloaded fonts.
///
/// The font ships as base64 text so it can travel through text-only
/// repository tooling; see assets/fonts/LICENSE-NotoSansCJK.txt.
const String minamiCjkFontFamily = 'MinamiCJK';
const String minamiCjkFontAsset =
    'assets/fonts/NotoSansCJK-MinamiSubset.ttf.b64';

Future<void> loadMinamiCjkFont() async {
  final encoded = await rootBundle.loadString(minamiCjkFontAsset);
  final bytes = base64Decode(encoded.replaceAll(RegExp(r'\s'), ''));
  final loader = FontLoader(minamiCjkFontFamily)
    ..addFont(Future<ByteData>.value(ByteData.sublistView(bytes)));
  await loader.load();
}
