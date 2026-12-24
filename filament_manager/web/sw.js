// Service Worker: App-Shell offline verfügbar (Daten liegen in IndexedDB).
const CACHE = 'filament-manager-v22';
const ASSETS = ['./', './index.html', './style.css', './app.js', './logic.js', './db.js', './zip.js', './importer.js', './sync.js', './mesh.js', './special.js', './pdfdoc.js', './pdftext.js', './lib/pdf.min.js', './lib/pdf.worker.min.js', './lib/jspdf.umd.min.js', './manifest.json', './icon.svg', './icon-192.png', './icon-512.png'];

self.addEventListener('install', (e) => {
  e.waitUntil(caches.open(CACHE).then((c) => c.addAll(ASSETS)));
  self.skipWaiting();
});

self.addEventListener('activate', (e) => {
  e.waitUntil(caches.keys().then((keys) => Promise.all(keys.filter((k) => k !== CACHE).map((k) => caches.delete(k)))));
  self.clients.claim();
});

// Netz zuerst (damit Updates sofort ankommen), offline aus dem Cache.
self.addEventListener('fetch', (e) => {
  if (e.request.method !== 'GET' || new URL(e.request.url).origin !== location.origin) return;
  e.respondWith(
    fetch(e.request)
      .then((res) => {
        const copy = res.clone();
        caches.open(CACHE).then((c) => c.put(e.request, copy));
        return res;
      })
      .catch(() => caches.match(e.request).then((r) => r || caches.match('./index.html'))),
  );
});
