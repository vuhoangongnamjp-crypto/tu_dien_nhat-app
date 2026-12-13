import 'dart:convert';
import 'dart:io';
import 'package:flutter/services.dart' show rootBundle;
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import '../models/dokkai_clean_item.dart';

class DokkaiLoader {
  static const String githubRawUrl =
      'https://raw.githubusercontent.com/vuhoangongnamjp-crypto/tu_dien_nhat-app/main/assets/data/n3_dokkai_clean.json';

  static const String assetPath = 'assets/data/n3_dokkai_clean.json';

  Future<File> _cacheFile() async {
    final dir = await getApplicationDocumentsDirectory();
    return File('${dir.path}/n3_dokkai_clean_cache.json');
  }

  Future<List<DokkaiCleanItem>> loadItems({bool syncFromGithub = true}) async {
    final cache = await _cacheFile();

    if (syncFromGithub) {
      try {
        final res = await http
            .get(Uri.parse(githubRawUrl))
            .timeout(const Duration(seconds: 12));
        if (res.statusCode == 200) {
          final body = utf8.decode(res.bodyBytes);
          await cache.writeAsString(body);
          return _parse(body);
        }
      } catch (_) {}
    }

    if (await cache.exists()) {
      return _parse(await cache.readAsString());
    }

    final bundled = await rootBundle.loadString(assetPath);
    return _parse(bundled);
  }

  List<DokkaiCleanItem> _parse(String jsonString) {
    final decoded = jsonDecode(jsonString) as List<dynamic>;
    return decoded
        .map((e) => DokkaiCleanItem.fromJson(e as Map<String, dynamic>))
        .toList();
  }
}
