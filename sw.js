// Offline support: the game's files come from the network when it is there (so updates arrive at once) and from the cache without it.
const CACHE = 'summa-v10';
const FILES = ['./', 'index.html', 'style.css', 'ui.js', 'cloud.js', 'i18n.js', 'logic.js', 'tools/bot.mjs', 'manifest.webmanifest', 'icons/icon-192.png', 'icons/icon-512.png', 'icons/icon-180.png', 'fonts/nunito-cyrillic.woff2', 'fonts/nunito-latin.woff2', 'fonts/manrope-cyrillic.woff2', 'fonts/manrope-latin.woff2', 'privacy.html'];

self.addEventListener('install', e => {
  e.waitUntil(caches.open(CACHE).then(c => c.addAll(FILES)).then(() => self.skipWaiting()));
});
self.addEventListener('activate', e => {
  e.waitUntil(caches.keys().then(keys => Promise.all(keys.filter(k => k !== CACHE).map(k => caches.delete(k)))).then(() => self.clients.claim()));
});
self.addEventListener('fetch', e => {
  const req = e.request;
  if (req.method !== 'GET') return;
  const url = new URL(req.url);
  const ours = url.origin === location.origin, font = /fonts\.(googleapis|gstatic)\.com$/.test(url.hostname);
  if (!ours && !font) return;
  if (url.pathname.startsWith('/_vercel/')) return;  // visit statistics: straight to the network, never cached
  e.respondWith(caches.open(CACHE).then(async c => {
    if (font) {                                        // fonts never change: cache first
      const hit = await c.match(req);
      if (hit) return hit;
      const res = await fetch(req); c.put(req, res.clone()); return res;
    }
    try {
      const res = await fetch(req);
      if (res.ok) c.put(req, res.clone());
      return res;
    } catch {
      return (await c.match(req, { ignoreSearch: true })) || (await c.match('./'));
    }
  }));
});
