import 'dart:convert';
import 'dart:io' show File;
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart' show rootBundle;
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import '../models/dokkai_clean_item.dart';

class DokkaiLoader {
  static const String githubRawUrl =
      'https://raw.githubusercontent.com/vuhoangongnamjp-crypto/tu_dien_nhat-app/main/assets/data/n3_dokkai_clean.json';

  static const String assetPath = 'assets/data/n3_dokkai_clean.json';

  Future<File?> _cacheFileOrNull() async {
    if (kIsWeb) return null;
    try {
      final dir = await getApplicationDocumentsDirectory();
      return File(dir.path + '/n3_dokkai_clean_cache.json');
    } catch (_) {
      return null;
    }
  }

  Future<List<DokkaiCleanItem>> loadItems({bool syncFromGithub = false}) async {
    if (kIsWeb && !syncFromGithub) {
      final bundled = await rootBundle.loadString(assetPath);
      return _parse(bundled);
    }

    final cache = await _cacheFileOrNull();

    if (syncFromGithub) {
      try {
        final res = await http
            .get(Uri.parse(githubRawUrl))
            .timeout(const Duration(seconds: 8));
        if (res.statusCode == 200) {
          final body = utf8.decode(res.bodyBytes);
          if (cache != null) {
            try {
              await cache.writeAsString(body);
            } catch (_) {}
          }
          return _parse(body);
        }
      } catch (_) {}
    }

    if (cache != null) {
      try {
        if (await cache.exists()) {
          return _parse(await cache.readAsString());
        }
      } catch (_) {}
    }

    final bundled = await rootBundle.loadString(assetPath);
    return _parse(bundled);
  }

  List<DokkaiCleanItem> _parse(String jsonString) {
    final decoded = jsonDecode(jsonString) as List<dynamic>;
    return decoded
        .where((e) => e is Map)
        .map((e) => DokkaiCleanItem.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
  }
}
