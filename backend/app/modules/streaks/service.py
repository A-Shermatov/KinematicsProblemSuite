"""Серии дней подряд с решённой задачей и «заморозки» на пропуск.

Серия считается на лету из дней, когда ученик решил хотя бы одну задачу (по местному часовому поясу),
поэтому хранить и пересчитывать ничего не нужно: оценка учителя, поставленная позже, засчитывается
в день отправки решения.

Правила:
- день с решённой задачей продлевает серию на 1;
- пропущенный день съедает одну заморозку, серия сохраняется (но не растёт); заморозок нет — серия обнуляется;
- сегодня ещё ничего не решено — серия не сброшена, а «под угрозой»: до полуночи можно успеть;
- заморозки: одна с самого начала, ещё одна за каждые 7 дней серии, но не больше двух.
"""

from __future__ import annotations

from dataclasses import dataclass, field
from datetime import date, timedelta
from typing import Literal

MAX_FREEZES = 2
START_FREEZES = 1
EARN_FREEZE_EVERY = 7
WEEK = 7

DayStatus = Literal["solved", "frozen", "missed", "today"]


@dataclass(frozen=True)
class Streak:
    current: int
    best: int
    freezes: int
    solved_today: bool
    # Серия есть, а сегодня ещё ничего не решено.
    at_risk: bool
    # Сколько ещё дней серии до новой заморозки (None — заморозок уже максимум).
    next_freeze_in: int | None
    # Последние 7 дней, от старых к сегодняшнему.
    week: list[tuple[date, DayStatus]] = field(default_factory=list)


def compute_streak(days: set[date], today: date) -> Streak:
    """Серия на сегодня по множеству дней с решёнными задачами. Будущие даты (сбитые часы) не учитываются."""
    days = {day for day in days if day <= today}
    current = best = 0
    freezes = START_FREEZES
    frozen: set[date] = set()

    def solve() -> None:
        nonlocal current, best, freezes
        current += 1
        best = max(best, current)
        if current % EARN_FREEZE_EVERY == 0 and freezes < MAX_FREEZES:
            freezes += 1

    day = min(days, default=today)
    while day < today:
        if day in days:
            solve()
        elif current > 0:
            if freezes > 0:
                freezes -= 1
                frozen.add(day)
            else:
                current = 0
        day += timedelta(days=1)

    solved_today = today in days
    if solved_today:
        solve()

    week: list[tuple[date, DayStatus]] = []
    for offset in range(WEEK - 1, -1, -1):
        day = today - timedelta(days=offset)
        if day in days:
            status: DayStatus = "solved"
        elif day == today:
            status = "today"
        elif day in frozen:
            status = "frozen"
        else:
            status = "missed"
        week.append((day, status))

    next_freeze_in = None if freezes >= MAX_FREEZES else EARN_FREEZE_EVERY - current % EARN_FREEZE_EVERY
    return Streak(
        current=current,
        best=best,
        freezes=freezes,
        solved_today=solved_today,
        at_risk=current > 0 and not solved_today,
        next_freeze_in=next_freeze_in,
        week=week,
    )


def days_word(n: int) -> str:
    """«день / дня / дней» после числа — для сообщений бота (бот пишет по-русски)."""
    n = abs(n)
    if n % 10 == 1 and n % 100 != 11:
        return "день"
    if 2 <= n % 10 <= 4 and not 12 <= n % 100 <= 14:
        return "дня"
    return "дней"
