import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:http/http.dart' as http;

import 'minami_ui_copy.dart';

class MinamiTranslationResult {
  final String text;
  final String provider;
  final bool usedFallback;

  const MinamiTranslationResult({
    required this.text,
    required this.provider,
    this.usedFallback = false,
  });
}

class MinamiTranslationException implements Exception {
  final String message;

  const MinamiTranslationException(this.message);

  @override
  String toString() => message;
}

/// Shared online translation helper with safe fallback:
/// 1) Primary: Google Translate single endpoint (`translate_a/single`)
/// 2) Fallback: MyMemory API (CORS-friendly JSON endpoint)
///
/// Errors are classified into clear Vietnamese messages for timeout, HTTP
/// status (e.g. 429 rate-limit), CORS/network failures, and invalid responses.
class MinamiTranslationService {
  static const int _maxCacheEntries = 200;
  static final Map<String, String> _cache = {};

  /// One shared client for the whole session: reusing the connection
  /// (keep-alive/TLS) makes repeat translations noticeably faster than
  /// opening a fresh client per sentence in a live conversation.
  static final http.Client _sharedClient = http.Client();
  static final Map<String, Future<MinamiTranslationResult>> _inFlight = {};

  @visibleForTesting
  static void clearCacheForTesting() {
    _cache.clear();
    _inFlight.clear();
  }

  static void _putCache(String key, String value) {
    // Refresh key order for simple LRU eviction.
    _cache.remove(key);
    _cache[key] = value;
    while (_cache.length > _maxCacheEntries) {
      _cache.remove(_cache.keys.first);
    }
  }

  static String normalizeLangCode(String code) {
    final lower = code.trim().toLowerCase().replaceAll('_', '-');
    if (lower == 'zh' || lower.startsWith('zh-')) return 'zh-CN';
    if (lower.startsWith('ja')) return 'ja';
    if (lower.startsWith('vi')) return 'vi';
    if (lower.startsWith('en')) return 'en';
    return code.trim();
  }

  static String describeNetworkError(
    Object error, {
    required String targetName,
  }) {
    if (error is MinamiTranslationException) {
      return minamiTr(error.message);
    }
    if (error is TimeoutException) {
      return minamiTrf('Tải {target} quá thời gian chờ (timeout). Vui lòng kiểm tra kết nối mạng và thử lại.', {'target': minamiTr(targetName)});
    }
    if (error is http.ClientException) {
      return minamiTrf('Không kết nối được {target} (có thể do mất mạng hoặc trình duyệt chặn CORS). Vui lòng thử lại.', {'target': minamiTr(targetName)});
    }
    if (error is FormatException) {
      return minamiTrf('Dữ liệu nhận được từ {target} không hợp lệ hoặc trống.', {'target': minamiTr(targetName)});
    }
    final text = error.toString().replaceFirst('Exception: ', '').trim();
    if (text.isEmpty) {
      return minamiTrf('Không thể tải {target} lúc này. Vui lòng thử lại.', {'target': minamiTr(targetName)});
    }
    return text;
  }

  /// Instant cached translation for interim/partial speech preview, or
  /// null. Lets the interpreter show a result with zero network wait when
  /// the same sentence was just previewed while the user was speaking.
  static String? peekCache(
    String text, {
    required String from,
    required String to,
  }) {
    final value = text.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (value.isEmpty) return null;
    return _cache['${normalizeLangCode(from)}>${normalizeLangCode(to)}:$value'];
  }

  static Future<MinamiTranslationResult> translate(
    String text, {
    required String from,
    required String to,
    http.Client? client,
    Duration timeout = const Duration(seconds: 5),
    bool useCache = true,
  }) async {
    final value = text.trim();
    if (value.isEmpty) {
      return const MinamiTranslationResult(text: '', provider: 'none');
    }

    final sl = normalizeLangCode(from);
    final tl = normalizeLangCode(to);
    if (sl == tl) {
      return MinamiTranslationResult(text: value, provider: 'identity');
    }

    final cacheKey = '$sl>$tl:${value.replaceAll(RegExp(r'\s+'), ' ')}';
    if (useCache && _cache.containsKey(cacheKey)) {
      final cached = _cache[cacheKey]!;
      _putCache(cacheKey, cached);
      return MinamiTranslationResult(
        text: cached,
        provider: 'cache',
      );
    }

    // Deduplicate identical concurrent calls (only when using the shared path).
    final canDedupe = useCache && client == null;
    if (canDedupe) {
      final existing = _inFlight[cacheKey];
      if (existing != null) return existing;
    }

    final future = _executeTranslate(
      value: value,
      sl: sl,
      tl: tl,
      cacheKey: cacheKey,
      client: client,
      timeout: timeout,
      useCache: useCache,
    );

    if (canDedupe) {
      _inFlight[cacheKey] = future;
      try {
        return await future;
      } finally {
        _inFlight.remove(cacheKey);
      }
    }
    return future;
  }

