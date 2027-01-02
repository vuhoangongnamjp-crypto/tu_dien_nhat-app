import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tu_dien_nhat/services/minami_ui_copy.dart';

void main() {
  test('main shell copy is available in Vietnamese, Japanese and Simplified Chinese', () {
    const source = 'Học tiếng Nhật & tiếng Trung cho người Việt sống tại Nhật';
    expect(minamiUiCopy(const Locale('vi'), source), source);
    expect(minamiUiCopy(const Locale('ja'), source), contains('日本語'));
    expect(minamiUiCopy(const Locale('zh', 'CN'), source), contains('中文'));
  });

  test('every catalog entry has Japanese and Simplified Chinese copy', () {
    expect(minamiUiCopyCatalog.length, greaterThan(200));
    for (final entry in minamiUiCopyCatalog.entries) {
      expect(entry.value.$1.trim(), isNotEmpty, reason: entry.key);
      expect(entry.value.$2.trim(), isNotEmpty, reason: entry.key);
      // Placeholders must survive translation so minamiTrf can fill them.
      for (final placeholder
          in RegExp(r'\{\w+\}').allMatches(entry.key).map((m) => m[0])) {
        expect(entry.value.$1, contains(placeholder), reason: entry.key);
        expect(entry.value.$2, contains(placeholder), reason: entry.key);
      }
    }
  });

  test('render-code and dictionary copy switches language', () {
    const render = 'TẠO MÔ HÌNH 3D';
    expect(minamiUiCopy(const Locale('vi'), render), render);
    expect(minamiUiCopy(const Locale('ja'), render), contains('3D'));
    expect(minamiUiCopy(const Locale('zh', 'CN'), render), contains('3D'));
    expect(
      minamiTrf('Chưa có dữ liệu cho mục này ở cấp {level}', {'level': 'N5'}),
      contains('N5'),
    );
  });

  test('unknown copy safely falls back to the Vietnamese source', () {
    const source = 'A future untranslated label';
    expect(minamiUiCopy(const Locale('ja'), source), source);
    expect(minamiUiCopy(const Locale('zh', 'CN'), source), source);
  });
}
