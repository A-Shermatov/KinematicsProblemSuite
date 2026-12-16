import { useSyncExternalStore } from "react";

/**
 * Состояние связи для баннера «нет связи».
 *
 * Сервис-воркер сайта отвечает из кэша, когда сервер недоступен, и помечает такой ответ заголовком
 * FROM_CACHE_HEADER. Клиент API сообщает сюда, откуда пришёл последний ответ, и баннер знает, что
 * на экране сохранённая версия, даже если телефон считает, что интернет есть (слабая связь).
 */

export const FROM_CACHE_HEADER = "X-Donish-From-Cache";

export interface ConnectionState {
  /** navigator.onLine: телефон видит сеть. */
  online: boolean;
  /** Последний запрос к серверу не дошёл или ответ взят из сохранённых. */
  stale: boolean;
}

const listeners = new Set<() => void>();
let stale = false;
let snapshot: ConnectionState = { online: readOnline(), stale };

function readOnline(): boolean {
  return typeof navigator === "undefined" || navigator.onLine !== false;
}

function update(nextStale: boolean) {
  stale = nextStale;
  const online = readOnline();
  if (snapshot.online === online && snapshot.stale === stale) return;
  snapshot = { online, stale };
  listeners.forEach((listener) => listener());
}

/** Ответ API получен: из сети (fromCache = false) или из сохранённых. */
export function reportApiResponse(fromCache: boolean): void {
  update(fromCache);
}

/** Запрос к API не дошёл до сервера. */
export function reportApiNetworkError(): void {
  update(true);
}

function onOnline() {
  update(false);
}
function onOffline() {
  update(stale);
}

function subscribe(listener: () => void): () => void {
  if (listeners.size === 0 && typeof window !== "undefined") {
    window.addEventListener("online", onOnline);
    window.addEventListener("offline", onOffline);
  }
  listeners.add(listener);
  return () => {
    listeners.delete(listener);
    if (listeners.size === 0 && typeof window !== "undefined") {
      window.removeEventListener("online", onOnline);
      window.removeEventListener("offline", onOffline);
    }
  };
}

function getSnapshot(): ConnectionState {
  const online = readOnline();
  if (snapshot.online !== online) snapshot = { online, stale };
  return snapshot;
}

export function useConnection(): ConnectionState {
  return useSyncExternalStore(subscribe, getSnapshot, getSnapshot);
}

/** Для тестов: вернуть исходное состояние. */
export function resetConnectionForTests(): void {
  stale = false;
  snapshot = { online: readOnline(), stale };
}
