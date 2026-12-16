/** Первый вход ученика: класс → предметы → цель → первая лёгкая задача. */
import type { Goal } from "../api/types";

/** Классы, которые предлагаем выбрать: физика и олимпиады начинаются с 7-го. */
export const ONBOARDING_GRADES = [7, 8, 9, 10, 11] as const;

export const ONBOARDING_GOALS: Goal[] = ["olympiad", "exam", "school"];

/** Номер класса из названия школьного класса учителя: «9 «Б»» → 9, «10-А физика» → 10. Не нашли — null. */
export function gradeFromTitle(title: string | null | undefined): number | null {
  const match = (title ?? "").match(/(?<!\d)(1[01]|[7-9])(?!\d)/);
  return match ? Number(match[1]) : null;
}

/** Код класса из ссылки-приглашения «/classes/join/ABCD2345». */
export function joinCodeFrom(path: string | null | undefined): string | null {
  const match = (path ?? "").match(/^\/classes\/join\/([^/?#]+)/);
  return match ? decodeURIComponent(match[1]).toUpperCase() : null;
}

/** Ученик шёл решать конкретную задачу — её и дадим первой. */
export function taskIdFrom(path: string | null | undefined): number | null {
  const match = (path ?? "").match(/^\/tasks\/(\d+)(?:[/?#]|$)/);
  return match ? Number(match[1]) : null;
}

/**
 * Куда вести после знакомства. Вступил в класс — в класс; шёл на другую страницу сайта — туда;
 * иначе — в личный кабинет. Только внутренние пути: чужой адрес в state не пройдёт.
 */
export function onboardingNext(from: string | null | undefined, joinedClassId: number | null): string {
  if (joinedClassId) return `/classes/${joinedClassId}`;
  if (from && from.startsWith("/") && !from.startsWith("//") && !joinCodeFrom(from) && from !== "/welcome") return from;
  return "/dashboard";
}
