import 'package:flutter_test/flutter_test.dart';
import 'package:tu_dien_nhat/utils/dictionary_query_url.dart';

void main() {
  test('query is written into ?q= and restored from the URL', () {
    final url = dictionaryUrlWithQuery(
      Uri.parse('https://tudien.nhatnguminami.online/dictionary-ja'),
      'ありがとう',
    );
    expect(url.queryParameters['q'], 'ありがとう');
    expect(url.path, '/dictionary-ja');
  });

  test('existing parameters and fragment survive a query update', () {
    final url = dictionaryUrlWithQuery(
      Uri.parse(
        'https://tudien.nhatnguminami.online/dictionary-ja'
        '?utm_source=facebook&q=old#top',
      ),
      '学校',
    );
    expect(url.queryParameters['q'], '学校');
    expect(url.queryParameters['utm_source'], 'facebook');
    expect(url.fragment, 'top');
  });

  test('empty query removes q without leaving a dangling question mark', () {
    final url = dictionaryUrlWithQuery(
      Uri.parse('https://tudien.nhatnguminami.online/dictionary-ja?q=old'),
      '  ',
    );
    expect(url.queryParameters.containsKey('q'), isFalse);
    expect(url.toString(), 'https://tudien.nhatnguminami.online/dictionary-ja');
  });
}
