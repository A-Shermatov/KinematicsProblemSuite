import { describe, expect, it } from "vitest";
import * as shared from "../../../../packages/shared/src/lib/offlineCache";
import { FROM_CACHE_HEADER as SHARED_HEADER } from "../../../../packages/shared/src/lib/connection";
import {
  API_CACHE,
  CLEAR_USER_DATA_MESSAGE,
  FROM_CACHE_HEADER,
  MEDIA_CACHE,
  USER_DATA_CACHE_PREFIX,
  apiCacheKey,
  classifyRequest,
  isCacheableApi,
  shouldPrecache,
} from "./rules";

const ORIGIN = "https://donish.tj";
const SHELL = new Set(["/index.html", "/assets/index-abc.js", "/manifest.webmanifest"]);
const get = (path: string, mode = "cors") => classifyRequest({ method: "GET", url: ORIGIN + path, mode }, ORIGIN, SHELL);

describe("что сохраняет сервис-воркер", () => {
  it("сохраняет открытые задачи, справочники и свои данные", () => {
    for (const path of [
      "/api/tasks/12",
      "/api/tasks/12/help",
      "/api/tasks?theme_id=3&limit=200",
      "/api/themes",
      "/api/themes/3",
      "/api/subjects",
      "/api/settings",
      "/api/collections/5",
      "/api/homeworks/7",
      "/api/users/me",
      "/api/attempts?scope=mine&task_id=12&limit=1000",
    ]) {
      expect(get(path), path).toBe("api");
    }
  });

  it("не сохраняет вход, чужие данные, админку и учительские сводки", () => {
    for (const path of [
      "/api/auth/refresh",
      "/api/users/5",
      "/api/users/me/starter-task",
      "/api/attempts?scope=all&task_id=12",
      "/api/attempts",
      "/api/classes/3",
      "/api/homeworks/7/progress",
      "/api/stats/leaderboard",
      "/api/stats/activity/5",
      "/api/tasks/12/full",
      "/api/olympiads/4/standings",
      "/api/admin/users",
      "/api/teachers/me",
    ]) {
      expect(get(path), path).toBe("bypass");
    }
  });

  it("не трогает запросы, которые что-то меняют, и чужие сайты", () => {
    expect(classifyRequest({ method: "POST", url: `${ORIGIN}/api/attempts`, mode: "cors" }, ORIGIN, SHELL)).toBe("bypass");
    expect(classifyRequest({ method: "GET", url: "https://cdn.example.com/x.js" }, ORIGIN, SHELL)).toBe("bypass");
  });

  it("страницы сайта — навигация, а /api и /uploads по ссылке — нет", () => {
    expect(get("/tasks/12", "navigate")).toBe("navigation");
    expect(get("/", "navigate")).toBe("navigation");
    expect(get("/api/tasks/12", "navigate")).toBe("bypass");
    expect(get("/uploads/tasks/a.png", "navigate")).toBe("bypass");
  });

  it("оболочка, файлы сборки и картинки задач", () => {
    expect(get("/assets/index-abc.js")).toBe("shell");
    expect(get("/assets/KaTeX_Fraktur-Bold-x.woff2")).toBe("static");
    expect(get("/uploads/tasks/ab12.png")).toBe("media");
    expect(get("/uploads/avatars/ab12.png")).toBe("bypass");
    expect(get("/uploads/attempts/ab12.png")).toBe("bypass");
    expect(get("/sw.js")).toBe("bypass");
  });

  it("isCacheableApi смотрит только на путь и scope", () => {
    expect(isCacheableApi(new URL(`${ORIGIN}/api/tasks/1`))).toBe(true);
    expect(isCacheableApi(new URL(`${ORIGIN}/api/tasks/1/hints`))).toBe(false);
  });

  it("язык — часть ключа, порядок параметров не важен", () => {
    const a = apiCacheKey(`${ORIGIN}/api/tasks?theme_id=3&limit=200`, "tg");
    const b = apiCacheKey(`${ORIGIN}/api/tasks?limit=200&theme_id=3`, "tg");
    expect(a).toBe(b);
    expect(a).not.toBe(apiCacheKey(`${ORIGIN}/api/tasks?theme_id=3&limit=200`, "ru"));
    expect(apiCacheKey(`${ORIGIN}/api/tasks/1`, null)).toBe(apiCacheKey(`${ORIGIN}/api/tasks/1`, "ru"));
  });

  it("в оболочку идут файлы сайта и только основные шрифты формул", () => {
    expect(shouldPrecache("index.html")).toBe(true);
    expect(shouldPrecache("assets/index-A-ADhqHP.js")).toBe(true);
    expect(shouldPrecache("assets/index-B6NN52KN.css")).toBe(true);
    expect(shouldPrecache("icons/icon-192.png")).toBe(true);
    expect(shouldPrecache("manifest.webmanifest")).toBe(true);
    expect(shouldPrecache("assets/KaTeX_Main-Regular-B22Nviop.woff2")).toBe(true);
    expect(shouldPrecache("assets/KaTeX_Main-Regular-ypZvNtVU.ttf")).toBe(false);
    expect(shouldPrecache("assets/KaTeX_Fraktur-Bold-CL6g_b3V.woff2")).toBe(false);
    expect(shouldPrecache("sw.js")).toBe(false);
  });

  it("имена кэшей и заголовок совпадают с теми, что использует @kps/shared", () => {
    expect(USER_DATA_CACHE_PREFIX).toBe(shared.USER_DATA_CACHE_PREFIX);
    expect(CLEAR_USER_DATA_MESSAGE).toBe(shared.CLEAR_USER_DATA_MESSAGE);
    expect(FROM_CACHE_HEADER).toBe(SHARED_HEADER);
    expect(API_CACHE.startsWith(shared.USER_DATA_CACHE_PREFIX)).toBe(true);
    expect(MEDIA_CACHE.startsWith(shared.USER_DATA_CACHE_PREFIX)).toBe(true);
  });
});
