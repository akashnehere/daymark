const CACHE_NAME = "daymark-pwa-v1";
const APP_SHELL = ["/", "/index.html", "/manifest.webmanifest", "/icons/icon-192.png", "/icons/icon-512.png", "/icons/apple-touch-icon.png"];

self.addEventListener("install", (event) => {
  event.waitUntil(
    caches.open(CACHE_NAME).then((cache) => cache.addAll(APP_SHELL)).catch(() => undefined)
  );
  self.skipWaiting();
});

self.addEventListener("activate", (event) => {
  event.waitUntil(
    caches.keys().then((keys) =>
      Promise.all(keys.filter((k) => k !== CACHE_NAME).map((k) => caches.delete(k)))
    )
  );
  self.clients.claim();
});

self.addEventListener("fetch", (event) => {
  const { request } = event;
  if (request.method !== "GET") return;
  const url = new URL(request.url);
  if (url.origin !== self.location.origin) return;

  if (request.mode === "navigate") {
    event.respondWith(
      fetch(request).catch(() => caches.match("/index.html"))
    );
    return;
  }

  event.respondWith(
    caches.match(request).then((cached) => {
      if (cached) return cached;
      return fetch(request).then((response) => {
        if (response && response.status === 200 && response.type === "basic") {
          const clone = response.clone();
          caches.open(CACHE_NAME).then((cache) => cache.put(request, clone));
        }
        return response;
      });
    })
  );
});

self.addEventListener("push", (event) => {
  if (!event.data) return;
  let payload = { title: "DayMark", body: "Time for your habit check-in.", habitId: "" };
  try {
    payload = { ...payload, ...event.data.json() };
  } catch {
    payload.body = event.data.text() || payload.body;
  }

  event.waitUntil(
    self.registration.showNotification(payload.title, {
      body: payload.body,
      icon: "/icons/icon-192.png",
      badge: "/icons/icon-192.png",
      tag: payload.habitId ? `daymark-habit-${payload.habitId}` : "daymark-habit",
      renotify: true,
      data: { habitId: payload.habitId, url: payload.habitId ? `/?habit=${payload.habitId}` : "/" }
    })
  );
});

self.addEventListener("notificationclick", (event) => {
  const notification = event.notification;
  const action = event.action || "";
  const habitId = notification.data?.habitId || "";
  notification.close();

  const targetUrl = habitId
    ? `/?habit=${encodeURIComponent(habitId)}${action ? `&action=${encodeURIComponent(action)}` : ""}`
    : "/";

  event.waitUntil(
    self.clients.matchAll({ type: "window", includeUncontrolled: true }).then((clients) => {
      for (const client of clients) {
        if (client.url.startsWith(self.location.origin)) {
          client.postMessage({ type: "DAYMARK_NOTIFICATION_ACTION", habitId, action });
          if ("focus" in client) return client.focus();
        }
      }
      return self.clients.openWindow(targetUrl);
    })
  );
});
