/**
 * Что сервис-воркер сайта сохраняет для работы без связи. Чистые функции — их проверяют тесты.
 *
 * Сохраняем только оболочку сайта, справочники и то, что ученик уже открывал: задачи, свои решения,
 * свои подсказки, домашние задания. Вход, чужие профили, рейтинги, составы классов, админку и всё,
 * что меняет данные (POST, PUT, DELETE), всегда берём только из сети.
 */

/** Оболочка сайта текущей версии: index.html, скрипты, стили, иконки. */
export const SHELL_CACHE_PREFIX = "donish-shell-";
/** Файлы из /assets/, которых нет в оболочке (редкие шрифты формул). Имена с хешем — не меняются. */
export const STATIC_CACHE = "donish-static";
/** Ответы API и картинки задач. Стираются при входе и выходе (см. @kps/shared lib/offlineCache). */
export const USER_DATA_CACHE_PREFIX = "donish-data-";
export const API_CACHE = `${USER_DATA_CACHE_PREFIX}api`;
export const MEDIA_CACHE = `${USER_DATA_CACHE_PREFIX}media`;

export const CLEAR_USER_DATA_MESSAGE = "donish:clear-user-data";
/** Ответ взят из сохранённых, а не из сети. Его читает клиент API (@kps/shared lib/connection). */
export const FROM_CACHE_HEADER = "X-Donish-From-Cache";

export const API_MAX_ENTRIES = 400;
export const MEDIA_MAX_ENTRIES = 150;
export const STATIC_MAX_ENTRIES = 80;

/** Сколько ждать сеть, прежде чем показать сохранённую страницу. На медленной связи лучше показать её сразу. */
export const NAVIGATION_TIMEOUT_MS = 4000;
/** Сколько ждать ответ API, если есть сохранённая копия. Без копии ждём сеть сколько потребуется. */
export const API_TIMEOUT_MS = 8000;

/** GET-адреса API, ответы которых можно сохранять (только pathname, без параметров). */
const CACHEABLE_API: RegExp[] = [
  /^\/api\/settings$/,
  /^\/api\/subjects$/,
  /^\/api\/themes(\/\d+)?$/,
  /^\/api\/tasks$/,
  /^\/api\/tasks\/\d+$/,
  /^\/api\/tasks\/\d+\/help$/,
  /^\/api\/sources(\/\d+)?$/,
  /^\/api\/collections(\/\d+)?$/,
  /^\/api\/classes$/,
  /^\/api\/homeworks(\/\d+)?$/,
  /^\/api\/olympiads\/levels$/,
  /^\/api\/users\/me$/,
  /^\/api\/stats\/me$/,
];

export function isCacheableApi(url: URL): boolean {
  if (CACHEABLE_API.some((pattern) => pattern.test(url.pathname))) return true;
  // Решения — только свои. Учитель может запросить решения всех учеников: такие не сохраняем.
  if (url.pathname === "/api/attempts") return url.searchParams.get("scope") === "mine";
  return false;
}

export type RequestKind = "navigation" | "shell" | "static" | "api" | "media" | "bypass";

export interface RequestInfo {
  method: string;
  url: string;
  mode?: string;
}

/** Как сервис-воркер обрабатывает запрос. bypass — не трогаем, браузер идёт в сеть как обычно. */
export function classifyRequest(request: RequestInfo, origin: string, shell: ReadonlySet<string>): RequestKind {
  if (request.method !== "GET") return "bypass";
  const url = new URL(request.url);
  if (url.origin !== origin) return "bypass";
  const path = url.pathname;
  if (path === "/sw.js") return "bypass";
  if (request.mode === "navigate") {
    return path.startsWith("/api/") || path.startsWith("/uploads/") ? "bypass" : "navigation";
  }
  if (shell.has(path)) return "shell";
  if (path.startsWith("/assets/")) return "static";
  if (path.startsWith("/api/")) return isCacheableApi(url) ? "api" : "bypass";
  // Картинки из условий задач. Аватары, фото решений и документы учителей не сохраняем.
  if (path.startsWith("/uploads/tasks/")) return "media";
  return "bypass";
}

/**
 * Ключ сохранённого ответа API. Сервер переводит ответ по заголовку X-Lang, поэтому язык — часть ключа:
 * после смены языка без связи не покажем задачу на прежнем языке под видом нового.
 */
export function apiCacheKey(url: string, lang: string | null): string {
  const key = new URL(url);
  key.searchParams.set("__lang", lang || "ru");
  key.searchParams.sort();
  return key.toString();
}

/** Какие собранные файлы положить в оболочку при установке. Шрифты формул — только основные. */
const CORE_FONTS = /^KaTeX_(Main-(Regular|Bold|Italic)|Math-Italic|AMS-Regular|Size[1-4]-Regular)-[\w-]+\.woff2$/;

export function shouldPrecache(file: string): boolean {
  if (file === "sw.js" || file.endsWith(".map")) return false;
  const name = file.split("/").pop() ?? file;
  if (name.startsWith("KaTeX_")) return CORE_FONTS.test(name);
  return /\.(html|js|css|svg|png|webmanifest|woff2)$/.test(name);
}
