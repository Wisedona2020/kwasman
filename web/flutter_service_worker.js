'use strict';

// Kwasman Links Ventures — PWA service worker.
// Cache-first for the app shell so the installed app opens offline.

// Bump this whenever the app shell changes. The page compares the running
// worker's cache name against the freshly-fetched one to detect an update.
//
// v4: the project moved to kwasmanlink. The v3 cache still holds the old
// main.dart.js, which boots against a dead Firebase project and never
// paints — the splash stayed up forever. Bumping the name is what evicts it.
const CACHE_NAME = 'kwasman-v6';

// App shell: the minimum needed to boot the Flutter web app.
const APP_SHELL = [
  './',
  '/',
  'index.html',
  'manifest.json',
  'flutter_bootstrap.js',
  'flutter.js',
  'main.dart.js',
  'flutter_service_worker.js',
  'favicon.ico',
  'icons/Icon-192.png',
  'icons/Icon-512.png',
  'icons/Icon-maskable-192.png',
  'icons/Icon-maskable-512.png',
  'apple-touch-icon.png',
  // CanvasKit is ~7 MB and gates the first frame. Precaching it here means a
  // repeat visit paints without waiting on it at all. It is served from our
  // own origin (see canvasKitBaseUrl in index.html), so it is same-origin and
  // cacheable — the gstatic.com copy was not.
  'canvaskit/canvaskit.wasm',
  'canvaskit/canvaskit.js',
];

self.addEventListener('install', (event) => {
  event.waitUntil(
    caches.open(CACHE_NAME)
      // addAll fails the whole install if any single file 404s, so add
      // each entry independently and tolerate misses (e.g. flutter.js).
      .then((cache) => Promise.all(
        APP_SHELL.map((url) =>
          cache.add(url).catch(() => {
            console.warn('[sw] skipped precache:', url);
          })
        )
      ))
      .then(() => self.skipWaiting())
  );
});

self.addEventListener('activate', (event) => {
  event.waitUntil(
    caches.keys()
      .then((keys) => Promise.all(
        keys.filter((k) => k !== CACHE_NAME).map((k) => caches.delete(k))
      ))
      .then(() => self.clients.claim())
  );
});

// The page asks for this when the user accepts an update. skipWaiting()
// alone is not enough: the new worker activates but the page keeps running
// the old JS until it reloads, so we tell the page to reload once we are in
// control.
self.addEventListener('message', (event) => {
  const data = event.data || {};
  if (data.type === 'SKIP_WAITING') {
    self.skipWaiting();
  }
  if (data.type === 'GET_VERSION') {
    const reply = { type: 'VERSION', cacheName: CACHE_NAME };
    if (event.ports && event.ports[0]) {
      event.ports[0].postMessage(reply);
    } else if (event.source) {
      event.source.postMessage(reply);
    }
  }
});

self.addEventListener('fetch', (event) => {
  const req = event.request;

  // Only handle same-origin GETs. Firebase/API calls go straight to network.
  if (req.method !== 'GET') return;
  const url = new URL(req.url);
  if (url.origin !== self.location.origin) return;

  // Navigations: serve the cached shell so the app opens offline.
  if (req.mode === 'navigate') {
    event.respondWith(
      fetch(req)
        .then((res) => {
          const copy = res.clone();
          // Store under both keys the fallback chain looks for, so a later
          // offline navigation finds the shell regardless of which it asks.
          caches.open(CACHE_NAME).then((c) => Promise.all([
            c.put('index.html', copy.clone()),
            c.put('/', copy),
          ]));
          return res;
        })
        // Offline: fall back to the cached shell. Try every key the shell may
        // have been stored under — an installed PWA navigates to `/`, while
        // the precache list also holds `./` and `index.html`. Matching only
        // one of them left the installed app with a rejected respondWith
        // (blank screen) whenever the key differed.
        .catch(() => caches.match('index.html')
          .then((r) => r || caches.match('/'))
          .then((r) => r || caches.match('./')))
    );
    return;
  }

  // The app bundle must never be served stale: a cached main.dart.js that
  // boots against a retired Firebase project leaves the splash up forever.
  // Network-first, cache only as the offline fallback.
  if (url.pathname.endsWith('/main.dart.js') ||
      url.pathname.endsWith('/flutter_bootstrap.js')) {
    event.respondWith(
      fetch(req)
        .then((res) => {
          if (res && res.status === 200 && res.type === 'basic') {
            const copy = res.clone();
            caches.open(CACHE_NAME).then((c) => c.put(req, copy));
          }
          return res;
        })
        .catch(() => caches.match(req))
    );
    return;
  }

  // Everything else: cache-first, falling back to network and caching it.
  event.respondWith(
    caches.match(req).then((cached) => {
      if (cached) return cached;
      return fetch(req).then((res) => {
        if (res && res.status === 200 && res.type === 'basic') {
          const copy = res.clone();
          caches.open(CACHE_NAME).then((c) => c.put(req, copy));
        }
        return res;
      });
    })
  );
});
