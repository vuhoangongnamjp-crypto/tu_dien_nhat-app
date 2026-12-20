import 'dart:convert';
import 'dart:io' show File;

import 'package:flutter/foundation.dart'
    show kIsWeb, debugPrint, debugPrintStack;
import 'package:flutter/services.dart' show rootBundle;
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

import '../models/dokkai_clean_item.dart';

class DokkaiLoader {
  static const String githubRawUrl =
      'https://raw.githubusercontent.com/vuhoangongnamjp-crypto/tu_dien_nhat-app/main/assets/n3_minami_original.json';

  static const String assetPath = 'assets/n3_minami_original.json';

  Future<File?> _cacheFileOrNull() async {
    if (kIsWeb) return null;

    try {
      final dir = await getApplicationDocumentsDirectory();
      return File('${dir.path}/n3_dokkai_clean_cache.json');
    } catch (e) {
      debugPrint('DOKKAI CACHE ERROR: $e');
      return null;
    }
  }

  Future<List<DokkaiCleanItem>> _loadFromGithub({
    File? cache,
  }) async {
    debugPrint('DOKKAI: Bắt đầu tải GitHub');

    final response = await http
        .get(Uri.parse(githubRawUrl))
        .timeout(const Duration(seconds: 15));

    debugPrint('DOKKAI GITHUB STATUS: ${response.statusCode}');

    if (response.statusCode != 200) {
      throw Exception('GitHub HTTP ${response.statusCode}');
    }

    final body = utf8.decode(response.bodyBytes);
    final items = _parse(body);

    if (items.isEmpty) {
      throw Exception('JSON GitHub không có bài đọc hiểu.');
    }

    if (cache != null) {
      try {
        await cache.writeAsString(body);
      } catch (e) {
        debugPrint('DOKKAI CACHE WRITE ERROR: $e');
      }
    }

    debugPrint('DOKKAI GITHUB ITEMS: ${items.length}');

    return items;
  }

  Future<List<DokkaiCleanItem>> loadItems({
    bool syncFromGithub = false,
  }) async {
    debugPrint('========== DOKKAI LOAD START ==========');
    debugPrint('DOKKAI WEB: $kIsWeb');
    debugPrint('DOKKAI SYNC: $syncFromGithub');

    if (kIsWeb && !syncFromGithub) {
      try {
        debugPrint('DOKKAI: Đang đọc Flutter Asset');

        final bundled = await rootBundle.loadString(assetPath);
        final items = _parse(bundled);

        debugPrint('DOKKAI ASSET LENGTH: ${bundled.length}');
        debugPrint('DOKKAI ASSET ITEMS: ${items.length}');
        debugPrint(
          'DOKKAI FIRST TITLE: ${items.isNotEmpty ? items.first.title : "EMPTY"}',
        );
        debugPrint(
          'DOKKAI LAST TITLE: ${items.isNotEmpty ? items.last.title : "EMPTY"}',
        );

        if (items.isNotEmpty) return items;
      } catch (e, st) {
        debugPrint('DOKKAI ASSET ERROR: $e');
        debugPrintStack(stackTrace: st);
      }

      try {
        return await _loadFromGithub();
      } catch (e, st) {
        debugPrint('DOKKAI GITHUB ERROR: $e');
        debugPrintStack(stackTrace: st);
        rethrow;
      }
    }

    final cache = await _cacheFileOrNull();

    if (syncFromGithub) {
      try {
        return await _loadFromGithub(cache: cache);
      } catch (e, st) {
        debugPrint('DOKKAI GITHUB ERROR: $e');
        debugPrintStack(stackTrace: st);
      }
    }

    if (cache != null) {
      try {
        if (await cache.exists()) {
          final cached = await cache.readAsString();
          final items = _parse(cached);

          debugPrint('DOKKAI CACHE ITEMS: ${items.length}');

          if (items.isNotEmpty) return items;
        }
      } catch (e) {
        debugPrint('DOKKAI CACHE READ ERROR: $e');
      }
    }

    debugPrint('DOKKAI: Đang đọc Asset dự phòng');

    final bundled = await rootBundle.loadString(assetPath);
    final items = _parse(bundled);

    debugPrint('DOKKAI FINAL ITEMS: ${items.length}');

    return items;
  }

  List<DokkaiCleanItem> _parse(String jsonString) {
    debugPrint('DOKKAI: Bắt đầu phân tích JSON');

    final decoded = jsonDecode(jsonString);

    if (decoded is! List) {
      throw const FormatException(
        'JSON phải có dạng danh sách.',
      );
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

    debugPrint('DOKKAI PARSE RESULT: ${items.length}');

    return items;
  }
}
