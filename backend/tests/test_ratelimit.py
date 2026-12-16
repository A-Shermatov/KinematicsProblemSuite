"""Ограничение частоты запросов: скользящее окно и лимиты на вход, вход в класс и ИИ."""

from __future__ import annotations

import pytest

from app import ratelimit
from app.ratelimit import Limit, RateLimiter
from tests.conftest import PASSWORD, ApiClient


class FakeClock:
    def __init__(self) -> None:
        self.now = 1000.0

    def __call__(self) -> float:
        return self.now


def test_sliding_window_blocks_and_recovers() -> None:
    clock = FakeClock()
    limiter = RateLimiter(clock)
    limit = Limit(3, 60)
    assert [limiter.hit("k", limit) for _ in range(3)] == [None, None, None]
    assert limiter.hit("k", limit) == 60  # ждать до выхода первого события из окна
    assert limiter.hit("other", limit) is None  # у другого ключа свой счётчик
    clock.now += 30
    assert limiter.hit("k", limit) == 30
    clock.now += 30
    assert limiter.hit("k", limit) is None  # первое событие вышло из окна


def test_retry_after_does_not_count() -> None:
    limiter = RateLimiter(FakeClock())
    limit = Limit(1, 60)
    for _ in range(5):
        assert limiter.retry_after("k", limit) is None
    limiter.record("k", limit)
    assert limiter.retry_after("k", limit) == 60


def test_cleanup_drops_old_keys() -> None:
    clock = FakeClock()
    limiter = RateLimiter(clock)
    limiter.record("old", Limit(5, 60))
    clock.now += 2 * 60 * 60
    limiter._cleanup(clock.now)
    assert "old" not in limiter._events


def test_wrong_passwords_lock_one_username(limited_client: ApiClient, monkeypatch: pytest.MonkeyPatch) -> None:
    monkeypatch.setattr(ratelimit, "LOGIN_FAILS_PER_USERNAME", Limit(3, 900))
    client = limited_client
    client.register("ali")
    client.register("vali")
    for _ in range(3):
        assert client.post("/api/auth/login", json={"username": "ali", "password": "wrong-pass"}).status_code == 401
    blocked = client.post("/api/auth/login", json={"username": "ali", "password": PASSWORD})
    assert blocked.status_code == 429, blocked.text
    assert int(blocked.headers["Retry-After"]) > 0
    assert "Слишком много попыток" in blocked.json()["detail"]
    # Другой ученик с того же адреса входит как обычно.
    assert client.post("/api/auth/login", json={"username": "vali", "password": PASSWORD}).status_code == 200


def test_successful_logins_do_not_lock(limited_client: ApiClient, monkeypatch: pytest.MonkeyPatch) -> None:
    monkeypatch.setattr(ratelimit, "LOGIN_FAILS_PER_USERNAME", Limit(2, 900))
    limited_client.register("ali")
    for _ in range(5):
        limited_client.login("ali")


def test_wrong_class_codes_are_limited(limited_client: ApiClient, monkeypatch: pytest.MonkeyPatch) -> None:
    monkeypatch.setattr(ratelimit, "CLASS_JOIN_PER_USER", Limit(3, 600))
    client = limited_client
    teacher = client.teacher()
    code = client.post("/api/classes", teacher, json={"title": "9 А"}).json()["invite_code"]
    student = client.student("ali")
    for _ in range(3):
        assert client.post("/api/classes/join", student, json={"code": "ZZZZZZZZ"}).status_code == 404
    assert client.post("/api/classes/join", student, json={"code": code}).status_code == 429
    # У другого ученика свой счётчик.
    assert client.post("/api/classes/join", client.student("vali"), json={"code": code}).status_code == 200


def test_ai_translate_is_limited_per_teacher(limited_client: ApiClient, monkeypatch: pytest.MonkeyPatch) -> None:
    monkeypatch.setattr(ratelimit, "AI_PER_USER", Limit(1, 3600))
    client = limited_client
    teacher = client.teacher()
    payload = {"source": "ru", "target": "en", "title": "Поезд", "condition": "Поезд едет."}
    first = client.post("/api/tasks/import/translate", teacher, json=payload)
    assert first.status_code != 429, first.text  # без ключа Gemini будет 503, но запрос засчитан
    assert client.post("/api/tasks/import/translate", teacher, json=payload).status_code == 429


def test_disabled_by_setting(client: ApiClient, monkeypatch: pytest.MonkeyPatch) -> None:
    monkeypatch.setattr(ratelimit, "LOGIN_FAILS_PER_USERNAME", Limit(1, 900))
    client.register("ali")
    for _ in range(3):
        assert client.post("/api/auth/login", json={"username": "ali", "password": "wrong-pass"}).status_code == 401
    client.login("ali")
