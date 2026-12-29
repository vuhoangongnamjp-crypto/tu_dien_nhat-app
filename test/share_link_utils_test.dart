import 'package:flutter_test/flutter_test.dart';
import 'package:tu_dien_nhat/utils/share_link_utils.dart';

void main() {
  group('ShareLinkUtils', () {
    test('strips fbclid, gclid, igshid, and utm params while keeping functional params', () {
      const raw =
          'https://tudien.nhatnguminami.online/dictionary-ja?q=kanji&fbclid=IwAR123&gclid=abc&igshid=xyz&utm_source=facebook&utm_medium=social#top';
      final cleaned = ShareLinkUtils.cleanShareUrl(raw);
      expect(
        cleaned,
        'https://tudien.nhatnguminami.online/dictionary-ja?q=kanji#top',
      );
    });

    test('returns clean URL without trailing question mark when only tracking params exist', () {
      const raw =
          'https://tudien.nhatnguminami.online/luyen-thi-bjt/?fbclid=999&ttclid=888&si=777';
      expect(
        ShareLinkUtils.cleanShareUrl(raw),
        'https://tudien.nhatnguminami.online/luyen-thi-bjt/',
      );
    });

    test('keeps URL without query unchanged', () {
      const raw = 'https://tudien.nhatnguminami.online/';
      expect(ShareLinkUtils.cleanShareUrl(raw), raw);
    });
  });
}
