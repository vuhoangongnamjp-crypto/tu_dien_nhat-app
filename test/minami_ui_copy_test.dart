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

  test('unknown copy safely falls back to the Vietnamese source', () {
    const source = 'A future untranslated label';
    expect(minamiUiCopy(const Locale('ja'), source), source);
    expect(minamiUiCopy(const Locale('zh', 'CN'), source), source);
  });
}
