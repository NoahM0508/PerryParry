const version = "4804380f2c2f3cbe35f362233bdefe295d87ae915b12a5da88f5fe5aed9fba00";
const inventory = {"LUCIDE-LICENSE.txt":"sha256-tJUEe9k6mwaRNREHb1BNq6F9W76z4GUPO7U6QiAynFc=","_app/immutable/assets/2.BHvDUUQT.css":"sha256-Ec4Znud6A6so1n73us6ZXMTp5/S8bZcBU+kGHzzJuho=","_app/immutable/assets/Backgroundmusic.D0JaT48C.mp3":"sha256-wtK4BxY3mmbSiA9iBHkaOoK0a9c2mrz1DQ4+cuq/4rI=","_app/immutable/chunks/BEtqgCPF.js":"sha256-mAOX+WARBKNtiWRjDnTju8ylMarQAE6JuHpMu7KcRt0=","_app/immutable/chunks/Bjy-W4x2.js":"sha256-8HQkdYMY3WtfMrD+jenS/7jZehfIQXWGJtGLoPqgRWo=","_app/immutable/chunks/DRe74cUj.js":"sha256-eM3acZI4qrwnbbSNE2lOMwAE6oDjpXNSFmXsh4Pq4xs=","_app/immutable/chunks/lLknfWHO.js":"sha256-DgbAQa0TIvZfhwhKGPRBrRcepUQrrlLgE4GrCGsrOPs=","_app/immutable/entry/app.BDGADMTu.js":"sha256-mLxssIeNhNSxzYnd2HRg9t+1DzcoKlVXikroFRyAoPI=","_app/immutable/entry/start.Bju93EqR.js":"sha256-xTLSaWDsPJD75/tOmkDILwZ/2WKyWbD94RtPIUZajYA=","_app/immutable/nodes/0.BYDxMNr2.js":"sha256-hXemh/cNa1HMfPIaKn0vDKkWXTclBqG+wL4Ae1lR9k8=","_app/immutable/nodes/1.CYw1Q5Yz.js":"sha256-upedZQz5d2QovssEA9X91yhrLK71n4SR2v98WD4UWho=","_app/immutable/nodes/2.CFdwrrjY.js":"sha256-N6qPIKnMN/z+FNpm/170O24dUowZyRVZNYOxkEnLr58=","_app/version.json":"sha256-iF9NISSM6A0ktJrDkvvRcSICw/cn4/LImaBeReLKP7Q=","game/index.apple-touch-icon.png":"sha256-FvMywO5JQf69v+c+E0+Qyc+BgC3/Cm1o95N9+84cSzc=","game/index.audio.position.worklet.js":"sha256-lWOnHM8B5Aiyyjf1oMmUWknwPCSXHDx7iLwMjwR6dKk=","game/index.audio.worklet.js":"sha256-W0dqnJzmQsDuQlZDbRvDHZw4+GisoPmo4qV8GNLewqM=","game/index.html":"sha256-pgL/alFRBj7LNLuo1Rt5O8meAUaZm0TLirS2qYkUL8k=","game/index.icon.png":"sha256-a0XvbqpAa6Zepay+JhiQMf+N9WHymjvypdO/bLniRNQ=","game/index.js":"sha256-xDDQ6Pv9u3VrGAnve1u1oxMTJe0QC9I8j/nzUxKbvRY=","game/index.pck":"sha256-fzvhxVzMwariHL1RBbNQLApQVE8pL7tViEy1Ml1YB+4=","game/index.png":"sha256-PLRJXAuY375LZjy/K2g2RzVyM5vrZtkCNniTFipwvg4=","game/index.wasm":"sha256-/5pt0ShiVoDlYUTGgUQ5fDroEY97SvI63oXlre5ERuA=","index.html":"sha256-E6JIos+Ahe2EycRGU0HsBWliFJ/6cRGUKBCmBXCSLo8=","manifest.webmanifest":"sha256-LXVN67SfJkR3WAzYv+p0Ha0jMqkNJb1y8qJxtUOpzQQ=","perry-180.png":"sha256-jGmrWXWwy7bZDMBEYRSg6Dh8rQx94aikwAsAjArc7Vs=","perry-192.png":"sha256-fy0sCTtejaDDJSc3Y423EJrWsuWY4H3dmZ92Bpk088o=","perry-512.png":"sha256-z0quCgFUOQ6rFZw4ezWi1/dAYYQ0Ew7yHZlphQ5xClM="};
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
