import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:tu_dien_nhat/screens/bjt_screen.dart';

void main() {
  test('bjt_practice.json has source attribution and never assigns fake verified status', () {
    final file = File('assets/bjt_practice.json');
    expect(file.existsSync(), isTrue);

    final decoded = jsonDecode(file.readAsStringSync()) as List<dynamic>;
    expect(decoded.length, greaterThanOrEqualTo(3));

    for (final raw in decoded) {
      final map = Map<String, dynamic>.from(raw as Map);
      final item = BjtPracticeItem.fromJson(map);
      expect(item.id, greaterThan(0));
      expect(item.sourceName.trim(), isNotEmpty);
      expect(item.sourceUrl, startsWith('https://'));
      expect(
        item.verificationStatus,
        isIn(['unverified_draft', 'reference_linked']),
      );
    }
  });
}
