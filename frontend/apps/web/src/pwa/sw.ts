/// <reference lib="webworker" />
/**
 * Сервис-воркер сайта Donish: сайт ставится на телефон и открывается без связи.
 *
 * Собирается отдельно (см. pwa-plugin.ts): __PRECACHE__ — список файлов оболочки этой сборки,
 * __SW_VERSION__ — хеш сборки. Что именно сохраняется, описано в rules.ts.
 */
import {
  API_CACHE,
  API_MAX_ENTRIES,
  API_TIMEOUT_MS,
  CLEAR_USER_DATA_MESSAGE,
  MEDIA_CACHE,
  MEDIA_MAX_ENTRIES,
  NAVIGATION_TIMEOUT_MS,
  SHELL_CACHE_PREFIX,
  STATIC_CACHE,
  STATIC_MAX_ENTRIES,
  USER_DATA_CACHE_PREFIX,
  apiCacheKey,
  classifyRequest,
} from "./rules";
import { cacheFirst, networkFirst, type SwDeps } from "./strategies";

declare const self: ServiceWorkerGlobalScope;
declare const __PRECACHE__: string[];
declare const __SW_VERSION__: string;

const SHELL_CACHE = `${SHELL_CACHE_PREFIX}${__SW_VERSION__}`;
const SHELL = new Set(__PRECACHE__);
const SHELL_INDEX = "/index.html";

const deps: SwDeps = {
  caches: self.caches,
  fetch: (request) => self.fetch(request),
};

/** Растёт при выходе из аккаунта: ответы, запрошенные до выхода, уже не сохраняем. */
let generation = 0;

self.addEventListener("install", (event) => {
  event.waitUntil(
    (async () => {
      const cache = await self.caches.open(SHELL_CACHE);
      // По одному файлу и мимо HTTP-кэша: addAll падает целиком из-за любого файла.
      await Promise.all(
        __PRECACHE__.map(async (path) => {
          const response = await fetch(new Request(path, { cache: "reload" }));
          if (!response.ok) throw new Error(`precache ${path}: ${response.status}`);
          await cache.put(path, response);
        }),
      );
      // Новая версия сразу берёт управление: страницы всё равно загружаются из сети, пока она есть.
      await self.skipWaiting();
    })(),
  );
});

self.addEventListener("activate", (event) => {
  event.waitUntil(
    (async () => {
      const known = new Set([SHELL_CACHE, STATIC_CACHE, API_CACHE, MEDIA_CACHE]);
      const names = await self.caches.keys();
      await Promise.all(names.filter((name) => name.startsWith("donish-") && !known.has(name)).map((name) => self.caches.delete(name)));
      await self.clients.claim();
    })(),
  );
});

self.addEventListener("message", (event) => {
  const data = event.data as { type?: string } | null;
  if (data?.type !== CLEAR_USER_DATA_MESSAGE) return;
  generation += 1;
  event.waitUntil(
    self.caches.keys().then((names) => Promise.all(names.filter((name) => name.startsWith(USER_DATA_CACHE_PREFIX)).map((name) => self.caches.delete(name)))),
  );
});

async function shellIndex(): Promise<Response | undefined> {
  const cache = await self.caches.open(SHELL_CACHE);
  return cache.match(SHELL_INDEX);
}

self.addEventListener("fetch", (event) => {
  const { request } = event;
  const kind = classifyRequest(request, self.location.origin, SHELL);
  const startedAt = generation;
  const canStore = () => generation === startedAt;

  switch (kind) {
    case "navigation": {
      // Страница — из сети, а без связи или на очень медленной связи — сохранённая оболочка (это SPA).
      // Оболочку не перезаписываем: она должна совпадать со своими скриптами.
      event.respondWith(
        (async () => {
          const network = fetch(request);
          network.catch(() => undefined);
          const timeout = new Promise<"timeout">((resolve) => setTimeout(() => resolve("timeout"), NAVIGATION_TIMEOUT_MS));
          try {
            const first = await Promise.race([network, timeout]);
            if (first !== "timeout" && first.status < 500) return first;
            return (await shellIndex()) ?? (await network);
          } catch {
            const index = await shellIndex();
            if (index) return index;
            throw new TypeError("offline");
          }
        })(),
      );
      return;
    }
    case "shell": {
      event.respondWith(
        (async () => {
          const cache = await self.caches.open(SHELL_CACHE);
          return (await cache.match(new URL(request.url).pathname)) ?? fetch(request);
        })(),
      );
      return;
    }
    case "static":
      event.respondWith(cacheFirst(deps, request, STATIC_CACHE, STATIC_MAX_ENTRIES));
      return;
    case "media":
      event.respondWith(cacheFirst(deps, request, MEDIA_CACHE, MEDIA_MAX_ENTRIES, canStore));
      return;
    case "api": {
      const result = networkFirst(deps, {
        request,
        cacheName: API_CACHE,
        cacheKey: apiCacheKey(request.url, request.headers.get("X-Lang")),
        timeoutMs: API_TIMEOUT_MS,
        maxEntries: API_MAX_ENTRIES,
        canStore,
      });
      event.respondWith(result.response);
      event.waitUntil(result.done);
      return;
    }
    default:
      return; // bypass: браузер идёт в сеть сам
  }
});
