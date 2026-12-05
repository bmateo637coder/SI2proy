/* La compilación reemplaza los marcadores con archivos y hash de esta versión. */
const VERSION = "4c30bd90a2b761ff";
const CACHE = `raices-shell-${VERSION}`;
const PRECACHE = ["avisos-sw.js","chunk-7aqp25Ku.js","chunk-B9M0x9SB.js","chunk-Bqiznuzk.js","chunk-BrizI3SS.js","chunk-C2GIuftg.js","chunk-C7S0rOjH.js","chunk-CT3D3Vr7.js","chunk-CUmjHvfm.js","chunk-CWaqMoy2.js","chunk-CXsC9rot.js","chunk-CYFtkNDx.js","chunk-C_6nZA9C.js","chunk-Cad7Oo8A.js","chunk-Cj4SYcWz.js","chunk-CjiV1-lI.js","chunk-CpgBK1Cd.js","chunk-CqN9KYTU.js","chunk-Ct4PCP3E.js","chunk-Cwdjsf1F.js","chunk-CxmojmDM.js","chunk-D189xf7l.js","chunk-D1b2w7QB.js","chunk-D47EXnsq.js","chunk-D6a4Qses.js","chunk-DFeb3Edr.js","chunk-DYDrHblX.js","chunk-Dc2-5yqR.js","chunk-DoU3gwKq.js","chunk-DubvT3_7.js","favicon.ico","firebase-sw.js","icons/icon-192.png","icons/icon-512.png","index.html","main-G6PR6LKB.js","manifest.webmanifest","media/layers-2x-TBM42ERR.png","media/layers-55W3Q4RM.png","media/marker-icon-2V3QKKVC.png","polyfills-LVNOU2XZ.js","styles-UH5ZKXUT.css"];
self.addEventListener('install', event => {
  event.waitUntil(caches.open(CACHE).then(cache => cache.addAll(PRECACHE.map(path => new URL(path, self.registration.scope).href))));
});
self.addEventListener('activate', event => {
  event.waitUntil(caches.keys().then(keys => Promise.all(keys.filter(key => key.startsWith('raices-shell-') && key !== CACHE).map(key => caches.delete(key)))));
});
self.addEventListener('fetch', event => {
  const url = new URL(event.request.url);
  const scope = new URL(self.registration.scope);
  if (event.request.method !== 'GET' || url.origin !== scope.origin || event.request.headers.has('Authorization')) return;
  // Solo se almacena el shell público. Los datos empresariales van a IndexedDB por cuenta.
  if (event.request.mode === 'navigate' && url.pathname.startsWith(scope.pathname)) {
    event.respondWith(fetch(event.request).catch(() => caches.open(CACHE).then(cache => cache.match(new URL('index.html', scope).href))));
    return;
  }
  const known = PRECACHE.some(path => new URL(path, scope).href === url.href);
  if (known) event.respondWith(caches.open(CACHE).then(async cache => (await cache.match(event.request)) || fetch(event.request)));
});
