// MINAMI fast-load service worker (v2027.01.02.8).
// Cache-first/stale-while-revalidate ONLY for heavy, effectively immutable
// assets (3D models, game photos, CJK font, dictionary.json, model-viewer,
// Three.js CDN). HTML, flutter_bootstrap.js, main.dart.js and CanvasKit
// are NEVER cached here:
// - HTML/bootstrap/main: a new deploy is picked up immediately.
// - CanvasKit: the engine JS/wasm must match the deployed main.dart.js
//   build; serving a stale cached engine next to a fresh bundle can
//   white-screen the app. HTTP caching (ETag) covers repeat loads.
// This is the ONLY service worker: web/flutter_bootstrap.js loads Flutter
// without serviceWorkerSettings so Flutter's deprecated worker never
// registers, unregisters and force-reloads the page (the v7 white-screen
// / slow-dictionary regression on phones and Facebook webview).
const CACHE = 'minami-assets-v8';
const HEAVY = [
  /\/assets\/assets\/models\//,
  /\/assets\/assets\/images\//,
  /\/assets\/assets\/fonts\//,
  /\/assets\/assets\/dictionary\.json$/,
  /model-viewer\.min\.js$/,
  /cdn\.jsdelivr\.net\/npm\/three@/,
];

self.addEventListener('install', (event) => {
  self.skipWaiting();
});

self.addEventListener('activate', (event) => {
  event.waitUntil(
    caches.keys()
      .then((keys) => Promise.all(
        keys.filter((k) => k.startsWith('minami-assets-') && k !== CACHE)
            .map((k) => caches.delete(k))))
      .then(() => self.clients.claim())
  );
});

self.addEventListener('fetch', (event) => {
  const req = event.request;
  if (req.method !== 'GET') return;
  const url = new URL(req.url);
  if (!HEAVY.some((re) => re.test(url.href))) return; // network as usual
  event.respondWith(
    caches.open(CACHE).then(async (cache) => {
      const hit = await cache.match(req, {ignoreSearch: true});
      const refresh = fetch(req).then((res) => {
        if (res && (res.ok || res.type === 'opaque')) {
          cache.put(req, res.clone());
        }
        return res;
      }).catch(() => hit);
      // Serve cache instantly (repeat visits / game reopen), refresh behind.
      return hit || refresh;
    })
  );
});
