/**
 * Стратегии ответа сервис-воркера. Кэш и fetch передаются снаружи, чтобы их можно было подменить в тестах.
 */
import { FROM_CACHE_HEADER } from "./rules";

export interface SwDeps {
  caches: CacheStorage;
  fetch: (request: Request) => Promise<Response>;
}

/** Статусы, при которых сервер по сути недоступен (nginx не достучался до бэкенда) — лучше показать сохранённое. */
const SERVER_DOWN = new Set([502, 503, 504]);

/** Сохранённая копия с пометкой для клиента API. */
export function markFromCache(response: Response): Response {
  const headers = new Headers(response.headers);
  headers.set(FROM_CACHE_HEADER, "1");
  return new Response(response.body, { status: response.status, statusText: response.statusText, headers });
}

function canBeStored(response: Response): boolean {
  return response.status === 200 && (response.type === "basic" || response.type === "default");
}

/** Удаляет самые старые записи, если их больше max. Порядок ключей в Cache — порядок добавления. */
export async function trimCache(cache: Cache, max: number): Promise<void> {
  const keys = await cache.keys();
  const extra = keys.length - max;
  for (let i = 0; i < extra; i += 1) await cache.delete(keys[i]);
}

/** Кладёт ответ в кэш, поднимая запись в конец очереди, и следит за размером. */
export async function putLimited(deps: SwDeps, cacheName: string, key: string | Request, response: Response, max: number): Promise<void> {
  const cache = await deps.caches.open(cacheName);
  await cache.delete(key);
  await cache.put(key, response);
  await trimCache(cache, max);
}

function delay(ms: number): Promise<"timeout"> {
  return new Promise((resolve) => setTimeout(() => resolve("timeout"), ms));
}

export interface NetworkFirstOptions {
  request: Request;
  cacheName: string;
  cacheKey: string;
  timeoutMs: number;
  maxEntries: number;
  /** false — пользователь вышел, пока шёл запрос: ответ не сохраняем. */
  canStore: () => boolean;
}

export interface StrategyResult {
  response: Promise<Response>;
  /** Работа, которая должна закончиться и после ответа (сохранение свежей копии). Для event.waitUntil. */
  done: Promise<unknown>;
}

/**
 * Сначала сеть. Нет сети, сервер недоступен или ответ идёт дольше timeoutMs — отдаём сохранённую копию
 * (если она есть) с пометкой FROM_CACHE_HEADER. Свежий ответ из сети сохраняем, даже если он пришёл поздно.
 */
export function networkFirst(deps: SwDeps, options: NetworkFirstOptions): StrategyResult {
  const { request, cacheName, cacheKey, timeoutMs, maxEntries, canStore } = options;

  const network = deps.fetch(request).then(async (response) => {
    if (canBeStored(response) && canStore()) {
      await putLimited(deps, cacheName, cacheKey, response.clone(), maxEntries).catch(() => undefined);
    }
    return response;
  });
  const done = network.catch(() => undefined);

  const cachedCopy = async (): Promise<Response | undefined> => {
    const cache = await deps.caches.open(cacheName);
    const hit = await cache.match(cacheKey);
    return hit ? markFromCache(hit) : undefined;
  };

  const response = (async () => {
    let first: Response | "timeout";
    try {
      first = await Promise.race([network, delay(timeoutMs)]);
    } catch (error) {
      const hit = await cachedCopy();
      if (hit) return hit;
      throw error;
    }
    if (first === "timeout") {
      const hit = await cachedCopy();
      if (hit) return hit;
      return network; // сохранённого нет — ждём сеть дальше
    }
    if (SERVER_DOWN.has(first.status)) return (await cachedCopy()) ?? first;
    return first;
  })();

  return { response, done };
}

/** Сначала кэш (файлы с хешем в имени и картинки задач не меняются), потом сеть с сохранением. */
export async function cacheFirst(deps: SwDeps, request: Request, cacheName: string, maxEntries: number, canStore: () => boolean = () => true): Promise<Response> {
  const hit = await deps.caches.match(request);
  if (hit) return hit;
  const response = await deps.fetch(request);
  if (canBeStored(response) && canStore()) {
    await putLimited(deps, cacheName, request, response.clone(), maxEntries).catch(() => undefined);
  }
  return response;
}
