/// Utilities for sanitizing SNS share URLs before copying or sharing.
class ShareLinkUtils {
  ShareLinkUtils._();

  static const Set<String> _exactTrackingParams = {
    'fbclid',
    'gclid',
    'igshid',
    'igsh',
    'ttclid',
    'yclid',
    'mc_cid',
    'mc_eid',
    'fb_action_ids',
    'fb_action_types',
    'fb_source',
    'si',
  };

  /// Returns true when a query parameter is a known SNS/ad tracking parameter.
  static bool isTrackingParam(String key) {
    final normalized = key.trim().toLowerCase();
    return normalized.startsWith('utm_') ||
        _exactTrackingParams.contains(normalized);
  }

  /// Strips tracking parameters while preserving functional query params and hash.
  static Uri stripTrackingParams(Uri uri) {
    if (uri.queryParametersAll.isEmpty) return uri;
    final filtered = <String, List<String>>{};
    var changed = false;
    uri.queryParametersAll.forEach((key, values) {
      if (isTrackingParam(key)) {
        changed = true;
      } else {
        filtered[key] = values;
      }
    });
    if (!changed) return uri;
    if (filtered.isEmpty) {
      return Uri(
        scheme: uri.scheme,
        userInfo: uri.userInfo,
        host: uri.host,
        port: uri.hasPort ? uri.port : null,
        path: uri.path,
        fragment: uri.hasFragment ? uri.fragment : null,
      );
    }
    return uri.replace(queryParameters: filtered);
  }

  /// Cleans a raw URL string. If parsing fails, returns the input unchanged.
  static String cleanShareUrl(String rawUrl) {
    final trimmed = rawUrl.trim();
    if (trimmed.isEmpty) return trimmed;
    final parsed = Uri.tryParse(trimmed);
    if (parsed == null) return trimmed;
    return stripTrackingParams(parsed).toString();
  }
}
