import { describe, expect, it } from "vitest";
import { pickNextTask } from "./levels";

const task = (id: number, difficulty: number, solved = false) => ({ id, difficulty, solved });

describe("pickNextTask", () => {
  const theme = [task(1, 100), task(2, 100), task(3, 200), task(4, 300), task(5, 500)];

  it("новичку без класса — самая лёгкая", () => {
    expect(pickNextTask(theme)?.id).toBe(1);
  });

  it("класс задаёт только, с чего начать", () => {
    expect(pickNextTask(theme, 200)?.id).toBe(3);
    expect(pickNextTask(theme, 400)?.id).toBe(5);
  });

  it("в теме нет задач такого уровня — самая сложная из тех, что легче", () => {
    expect(pickNextTask([task(1, 100), task(2, 200)], 300)?.id).toBe(2);
  });

  it("после решённых идём дальше от самой сложной решённой", () => {
    expect(pickNextTask([task(1, 100), task(3, 200, true), task(4, 300)])?.id).toBe(4);
    expect(pickNextTask([task(1, 100, true), task(2, 100), task(3, 200)])?.id).toBe(2);
    // Лёгкая решённая задача не опускает стартовый уровень по классу.
    expect(pickNextTask([task(1, 100, true), task(2, 100), task(4, 300)], 300)?.id).toBe(4);
    // Всё посложнее решено — возвращаемся к пропущенным лёгким.
    expect(pickNextTask([task(1, 100), task(4, 300, true)])?.id).toBe(1);
  });

  it("всё решено или задач нет — null", () => {
    expect(pickNextTask([task(1, 100, true)])).toBeNull();
    expect(pickNextTask([])).toBeNull();
  });
});
