const CACHE = 'gtsc-static-__REVISION__';
const STATIC_FILES = new Set([...__ASSETS__, '/webapp-offline.css', '/webapp-reconnect.js']);
const OFFLINE = '/webapp-offline.html';
self.addEventListener('install', event => {
  event.waitUntil(caches.open(CACHE).then(async cache => {
    await cache.addAll([OFFLINE, '/webapp-offline.css', '/webapp-reconnect.js']);
    await self.skipWaiting();
  }));
});
self.addEventListener('activate', event => {
  event.waitUntil(caches.keys().then(async keys => {
    await Promise.all(keys.filter(key => key.startsWith('gtsc-static-') && key !== CACHE).map(key => caches.delete(key)));
    await self.clients.claim();
  }));
});
self.addEventListener('fetch', event => {
  const request = event.request;
  const url = new URL(request.url);
  // Account data, uploaded photos, OTPs, PDFs, payments and all mutations stay online.
  if (request.method !== 'GET' || url.origin !== self.location.origin || url.pathname.startsWith('/api/') || url.pathname.startsWith('/admin') || url.pathname === '/get_report.php') return;
  if (request.mode === 'navigate') {
    event.respondWith(fetch(request).catch(() => caches.match(OFFLINE)));
    return;
  }
  if (!STATIC_FILES.has(url.pathname)) return;
  event.respondWith(caches.open(CACHE).then(async cache => {
    const saved = await cache.match(request, {ignoreSearch: true});
    const wasm = url.pathname.endsWith('.wasm');
    if (saved && (!wasm || saved.headers.get('Content-Type')?.split(';')[0] === 'application/wasm')) return saved;
    const response = await fetch(request, {cache: 'reload'});
    if (response.ok && response.type === 'basic') await cache.put(request, response.clone());
    return response;
  }));
});
