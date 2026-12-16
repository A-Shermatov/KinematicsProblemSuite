/** Серия дней подряд с решённой задачей: тексты для личного кабинета. Правила считает сервер. */
import type { Streak } from "../api/types";
import { t } from "../i18n";
import { plural } from "./format";

export const DAY_FORMS: [string, string, string] = ["день", "дня", "дней"];

/** «5 дней», «1 day», «3 рӯз». */
export function daysCount(n: number): string {
  return `${n} ${plural(n, DAY_FORMS)}`;
}

/** Что сказать ученику про серию прямо сейчас. */
export function streakMessage(streak: Streak): string {
  if (streak.solved_today) return t("Сегодня задача решена — серия продлена.");
  if (streak.at_risk) return t("Сегодня ещё ничего не решено. Решите задачу до полуночи, чтобы не потерять серию.");
  return t("Решите задачу сегодня — начнётся серия.");
}

export const streakDayLabel: Record<Streak["week"][number]["status"], string> = {
  solved: t("решено"),
  frozen: t("заморозка"),
  missed: t("пропуск"),
  today: t("сегодня"),
};
