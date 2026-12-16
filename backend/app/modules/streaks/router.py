"""Серия дней подряд с решённой задачей — для личного кабинета на сайте и главной в приложении."""

from __future__ import annotations

from datetime import date, datetime
from zoneinfo import ZoneInfo

import asyncpg
from fastapi import APIRouter
from pydantic import BaseModel

from app.deps import Conn, SettingsDep, User
from app.modules.streaks import queries as q
from app.modules.streaks.service import MAX_FREEZES, Streak, compute_streak

router = APIRouter(prefix="/streak", tags=["streak"])


class StreakDay(BaseModel):
    day: date
    status: str


class StreakOut(BaseModel):
    current: int
    best: int
    freezes: int
    max_freezes: int
    solved_today: bool
    at_risk: bool
    next_freeze_in: int | None
    week: list[StreakDay]


async def load_streak(conn: asyncpg.Connection, user_id: int, tz: str, today: date | None = None) -> Streak:
    if today is None:
        today = datetime.now(ZoneInfo(tz)).date()
    days = {row["day"] for row in await conn.fetch(q.SOLVED_DAYS, user_id, tz)}
    return compute_streak(days, today)


def to_out(streak: Streak) -> StreakOut:
    return StreakOut(
        current=streak.current,
        best=streak.best,
        freezes=streak.freezes,
        max_freezes=MAX_FREEZES,
        solved_today=streak.solved_today,
        at_risk=streak.at_risk,
        next_freeze_in=streak.next_freeze_in,
        week=[StreakDay(day=day, status=status) for day, status in streak.week],
    )


@router.get("", response_model=StreakOut)
async def my_streak(user: User, conn: Conn, settings: SettingsDep) -> StreakOut:
    return to_out(await load_streak(conn, user.id, settings.timezone))
