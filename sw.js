// RoadMate redesign service worker (r1).
// Isolated cache series "roadmate-design-*" so the redesign can never
// poison the live app's cache or update checks, and vice versa.
// Shell files are network-first; live data always comes from network.
const CACHE = "roadmate-design-r1";
const SHELL = ["./", "./index.html", "./manifest.json", "./icon.svg"];

async function fetchNoStore(url) {
  return fetch(url, { cache: "no-store", credentials: "same-origin" });
}

self.addEventListener("install", (e) => {
  e.waitUntil((async () => {
    const cache = await caches.open(CACHE);
    await Promise.allSettled(SHELL.map(async (path) => {
      const url = new URL(path, self.registration.scope).href;
      const response = await fetchNoStore(url);
      if (response && response.ok) await cache.put(path, response.clone());
    }));
    await self.skipWaiting();
  })());
});

self.addEventListener("message", (e) => {
  if (e.data && e.data.type === "SKIP_WAITING") self.skipWaiting();
});

self.addEventListener("activate", (e) => {
  e.waitUntil((async () => {
    const keys = await caches.keys();
    await Promise.all(keys
      .filter((k) => k.startsWith("roadmate-design-") && k !== CACHE)
      .map((k) => caches.delete(k)));
    await self.clients.claim();
  })());
});

self.addEventListener("fetch", (e) => {
  if (e.request.method !== "GET") return;
  const url = new URL(e.request.url);
  // Never cache API / realtime / map tiles / CDN scripts.
  if (url.origin !== self.location.origin) return;

  const isShell = e.request.mode === "navigate"
    || url.pathname.endsWith("/")
    || url.pathname.endsWith("/index.html")
    || url.pathname.endsWith("/manifest.json")
    || url.pathname.endsWith("/icon.svg")
    || url.pathname.endsWith("/sw.js");

  if (isShell) {
    e.respondWith((async () => {
      try {
        const response = await fetchNoStore(e.request.url);
        if (response && response.ok
            && (e.request.mode === "navigate" || url.pathname.endsWith("/index.html") || url.pathname.endsWith("/"))) {
          const cache = await caches.open(CACHE);
          await cache.put("./index.html", response.clone());
        }
        return response;
      } catch (_) {
        const cached = await caches.match("./index.html", { ignoreSearch: true })
          || await caches.match(e.request, { ignoreSearch: true });
        if (cached) return cached;
        throw _;
      }
    })());
  }
});
