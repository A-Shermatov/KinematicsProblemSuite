import { describe, expect, it } from "vitest";
import { gradeFromTitle, joinCodeFrom, onboardingNext, taskIdFrom } from "./onboarding";

describe("первый вход", () => {
  it("класс из названия школьного класса", () => {
    expect(gradeFromTitle("9 «Б»")).toBe(9);
    expect(gradeFromTitle("10-А, физика")).toBe(10);
    expect(gradeFromTitle("Физика, 11 класс")).toBe(11);
    expect(gradeFromTitle("7кл")).toBe(7);
    expect(gradeFromTitle("Группа 2024")).toBeNull();
    expect(gradeFromTitle("5 «А»")).toBeNull();
    expect(gradeFromTitle("Олимпиадники")).toBeNull();
    expect(gradeFromTitle(null)).toBeNull();
  });

  it("код класса и задача из пути", () => {
    expect(joinCodeFrom("/classes/join/abcd2345")).toBe("ABCD2345");
    expect(joinCodeFrom("/classes/5")).toBeNull();
    expect(taskIdFrom("/tasks/42")).toBe(42);
    expect(taskIdFrom("/tasks/42/edit")).toBe(42);
    expect(taskIdFrom("/tasks/")).toBeNull();
    expect(taskIdFrom(undefined)).toBeNull();
  });

  it("куда вести после знакомства", () => {
    expect(onboardingNext("/classes/join/ABCD2345", 7)).toBe("/classes/7");
    expect(onboardingNext("/classes/join/ABCD2345", null)).toBe("/dashboard");
    expect(onboardingNext("/olympiads/3", null)).toBe("/olympiads/3");
    expect(onboardingNext("//evil.example", null)).toBe("/dashboard");
    expect(onboardingNext("https://evil.example", null)).toBe("/dashboard");
    expect(onboardingNext(undefined, null)).toBe("/dashboard");
  });
});
