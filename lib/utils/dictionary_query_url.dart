/// Keep the current dictionary query in the page URL (`?q=...`).
///
/// Loading the ~9.8MB general-dictionary CSV can make a phone or an
/// in-app browser reload the page under memory pressure. When the query
/// already lives in the URL, the restarted app reads it back through the
/// existing `q` route parameter and the learner keeps their search and
/// its instant offline results instead of starting from an empty box.
import 'dictionary_query_url_stub.dart'
    if (dart.library.html) 'dictionary_query_url_web.dart' as platform;

/// [base] with its `q` parameter set to [query] (removed when empty).
/// Every other parameter (utm_*, tab, ...) and the fragment are kept.
Uri dictionaryUrlWithQuery(Uri base, String query) {
  final params = Map<String, String>.from(base.queryParameters);
  final trimmed = query.trim();
  if (trimmed.isEmpty) {
    params.remove('q');
  } else {
    params['q'] = trimmed;
  }
  return base.replace(
    queryParameters: params.isEmpty ? null : params,
  );
}

/// Replace the address-bar URL with `?q=<query>` without reloading.
/// No-op off the web and never throws: search must keep working even
/// where history access is blocked.
void syncDictionaryQueryToUrl(String query) {
  try {
    // Only on routes that restore q on reload; elsewhere (e.g. /register)
    // tagging ?q= onto the URL would lose the search and pollute Back.
    const restorablePaths = {'/', '/dictionary', '/dictionary-ja'};
    if (!restorablePaths.contains(Uri.base.path)) return;
    platform.replaceDictionaryUrl(dictionaryUrlWithQuery(Uri.base, query));
  } catch (_) {
    // Keeping the query in the text field is the fallback.
  }
}
