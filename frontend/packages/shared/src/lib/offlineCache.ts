/**
 * Данные, которые сервис-воркер сайта сохраняет для работы без связи (ответы API и картинки задач),
 * лежат в кэшах с этим префиксом. При входе и выходе их стираем, чтобы на общем телефоне следующий
 * ученик не увидел чужие решения и подсказки.
 */
export const USER_DATA_CACHE_PREFIX = "donish-data-";

/** Сообщение сервис-воркеру: стереть сохранённые данные и не дописывать ответы, которые ещё в пути. */
export const CLEAR_USER_DATA_MESSAGE = "donish:clear-user-data";

export async function clearUserDataCache(): Promise<void> {
  try {
    navigator.serviceWorker?.controller?.postMessage({ type: CLEAR_USER_DATA_MESSAGE });
  } catch {
    /* сервис-воркера нет — не страшно */
  }
  if (typeof caches === "undefined") return;
  try {
    const names = await caches.keys();
    await Promise.all(names.filter((name) => name.startsWith(USER_DATA_CACHE_PREFIX)).map((name) => caches.delete(name)));
  } catch {
    /* хранилище недоступно (приватный режим) */
  }
}
