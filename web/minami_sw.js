// MINAMI fast-load service worker (v2027.01.02.7).
// Cache-first/stale-while-revalidate ONLY for heavy, effectively immutable
// assets (CanvasKit wasm ~3MB, 3D models, game photos, CJK font,
// model-viewer, Three.js CDN). HTML, flutter_bootstrap.js and main.dart.js
// are never cached here, so a new deploy is picked up immediately and a
// stale bundle can never white-screen the app.
const CACHE = 'minami-assets-v7';
const HEAVY = [
  /\/canvaskit\//,
  /\/assets\/assets\/models\//,
  /\/assets\/assets\/images\//,
  /\/assets\/assets\/fonts\//,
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