  static Future<MinamiTranslationResult> _executeTranslate({
    required String value,
    required String sl,
    required String tl,
    required String cacheKey,
    required http.Client? client,
    required Duration timeout,
    required bool useCache,
  }) async {
    // Shared/mock clients are never closed here (keep-alive reuse).
    final httpClient = client ?? _sharedClient;
    String primaryError;

    {
      try {
        final primary = await _translateWithGoogle(
          httpClient,
          value,
          sl,
          tl,
          timeout,
        );
        if (primary.isNotEmpty) {
          if (useCache) _putCache(cacheKey, primary);
          return MinamiTranslationResult(text: primary, provider: 'google');
        }
        primaryError = minamiTr('Dịch vụ dịch chính trả về nội dung trống.');
      } on TimeoutException {
        primaryError = minamiTr('Dịch vụ dịch chính quá thời gian chờ.');
      } on http.ClientException {
        primaryError = minamiTr('Lỗi mạng hoặc CORS khi gọi dịch vụ dịch chính.');
      } on MinamiTranslationException catch (e) {
        primaryError = e.message;
      } catch (_) {
        primaryError = minamiTr('Dịch vụ dịch chính tạm thời không khả dụng.');
      }

      try {
        final fallback = await _translateWithMyMemory(
          httpClient,
          value,
          sl,
          tl,
          // Conversation latency budget: primary 5s + fallback 4s worst
          // case, instead of 8s + 8s of silence between two speakers.
          timeout > const Duration(seconds: 4)
              ? const Duration(seconds: 4)
              : timeout,
        );
        if (fallback.isNotEmpty) {
          if (useCache) _putCache(cacheKey, fallback);
          return MinamiTranslationResult(
            text: fallback,
            provider: 'mymemory',
            usedFallback: true,
          );
        }
      } on TimeoutException {
        throw MinamiTranslationException(
          minamiTr('Dịch vụ dịch quá thời gian chờ (timeout). Vui lòng kiểm tra mạng và thử lại.'),
        );
      } on http.ClientException {
        throw MinamiTranslationException(
          minamiTr('Không kết nối được dịch vụ dịch (có thể do mất mạng hoặc trình duyệt chặn CORS).'),
        );
      } on MinamiTranslationException {
        rethrow;
      } catch (_) {
        // Fall through to combined error message below.
      }

      throw MinamiTranslationException(primaryError);
    }
  }

  static Future<String> _translateWithGoogle(
    http.Client client,
    String text,
    String sl,
    String tl,
    Duration timeout,
  ) async {
    final uri = Uri.https('translate.googleapis.com', '/translate_a/single', {
      'client': 'gtx',
      'sl': sl,
      'tl': tl,
      'dt': 't',
      'q': text,
    });
    final response = await client.get(uri).timeout(timeout);
    if (response.statusCode == 429) {
      throw MinamiTranslationException(
        minamiTr('Dịch vụ dịch tạm giới hạn tốc độ (HTTP 429). Vui lòng thử lại sau ít phút.'),
      );
    }
    if (response.statusCode != 200) {
      throw MinamiTranslationException(
        minamiTrf('Dịch vụ dịch trả về mã HTTP {code}.', {'code': response.statusCode}),
      );
    }
    final decoded = jsonDecode(utf8.decode(response.bodyBytes, allowMalformed: true));
    if (decoded is! List || decoded.isEmpty || decoded.first is! List) {
      throw const FormatException('Invalid Google Translate response shape');
    }
    final segments = decoded.first as List<dynamic>;
    return segments
        .whereType<List<dynamic>>()
        .map((part) => part.isNotEmpty ? (part.first?.toString() ?? '') : '')
        .join()
        .trim();
  }

  static Future<String> _translateWithMyMemory(
    http.Client client,
    String text,
    String sl,
    String tl,
    Duration timeout,
  ) async {
    final uri = Uri.https('api.mymemory.translated.net', '/get', {
      'q': text,
      'langpair': '$sl|$tl',
    });
    final response = await client.get(uri).timeout(timeout);
    if (response.statusCode == 429) {
      throw MinamiTranslationException(
        minamiTr('Dịch vụ dịch dự phòng tạm giới hạn lượt dùng (HTTP 429).'),
      );
    }
    if (response.statusCode != 200) {
      throw MinamiTranslationException(
        minamiTrf('Dịch vụ dịch dự phòng trả về mã HTTP {code}.', {'code': response.statusCode}),
      );
    }
    final decoded = jsonDecode(utf8.decode(response.bodyBytes, allowMalformed: true));
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Invalid MyMemory response shape');
    }
    final status = decoded['responseStatus'];
    if (status is num && status != 200) {
      throw MinamiTranslationException(
        minamiTrf('Dịch vụ dịch dự phòng chưa thể xử lý (mã {code}).', {'code': status}),
      );
    }
    final data = decoded['responseData'];
    if (data is Map<String, dynamic>) {
      final translated = (data['translatedText'] ?? '').toString().trim();
      if (translated.isNotEmpty &&
          !translated.toUpperCase().startsWith('MYMEMORY WARNING')) {
        return translated;
      }
    }
    return '';
  }
}
