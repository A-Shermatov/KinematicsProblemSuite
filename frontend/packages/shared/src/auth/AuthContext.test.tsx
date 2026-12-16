import { act, render, screen, waitFor } from "@testing-library/react";
import { afterEach, describe, expect, it, vi } from "vitest";
import { tokenStore } from "../api";
import { USER_DATA_CACHE_PREFIX } from "../lib/offlineCache";
import { AuthProvider, useAuth } from "./AuthContext";

const USER = { id: 1, username: "ali", first_name: "Али", last_name: "", role: "student" };
const json = (body: unknown, status = 200) => new Response(JSON.stringify(body), { status, headers: { "Content-Type": "application/json" } });

function fakeCaches(names: string[]) {
  const store = new Set(names);
  const caches = {
    keys: vi.fn(async () => [...store]),
    delete: vi.fn(async (name: string) => store.delete(name)),
  };
  vi.stubGlobal("caches", caches);
  return store;
}

let auth: ReturnType<typeof useAuth> | null = null;
function Probe() {
  auth = useAuth();
  return <p>{auth.loading ? "loading" : (auth.user?.username ?? "guest")}</p>;
}

afterEach(() => {
  vi.unstubAllGlobals();
  auth = null;
});

describe("AuthProvider и сохранённые для офлайна данные", () => {
  it("без связи при запуске не разлогинивает", async () => {
    tokenStore.set("a", "r");
    vi.stubGlobal("fetch", vi.fn().mockRejectedValue(new TypeError("Failed to fetch")));
    render(<AuthProvider><Probe /></AuthProvider>);
    await screen.findByText("guest");
    expect(tokenStore.access).toBe("a");
  });

  it("если сервер отказал в доступе, токены стираются", async () => {
    tokenStore.set("a", "r");
    vi.stubGlobal("fetch", vi.fn().mockImplementation(async () => json({ detail: "Пользователь заблокирован" }, 403)));
    render(<AuthProvider><Probe /></AuthProvider>);
    await screen.findByText("guest");
    expect(tokenStore.access).toBeNull();
  });

  it("выход стирает сохранённые ответы и картинки, но не оболочку сайта", async () => {
    const store = fakeCaches([`${USER_DATA_CACHE_PREFIX}api`, `${USER_DATA_CACHE_PREFIX}media`, "donish-shell-abc", "donish-static"]);
    tokenStore.set("a", "r");
    vi.stubGlobal("fetch", vi.fn().mockImplementation(async (url: string) => (url.includes("/logout") ? new Response(null, { status: 204 }) : json(USER))));
    render(<AuthProvider><Probe /></AuthProvider>);
    await screen.findByText("ali");
    await act(async () => auth!.logout());
    await waitFor(() => expect([...store].sort()).toEqual(["donish-shell-abc", "donish-static"]));
    expect(tokenStore.access).toBeNull();
  });

  it("вход тоже стирает то, что осталось от прошлого пользователя", async () => {
    const store = fakeCaches([`${USER_DATA_CACHE_PREFIX}api`]);
    vi.stubGlobal("fetch", vi.fn().mockImplementation(async () => json({ access_token: "a2", refresh_token: "r2", user: USER })));
    render(<AuthProvider><Probe /></AuthProvider>);
    await screen.findByText("guest");
    await act(async () => {
      await auth!.login("ali", "secret");
    });
    expect(store.size).toBe(0);
    expect(tokenStore.access).toBe("a2");
  });
});
