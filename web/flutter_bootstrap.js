{{flutter_js}}
{{flutter_build_config}}
// MINAMI v2027.01.02.9: deliberately load WITHOUT serviceWorkerSettings.
//
// Flutter deprecated service worker only
// registers when a service-worker registration already exists, then it
// unregisters itself and reloads every client (client.navigate). Since
// PR #134 registered our own /minami_sw.js for fast repeat loads, the
// next visit saw that registration, installed Flutter's worker, and
// force-reloaded the page: white screen / slow open / dictionary search
// interrupted on phones and in the Facebook webview, every other visit.
//
// Loading with no serviceWorkerSettings makes the Flutter loader skip
// service-worker handling entirely, so /minami_sw.js is the only worker
// and nothing reloads the page behind the user's back.
_flutter.loader.load();
