from datetime import date, datetime, timedelta

import pytest

from app.modules.streaks.service import MAX_FREEZES, compute_streak, days_word
from tests.conftest import ApiClient
from tests.test_telegram import fetch, link, run

TODAY = date(2026, 11, 20)


def back(*offsets: int) -> set[date]:
    return {TODAY - timedelta(days=offset) for offset in offsets}


def test_no_activity() -> None:
    streak = compute_streak(set(), TODAY)
    assert (streak.current, streak.best, streak.freezes, streak.at_risk) == (0, 0, 1, False)
    assert [status for _, status in streak.week] == ["missed"] * 6 + ["today"]
    assert streak.week[-1][0] == TODAY


def test_today_is_not_lost_yet() -> None:
    # Решал три дня подряд до вчера — серия 3, а сегодня она «под угрозой», но не сброшена.
    streak = compute_streak(back(1, 2, 3), TODAY)
    assert (streak.current, streak.solved_today, streak.at_risk) == (3, False, True)
    streak = compute_streak(back(0, 1, 2, 3), TODAY)
    assert (streak.current, streak.solved_today, streak.at_risk) == (4, True, False)


def test_freeze_saves_one_missed_day() -> None:
    streak = compute_streak(back(0, 2, 3), TODAY)  # вчера пропуск
    assert (streak.current, streak.freezes) == (3, 0)
    assert [status for _, status in streak.week][-4:] == ["solved", "solved", "frozen", "solved"]


def test_without_freezes_streak_restarts() -> None:
    # Пропуск 2 дня, а заморозка одна: первая сгорает, на втором дне серия обнуляется.
    streak = compute_streak(back(0, 3, 4, 5), TODAY)
    assert (streak.current, streak.best, streak.freezes) == (1, 3, 0)
    # Серия кончилась, а сегодня ещё не решали — угрозы нет, потерять нечего.
    streak = compute_streak(back(3, 4, 5), TODAY)
    assert (streak.current, streak.at_risk) == (0, False)


def test_freezes_are_earned_every_week_up_to_two() -> None:
    streak = compute_streak(back(*range(6)), TODAY)
    assert (streak.current, streak.freezes, streak.next_freeze_in) == (6, 1, 1)
    streak = compute_streak(back(*range(7)), TODAY)
    assert (streak.current, streak.freezes, streak.next_freeze_in) == (7, MAX_FREEZES, None)
    streak = compute_streak(back(*range(30)), TODAY)
    assert (streak.current, streak.freezes) == (30, MAX_FREEZES)
    # Две заморозки закрывают два пропущенных дня подряд.
    streak = compute_streak(back(0, 3, *range(4, 12)), TODAY)
    assert (streak.current, streak.freezes, streak.best) == (10, 0, 10)


def test_future_days_are_ignored() -> None:
    streak = compute_streak(back(-1, 1), TODAY)
    assert (streak.current, streak.solved_today) == (1, False)


def test_days_word() -> None:
    assert [days_word(n) for n in (1, 2, 5, 11, 12, 21, 22, 25, 101, 111)] == [
        "день", "дня", "дней", "дней", "дней", "день", "дня", "дней", "день", "дней",
    ]  # fmt: skip


def _solve(client: ApiClient, token: str, task_id: int, at: str | None = None) -> None:
    attempt = client.attempt(token, task_id, "20").json()
    assert attempt["status"] == "correct", attempt
    if at:
        client.sql(f"UPDATE attempts SET created_at = {at} WHERE id = $1", attempt["id"])  # at — SQL-выражение


def test_streak_api(client: ApiClient) -> None:
    teacher = client.teacher()
    theme = client.theme()
    tasks = [client.task(teacher, theme["id"]) for _ in range(3)]
    student = client.student()
    assert client.get("/api/streak").status_code == 401

    empty = client.get("/api/streak", student).json()
    assert empty["current"] == 0 and empty["freezes"] == 1 and empty["max_freezes"] == MAX_FREEZES
    assert len(empty["week"]) == 7 and empty["week"][-1]["status"] == "today"

    # Позавчера и сегодня, вчера пропуск — его закрыла заморозка. Неверный ответ день не засчитывает.
    _solve(client, student, tasks[0]["id"])
    _solve(client, student, tasks[1]["id"], "now() - interval '2 days'")
    wrong = client.attempt(student, tasks[2]["id"], "999").json()
    client.sql("UPDATE attempts SET created_at = now() - interval '1 day' WHERE id = $1", wrong["id"])
    streak = client.get("/api/streak", student).json()
    assert streak["current"] == 2 and streak["solved_today"] is True and streak["freezes"] == 0
    assert [day["status"] for day in streak["week"]][-3:] == ["solved", "frozen", "solved"]


