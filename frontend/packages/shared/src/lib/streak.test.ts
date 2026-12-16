import { afterEach, describe, expect, it } from "vitest";
import type { Streak } from "../api/types";
import { setLangForTests } from "../i18n";
import { daysCount, streakMessage } from "./streak";

afterEach(() => setLangForTests("ru"));

const base: Streak = {
  current: 0,
  best: 0,
  freezes: 1,
  max_freezes: 2,
  solved_today: false,
  at_risk: false,
  next_freeze_in: 7,
  week: [],
};

describe("серия дней", () => {
  it("число дней с правильной формой слова", () => {
    expect([daysCount(1), daysCount(3), daysCount(5), daysCount(21)]).toEqual(["1 день", "3 дня", "5 дней", "21 день"]);
    setLangForTests("en");
    expect([daysCount(1), daysCount(5)]).toEqual(["1 day", "5 days"]);
  });

  it("сообщение зависит от того, решал ли ученик сегодня", () => {
    expect(streakMessage(base)).toContain("начнётся серия");
    expect(streakMessage({ ...base, current: 4, at_risk: true })).toContain("до полуночи");
    expect(streakMessage({ ...base, current: 5, solved_today: true })).toContain("продлена");
    setLangForTests("en");
    expect(streakMessage({ ...base, current: 4, at_risk: true })).toContain("midnight");
  });
});
