// Hearts offline shell. Pages: network first, cached copy when offline.
// Wallhaven thumbnails: cached as they're seen (at most 120), so the grid
// still shows offline. Full-size images are never cached (too big).
// The CSP on /sw.js governs this worker's own fetches: it must allow
// connect-src th.wallhaven.cc, or every thumbnail fails (see _headers).
const SHELL = "hearts-shell-v2";
const THUMBS = "hearts-thumbs-v2";

self.addEventListener("install", (e) => {
  e.waitUntil(caches.open(SHELL).then((c) => c.addAll(["/", "/manifest.webmanifest"])).then(() => self.skipWaiting()));
});
self.addEventListener("activate", (e) => {
  e.waitUntil(
    caches.keys()
      .then((keys) => Promise.all(keys.filter((k) => k !== SHELL && k !== THUMBS).map((k) => caches.delete(k))))
      .then(() => self.clients.claim()),
  );
});

self.addEventListener("fetch", (e) => {
  const req = e.request;
  if (req.method !== "GET") return;
  const url = new URL(req.url);

  if (url.hostname === "th.wallhaven.cc") {
    e.respondWith(
      caches.open(THUMBS).then(async (c) => {
        const hit = await c.match(req);
        if (hit) return hit;
        const res = await fetch(req);
        if (res.ok || res.type === "opaque") {
          // Caching is a bonus: a full quota must never cost the image.
          try {
            await c.put(req, res.clone());
            const keys = await c.keys();
            for (const k of keys.slice(0, Math.max(0, keys.length - 120))) await c.delete(k);
          } catch {}
        }
        return res;
      }).catch(() => fetch(req)),
    );
    return;
  }

  if (url.origin !== self.location.origin) return;
  if (req.mode === "navigate" || url.pathname.startsWith("/_next/static/") || url.pathname.startsWith("/icons/")) {
    e.respondWith(
      fetch(req)
        .then((res) => {
          if (res.ok) { const copy = res.clone(); caches.open(SHELL).then((c) => c.put(req, copy)); }
          return res;
        })
        .catch(() => caches.match(req).then((hit) => hit || caches.match("/"))),
    );
  }
});
