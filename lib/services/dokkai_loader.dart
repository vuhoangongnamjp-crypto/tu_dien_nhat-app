import 'dart:convert';
import 'package:flutter/foundation.dart' show debugPrint;
import 'package:flutter/services.dart' show rootBundle;
import 'package:http/http.dart' as http;
import '../models/dokkai_clean_item.dart';

class DokkaiLoader {
  static const Map<String, String> _assets = {
    'N1': 'assets/n1_minami_original.json',
    'N2': 'assets/n2_minami_original.json',
    'N3': 'assets/n3_minami_original.json',
  };

  Future<List<DokkaiCleanItem>> loadItems({
    required String level,
    bool syncFromGithub = false,
  }) async {
    final asset = _assets[level] ?? _assets['N3']!;
    if (syncFromGithub) {
      try {
        final response = await http.get(Uri.parse(
          'https://raw.githubusercontent.com/vuhoangongnamjp-crypto/tu_dien_nhat-app/main/$asset',
        )).timeout(const Duration(seconds: 15));
        if (response.statusCode == 200) {
          final remoteItems = _parse(utf8.decode(response.bodyBytes));
          if (remoteItems.isNotEmpty) return remoteItems;
        }
      } catch (e) {
        debugPrint('DOKKAI $level GITHUB ERROR: $e');
      }
    }
    final bundled = await rootBundle.loadString(asset);
    final items = _parse(bundled);
    if (items.isEmpty) throw Exception('Chưa có bài đọc hiểu $level.');
    return items;
  }

  List<DokkaiCleanItem> _parse(String jsonString) {
    final decoded = jsonDecode(jsonString);
    if (decoded is! List) {
      throw const FormatException('JSON phải có dạng danh sách.');
    }
    final items = <DokkaiCleanItem>[];
    for (final entry in decoded) {
      if (entry is Map) {
        final item = DokkaiCleanItem.fromJson(Map<String, dynamic>.from(entry));
        if (item.id > 0) items.add(item);
      }
    }
    return items;
  }
}
