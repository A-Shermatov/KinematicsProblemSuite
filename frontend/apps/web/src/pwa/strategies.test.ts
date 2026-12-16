import { afterEach, describe, expect, it, vi } from "vitest";
import { FROM_CACHE_HEADER } from "./rules";
import { cacheFirst, networkFirst, trimCache, type SwDeps } from "./strategies";

/** Простая замена Cache/CacheStorage: ключ — URL, порядок — порядок добавления. */
class FakeCache {
  readonly store = new Map<string, Response>();
  private key(request: RequestInfo | URL) {
    return typeof request === "string" ? new URL(request, "https://donish.tj").toString() : request instanceof URL ? request.toString() : request.url;
  }
  async match(request: RequestInfo | URL) {
    return this.store.get(this.key(request))?.clone();
  }
  async put(request: RequestInfo | URL, response: Response) {
    this.store.set(this.key(request), response);
  }
  async delete(request: RequestInfo | URL) {
    return this.store.delete(this.key(request));
  }
  async keys() {
    return [...this.store.keys()].map((url) => new Request(url));
  }
}

class FakeCaches {
  readonly caches = new Map<string, FakeCache>();
  async open(name: string) {
    if (!this.caches.has(name)) this.caches.set(name, new FakeCache());
    return this.caches.get(name)!;
  }
  async match(request: RequestInfo | URL) {
    for (const cache of this.caches.values()) {
      const hit = await cache.match(request);
      if (hit) return hit;
    }
    return undefined;
  }
}

const URL_TASK = "https://donish.tj/api/tasks/1";
const KEY = `${URL_TASK}?__lang=ru`;

function setup(fetchImpl: (request: Request) => Promise<Response>) {
  const storage = new FakeCaches();
  const deps = { caches: storage as unknown as CacheStorage, fetch: vi.fn(fetchImpl) } satisfies SwDeps;
  return { storage, deps };
}

const json = (body: unknown, status = 200) => new Response(JSON.stringify(body), { status, headers: { "Content-Type": "application/json" } });

function run(deps: SwDeps, canStore = () => true, timeoutMs = 50) {
  return networkFirst(deps, { request: new Request(URL_TASK), cacheName: "donish-data-api", cacheKey: KEY, timeoutMs, maxEntries: 10, canStore });
}

afterEach(() => vi.useRealTimers());

describe("networkFirst", () => {
  it("отдаёт ответ сети и сохраняет его", async () => {
    const { storage, deps } = setup(async () => json({ id: 1 }));
    const result = run(deps);
    const response = await result.response;
    await result.done;
    expect(await response.json()).toEqual({ id: 1 });
    expect(response.headers.get(FROM_CACHE_HEADER)).toBeNull();
    expect((await storage.open("donish-data-api")).store.has(KEY)).toBe(true);
  });

  it("без сети отдаёт сохранённую копию с пометкой", async () => {
    const { storage, deps } = setup(async () => {
      throw new TypeError("Failed to fetch");
    });
    await (await storage.open("donish-data-api")).put(KEY, json({ id: 1, saved: true }));
    const response = await run(deps).response;
    expect(await response.json()).toEqual({ id: 1, saved: true });
    expect(response.headers.get(FROM_CACHE_HEADER)).toBe("1");
  });

  it("без сети и без копии — ошибка, как обычно", async () => {
    const { deps } = setup(async () => {
      throw new TypeError("Failed to fetch");
    });
    await expect(run(deps).response).rejects.toThrow("Failed to fetch");
  });

  it("сервер недоступен (502) — сохранённая копия; 401 и 404 — как есть", async () => {
    const { storage, deps } = setup(async () => json({ detail: "bad gateway" }, 502));
    await (await storage.open("donish-data-api")).put(KEY, json({ id: 1 }));
    expect((await run(deps).response).headers.get(FROM_CACHE_HEADER)).toBe("1");

    for (const status of [401, 404]) {
      const other = setup(async () => json({ detail: "no" }, status));
      await (await other.storage.open("donish-data-api")).put(KEY, json({ id: 1 }));
      const response = await run(other.deps).response;
      expect(response.status).toBe(status);
      expect(response.headers.get(FROM_CACHE_HEADER)).toBeNull();
    }
  });

  it("ошибки сервера не сохраняет", async () => {
    const { storage, deps } = setup(async () => json({ detail: "x" }, 500));
    const result = run(deps);
    await result.response;
    await result.done;
    expect((await storage.open("donish-data-api")).store.size).toBe(0);
  });

  it("медленная сеть: отдаёт копию, а свежий ответ всё равно сохраняет", async () => {
    let release: (response: Response) => void = () => undefined;
    const { storage, deps } = setup(() => new Promise<Response>((resolve) => (release = resolve)));
    const cache = await storage.open("donish-data-api");
    await cache.put(KEY, json({ version: "old" }));
    const result = run(deps, () => true, 10);
    const response = await result.response;
    expect(await response.json()).toEqual({ version: "old" });
    release(json({ version: "new" }));
    await result.done;
    expect(await (await cache.match(KEY))!.json()).toEqual({ version: "new" });
  });

  it("если пользователь вышел, пока шёл запрос, ответ не сохраняется", async () => {
    const { storage, deps } = setup(async () => json({ id: 1 }));
    const result = run(deps, () => false);
    await result.response;
    await result.done;
    expect((await storage.open("donish-data-api")).store.size).toBe(0);
  });
});

describe("cacheFirst и размер кэша", () => {
  it("второй раз берёт из кэша, не идя в сеть", async () => {
    const { deps } = setup(async () => new Response("img", { status: 200 }));
    const request = new Request("https://donish.tj/uploads/tasks/a.png");
    await cacheFirst(deps, request, "donish-data-media", 5);
    const again = await cacheFirst(deps, request, "donish-data-media", 5);
    expect(await again.text()).toBe("img");
    expect(deps.fetch).toHaveBeenCalledTimes(1);
  });

  it("trimCache удаляет самые старые записи", async () => {
    const cache = new FakeCache();
    for (const n of [1, 2, 3, 4]) await cache.put(`https://donish.tj/${n}`, new Response(String(n)));
    await trimCache(cache as unknown as Cache, 2);
    expect([...cache.store.keys()]).toEqual(["https://donish.tj/3", "https://donish.tj/4"]);
  });
});
