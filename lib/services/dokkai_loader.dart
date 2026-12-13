
import 'dart:convert';
import 'dart:io' show File;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart' show rootBundle;
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

import '../models/dokkai_clean_item.dart';

class DokkaiLoader {
  static const String githubRawUrl =
      'https://raw.githubusercontent.com/vuhoangongnamjp-crypto/tu_dien_nhat-app/main/assets/n3_dokkai_clean.json';

  static const String assetPath = 'assets/n3_dokkai_clean.json';

  Future<File?> _cacheFileOrNull() async {
    if (kIsWeb) return null;

    try {
      final dir = await getApplicationDocumentsDirectory();
      return File('${dir.path}/n3_dokkai_clean_cache.json');
    } catch (_) {
      return null;
    }
  }

  Future<List<DokkaiCleanItem>> _loadFromGithub(
      {File? cache}) async {
    final res = await http
        .get(Uri.parse(githubRawUrl))
        .timeout(const Duration(seconds: 15));

    if (res.statusCode != 200) {
      throw Exception('GitHub trả về HTTP ${res.statusCode}');
    }

    final body = utf8.decode(res.bodyBytes);
    final items = _parse(body);

    if (items.isEmpty) {
      throw Exception('File JSON trên GitHub không có bài đọc hiểu.');
    }

    if (cache != null) {
      try {
        await cache.writeAsString(body);
      } catch (_) {}
    }

    return items;
  }

  Future<List<DokkaiCleanItem>> loadItems({
    bool syncFromGithub = false,
  }) async {
    if (kIsWeb && !syncFromGithub) {
      try {
        final bundled = await rootBundle.loadString(assetPath);
        final items = _parse(bundled);

        if (items.isNotEmpty) {
          return items;
        }
      } catch (_) {}

      return _loadFromGithub();
    }

    final cache = await _cacheFileOrNull();

    if (syncFromGithub) {
      try {
        return await _loadFromGithub(cache: cache);
      } catch (_) {}
    }

    if (cache != null) {
      try {
        if (await cache.exists()) {
          final items = _parse(await cache.readAsString());
          if (items.isNotEmpty) return items;
        }
      } catch (_) {}
    }

    final bundled = await rootBundle.loadString(assetPath);
    return _parse(bundled);
  }

  List<DokkaiCleanItem> _parse(String jsonString) {
    final decoded = jsonDecode(jsonString);

    if (decoded is! List) {
      throw const FormatException('JSON phải có dạng danh sách bài học.');
    }

    final items = <DokkaiCleanItem>[];

    for (final entry in decoded) {
      if (entry is Map) {
        final item = DokkaiCleanItem.fromJson(
          Map<String, dynamic>.from(entry),
        );

        if (item.id > 0) {
          items.add(item);
        }
      }
    }

    return items;
  }
}
