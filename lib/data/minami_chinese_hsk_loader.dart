import 'dart:convert';
import 'package:flutter/services.dart';

/// Loads only authored lesson records. Empty level metadata is a valid
/// not-yet-authored state and must never be interpreted as completed lessons.
class MinamiChineseHskLoader {
  static const assetPaths = <int, String>{
    1: 'assets/chinese_hsk/hsk1.json',
    2: 'assets/chinese_hsk/hsk2.json',
    3: 'assets/chinese_hsk/hsk3.json',
    4: 'assets/chinese_hsk/hsk4.json',
    5: 'assets/chinese_hsk/hsk5.json',
    6: 'assets/chinese_hsk/hsk6.json',
    7: 'assets/chinese_hsk/hsk7.json',
    8: 'assets/chinese_hsk/hsk8.json',
    9: 'assets/chinese_hsk/hsk9.json',
  };

  static Future<List<Map<String, dynamic>>> loadLevel(
    int level, {
    AssetBundle? bundle,
  }) async {
    final path = assetPaths[level];
    if (path == null) throw ArgumentError.value(level, 'level');
    final source = await (bundle ?? rootBundle).loadString(path);
    final decoded = jsonDecode(source);
    if (decoded is! Map<String, dynamic> ||
        decoded['level'] != level ||
        decoded['script'] != 'Hans' ||
        decoded['lessons'] is! List) {
      throw const FormatException('Invalid Chinese HSK level asset metadata');
    }
    final records = (decoded['lessons'] as List)
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList(growable: false);
    for (final record in records) {
      if (record['level'] != level || record['script'] != 'Hans') {
        throw const FormatException('Lesson level/script does not match asset');
      }
    }
    return records;
  }
}
