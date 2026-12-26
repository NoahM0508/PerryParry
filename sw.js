const version = "a47f78236caa9532c276a73bef54c892cbf9e917dba5c53e92a50b0a2fd14c4e";
const inventory = {"LUCIDE-LICENSE.txt":"sha256-tJUEe9k6mwaRNREHb1BNq6F9W76z4GUPO7U6QiAynFc=","_app/immutable/assets/2.BHvDUUQT.css":"sha256-Ec4Znud6A6so1n73us6ZXMTp5/S8bZcBU+kGHzzJuho=","_app/immutable/assets/Backgroundmusic.D0JaT48C.mp3":"sha256-wtK4BxY3mmbSiA9iBHkaOoK0a9c2mrz1DQ4+cuq/4rI=","_app/immutable/chunks/BEtqgCPF.js":"sha256-mAOX+WARBKNtiWRjDnTju8ylMarQAE6JuHpMu7KcRt0=","_app/immutable/chunks/Bjy-W4x2.js":"sha256-8HQkdYMY3WtfMrD+jenS/7jZehfIQXWGJtGLoPqgRWo=","_app/immutable/chunks/BuiesWzT.js":"sha256-Pjr4VfoUX3MXDX83cHtShv83gbX1zANiKl44i41/46c=","_app/immutable/chunks/DRe74cUj.js":"sha256-eM3acZI4qrwnbbSNE2lOMwAE6oDjpXNSFmXsh4Pq4xs=","_app/immutable/entry/app.fbQe84Kd.js":"sha256-sQFkVosqasS7+VfainNl5kedmbuRK26L+EcGTBvNLTw=","_app/immutable/entry/start.cyVibH-G.js":"sha256-lrEua2nhzsfiNM1nH/gbHYmmRMykeZv8p8imNY1fG/8=","_app/immutable/nodes/0.BYDxMNr2.js":"sha256-hXemh/cNa1HMfPIaKn0vDKkWXTclBqG+wL4Ae1lR9k8=","_app/immutable/nodes/1.C_MhvDOM.js":"sha256-ggkRDmR/OCLsJ+CVT+BO0V0DZKcyeyI/7dS5yxPgDPk=","_app/immutable/nodes/2.BfK0zFem.js":"sha256-1qgJAKFZ1ub7UWj0d80XtCgIJ9Ewb1Xy1NJaEOtqzNw=","_app/version.json":"sha256-hQYz9kct8NAgLsfta/24FPCjdCKbTq0sllPD6J4+MKQ=","game/index.apple-touch-icon.png":"sha256-FvMywO5JQf69v+c+E0+Qyc+BgC3/Cm1o95N9+84cSzc=","game/index.audio.position.worklet.js":"sha256-lWOnHM8B5Aiyyjf1oMmUWknwPCSXHDx7iLwMjwR6dKk=","game/index.audio.worklet.js":"sha256-W0dqnJzmQsDuQlZDbRvDHZw4+GisoPmo4qV8GNLewqM=","game/index.html":"sha256-FNUg2JmfGEgT0BFzvaMOJ0ojIU1wA22j44kJ6biu9Fs=","game/index.icon.png":"sha256-a0XvbqpAa6Zepay+JhiQMf+N9WHymjvypdO/bLniRNQ=","game/index.js":"sha256-xDDQ6Pv9u3VrGAnve1u1oxMTJe0QC9I8j/nzUxKbvRY=","game/index.pck":"sha256-tEwVv/ubDZ6oEKeTfKQimDqjhvO9YB/0JsvG+NAL9v0=","game/index.png":"sha256-PLRJXAuY375LZjy/K2g2RzVyM5vrZtkCNniTFipwvg4=","game/index.wasm":"sha256-/5pt0ShiVoDlYUTGgUQ5fDroEY97SvI63oXlre5ERuA=","index.html":"sha256-RqRm+mv2dOorHrNWc2OzbYY1qYdedurZ1dYLCGZCutg=","manifest.webmanifest":"sha256-LXVN67SfJkR3WAzYv+p0Ha0jMqkNJb1y8qJxtUOpzQQ=","perry-180.png":"sha256-jGmrWXWwy7bZDMBEYRSg6Dh8rQx94aikwAsAjArc7Vs=","perry-192.png":"sha256-fy0sCTtejaDDJSc3Y423EJrWsuWY4H3dmZ92Bpk088o=","perry-512.png":"sha256-z0quCgFUOQ6rFZw4ezWi1/dAYYQ0Ew7yHZlphQ5xClM="};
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
