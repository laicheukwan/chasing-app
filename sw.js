const CACHE_NAME = 'chasing-v2';
const CORE_ASSETS = [
  './',
  './index.html',
  './manifest.webmanifest',
  './logo.png',
  './icons/icon-180.png',
  './icons/icon-192.png',
  './icons/icon-512.png',
  './icons/icon-512-maskable.png'
];

self.addEventListener('install', (event) => {
  self.skipWaiting();
  event.waitUntil(
    caches.open(CACHE_NAME).then((cache) => cache.addAll(CORE_ASSETS.map((url) => new Request(url, { cache: 'reload' })))).catch(() => {})
  );
});

self.addEventListener('activate', (event) => {
  event.waitUntil(
    caches.keys().then((keys) =>
      Promise.all(keys.filter((k) => /^chasing-v\d+$/.test(k) && k !== CACHE_NAME).map((k) => caches.delete(k)))
    ).then(() => self.clients.claim())
  );
});

self.addEventListener('fetch', (event) => {
  const req = event.request;
  if (req.method !== 'GET') return;

  const url = new URL(req.url);
  if (url.origin !== self.location.origin) return;

  // 页面与共享行程优先从网络获取，离线时使用最近缓存。
  if (req.mode === 'navigate' || url.pathname.endsWith('/data/events.json')) {
    const isHome = req.mode === 'navigate' &&
      (url.pathname === new URL('./', self.registration.scope).pathname ||
       url.pathname === new URL('index.html', self.registration.scope).pathname);
    const cacheRequest = isHome ? './index.html' : req;
    event.respondWith((async () => {
      const cache = await caches.open(CACHE_NAME);
      try {
        const response = await fetch(req, { cache: 'no-cache' });
        if (response.ok) {
          await cache.put(cacheRequest, response.clone()).catch(() => {});
          return response;
        }
        if (response.status < 500) return response;
        return (await cache.match(cacheRequest)) || response;
      } catch {
        return (await cache.match(cacheRequest)) || Response.error();
      }
    })());
    return;
  }

  // 静态资源优先读缓存。
  event.respondWith(
    caches.match(req).then((cached) => {
      if (cached) return cached;
      return fetch(req)
        .then((res) => {
          if (res && res.ok) {
            const copy = res.clone();
            caches.open(CACHE_NAME).then((cache) => cache.put(req, copy));
          }
          return res;
        })
        .catch(() => {
          if (req.mode === 'navigate') {
            return caches.match('./index.html');
          }
        });
    })
  );
});
