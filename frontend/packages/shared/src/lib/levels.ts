/** С какой задачи начать в теме. Задачи по классам не делятся: класс задаёт только стартовую сложность. */

/** Самый лёгкий уровень — для гостей и тех, кто не выбрал класс. */
export const DEFAULT_START_DIFFICULTY = 100;

interface Rated {
  difficulty: number;
  solved: boolean;
}

/**
 * Задача, с которой продолжить в теме (список уже отсортирован от лёгких к сложным).
 * Уровень — стартовый по классу, а если ученик уже решил в теме задачу посложнее — от неё.
 * Берём самую лёгкую нерешённую не ниже этого уровня, а если таких нет — самую сложную из тех, что легче.
 * Всё решено — null.
 */
export function pickNextTask<T extends Rated>(tasks: readonly T[], startDifficulty: number = DEFAULT_START_DIFFICULTY): T | null {
  const level = Math.max(startDifficulty, ...tasks.filter((task) => task.solved).map((task) => task.difficulty));
  const open = [...tasks].filter((task) => !task.solved).sort((a, b) => a.difficulty - b.difficulty);
  return open.find((task) => task.difficulty >= level) ?? open[open.length - 1] ?? null;
}