def test_streak_reminder(client: ApiClient, monkeypatch: pytest.MonkeyPatch) -> None:
    from app import bot

    teacher = client.teacher()
    theme = client.theme()
    tasks = [client.task(teacher, theme["id"]) for _ in range(3)]
    ids = {}
    for n, name in enumerate(("ali", "vali", "sami", "nodir")):
        token = client.student(name)
        link(client, token, 2000 + n, monkeypatch)
        ids[name] = (token, client.get("/api/users/me", token).json()["id"])

    yesterday = "'2026-11-19 12:00:00+05'"
    _solve(client, ids["ali"][0], tasks[0]["id"], yesterday)  # серия 1, сегодня не решал — напомнить
    _solve(client, ids["vali"][0], tasks[0]["id"], yesterday)  # и сегодня решил — не надо
    _solve(client, ids["vali"][0], tasks[1]["id"], "'2026-11-20 10:00:00+05'")
    _solve(client, ids["sami"][0], tasks[0]["id"], yesterday)  # выключил напоминания
    run(lambda c: bot.handle_message(c, 2002, "x", "/streak_off"))
    # nodir ничего не решал — серии нет.

    tz = "Asia/Dushanbe"
    assert run(lambda c: bot.enqueue_streak_reminders(c, datetime(2026, 11, 20, 18, 59), tz)) == 0
    assert run(lambda c: bot.enqueue_streak_reminders(c, datetime(2026, 11, 20, 19, 0), tz)) == 1
    assert run(lambda c: bot.enqueue_streak_reminders(c, datetime(2026, 11, 20, 21, 0), tz)) == 0  # без дублей
    assert run(lambda c: bot.enqueue_streak_reminders(c, datetime(2026, 11, 21, 23, 30), tz)) == 0  # ночью — нет
    sent = fetch("SELECT user_id, ref, text, url FROM notifications WHERE kind = 'streak'")
    assert [(row["user_id"], row["ref"]) for row in sent] == [(ids["ali"][1], "2026-11-20")]
    assert "<b>1 день</b>" in sent[0]["text"] and "заморозка (осталось: 1)" in sent[0]["text"]
    assert "/tasks/" in sent[0]["url"]

    # Решение на проверке у учителя — ученик сегодня занимался, не тревожим.
    manual = client.task(teacher, theme["id"], check_mode="manual")
    client.attempt(ids["sami"][0], manual["id"], "решение")
    client.sql(
        "UPDATE attempts SET created_at = '2026-11-21 10:00:00+05' WHERE student_id = $1 AND status = 'pending'",
        ids["sami"][1],
    )
    run(lambda c: bot.handle_message(c, 2002, "x", "/streak_on"))
    assert fetch("SELECT streak_reminder FROM telegram_links WHERE chat_id = 2002") == [{"streak_reminder": True}]
    # 21-го sami ждёт проверки, ali и vali — под угрозой.
    assert run(lambda c: bot.enqueue_streak_reminders(c, datetime(2026, 11, 21, 20, 0), tz)) == 2
    latest = {
        row["user_id"]: row["text"]
        for row in fetch("SELECT user_id, text FROM notifications WHERE kind = 'streak' AND ref = '2026-11-21'")
    }
    assert set(latest) == {ids["ali"][1], ids["vali"][1]}
    # У ali 20-е закрыла заморозка: серия ещё 1 день, но заморозок больше нет. У vali — 2 дня и заморозка.
    assert "<b>1 день</b>" in latest[ids["ali"][1]] and "Заморозок не осталось" in latest[ids["ali"][1]]
    assert "<b>2 дня</b>" in latest[ids["vali"][1]] and "осталось: 1" in latest[ids["vali"][1]]


def test_streak_command(client: ApiClient, monkeypatch: pytest.MonkeyPatch) -> None:
    from app import bot

    teacher = client.teacher()
    task = client.task(teacher, client.theme()["id"])
    student = client.student()
    link(client, student, 3001, monkeypatch)
    assert "Серии пока нет" in run(lambda c: bot.handle_message(c, 3001, "x", "/streak"))[0].text
    _solve(client, student, task["id"])
    reply = run(lambda c: bot.handle_message(c, 3001, "x", "/streak"))[0]
    assert "<b>1 день</b>" in reply.text and "уже решена" in reply.text and reply.url.endswith("/dashboard")
    assert "/streak" in run(lambda c: bot.handle_message(c, 3001, "x", "/help"))[0].text
    settings = {"daily_task": True, "notify": True, "streak_reminder": False}
    assert client.put("/api/telegram", student, json=settings).json()["streak_reminder"] is False
    # Старое приложение не передаёт streak_reminder — настройка не сбрасывается.
    old_app = client.put("/api/telegram", student, json={"daily_task": False, "notify": True}).json()
    assert old_app["streak_reminder"] is False and old_app["daily_task"] is False
