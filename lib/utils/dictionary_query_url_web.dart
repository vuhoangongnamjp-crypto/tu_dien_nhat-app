import 'dart:html' as html;

/// Update the address bar in place; no navigation, no reload, and the
/// current history entry is reused so Back still leaves the dictionary.
void replaceDictionaryUrl(Uri uri) {
  // Preserve Flutter web's history state so Back/Forward keep working.
  html.window.history.replaceState(html.window.history.state, '', uri.toString());
}
