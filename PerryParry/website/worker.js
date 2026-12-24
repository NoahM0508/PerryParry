// pages.mjs embeds the exact release inventory and version.
const prefix = 'perry-parry-pages-';
const current = prefix + version;
const root = self.registration.scope;

self.addEventListener('install', event => {
  // addAll commits atomically. Reject mixed releases during Pages propagation.
  event.waitUntil(caches.open(current).then(cache => cache.addAll(
    Object.entries(inventory).map(([file, integrity]) =>
      new Request(new URL(file, root), { cache: 'reload', integrity }))
  )));
});

// Let the previous worker serve open games until every client closes.
self.addEventListener('activate', event => {
  event.waitUntil((async () => {
    for (const key of await caches.keys()) {
      if (key.startsWith(prefix) && key !== current) await caches.delete(key);
    }
    await self.clients.claim();
  })());
});

self.addEventListener('fetch', event => {
  const { request } = event;
  if (!request.url.startsWith(root) || !['GET', 'HEAD'].includes(request.method)) return;
  const file = request.url.slice(root.length).split('?')[0] || 'index.html';
  if (!Object.hasOwn(inventory, file)) return;
  event.respondWith((async () => {
    const cache = await caches.open(current);
    const hit = await cache.match(new URL(file, root), { ignoreVary: true });
    if (!hit) return fetch(request);
    // Game.svelte checks the export with HEAD before creating the iframe.
    if (request.method === 'HEAD') return new Response(null, { headers: hit.headers });
    return hit;
  })());
});
