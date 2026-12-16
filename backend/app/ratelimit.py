"""Ограничение частоты запросов: защита входа от перебора и бесплатного лимита Gemini от исчерпания.

Счётчики хранятся в памяти процесса (скользящее окно). Этого достаточно, пока бэкенд работает одним
процессом uvicorn, как в docker-compose.yml. Если запустить несколько процессов или серверов, каждый
считает свои запросы, и фактический лимит умножится на их число — тогда счётчики стоит вынести в базу или Redis.

Лимиты на IP заданы с запасом: в школе весь класс часто выходит в интернет с одного адреса.
"""

from __future__ import annotations

import math
import time
from collections import deque
from collections.abc import Callable
from dataclasses import dataclass

from fastapi import HTTPException, Request, status


@dataclass(frozen=True)
class Limit:
    """Не больше `count` событий за `seconds` секунд."""

    count: int
    seconds: int


# Все лимиты в одном месте, чтобы их было легко найти и поменять.
LOGIN_PER_IP = Limit(60, 5 * 60)  # попытки входа с одного адреса (класс за одним Wi-Fi)
LOGIN_FAILS_PER_USERNAME = Limit(10, 15 * 60)  # неудачные пароли к одному логину, с любых адресов
REGISTER_PER_IP = Limit(60, 60 * 60)  # регистрации с одного адреса
CLASS_JOIN_PER_USER = Limit(20, 10 * 60)  # попытки войти в класс по коду
AI_PER_USER = Limit(30, 60 * 60)  # распознавание фото/PDF и перевод через Gemini

_ALL_LIMITS = (LOGIN_PER_IP, LOGIN_FAILS_PER_USERNAME, REGISTER_PER_IP, CLASS_JOIN_PER_USER, AI_PER_USER)
_CLEANUP_EVERY = 1000  # раз в столько проверок удаляем пустые и устаревшие ключи


class RateLimiter:
    def __init__(self, clock: Callable[[], float] = time.monotonic) -> None:
        self._clock = clock
        self._events: dict[str, deque[float]] = {}
        self._checks = 0

    def _window(self, key: str, limit: Limit, now: float) -> deque[float]:
        events = self._events.setdefault(key, deque())
        while events and events[0] <= now - limit.seconds:
            events.popleft()
        return events

    def retry_after(self, key: str, limit: Limit) -> int | None:
        """Сколько секунд ждать, если лимит исчерпан; None — можно."""
        now = self._clock()
        events = self._window(key, limit, now)
        if len(events) < limit.count:
            return None
        return max(1, math.ceil(events[0] + limit.seconds - now))

    def record(self, key: str, limit: Limit) -> None:
        now = self._clock()
        self._window(key, limit, now).append(now)
        self._checks += 1
        if self._checks % _CLEANUP_EVERY == 0:
            self._cleanup(now)

    def hit(self, key: str, limit: Limit) -> int | None:
        """Проверить и сразу засчитать событие. Возвращает секунды ожидания, если лимит исчерпан."""
        wait = self.retry_after(key, limit)
        if wait is None:
            self.record(key, limit)
        return wait

    def _cleanup(self, now: float) -> None:
        # События старше самого длинного окна уже ни на что не влияют.
        horizon = max(limit.seconds for limit in _ALL_LIMITS)
        for key in [k for k, v in self._events.items() if not v or v[-1] <= now - horizon]:
            del self._events[key]


def too_many(wait: int) -> HTTPException:
    minutes = max(1, math.ceil(wait / 60))
    return HTTPException(
        status.HTTP_429_TOO_MANY_REQUESTS,
        detail=f"Слишком много попыток. Попробуйте снова через {minutes} мин.",
        headers={"Retry-After": str(wait)},
    )


def client_ip(request: Request) -> str:
    # За nginx адрес приходит в X-Forwarded-For, uvicorn (--proxy-headers) кладёт его в request.client.
    return request.client.host if request.client else "unknown"


def _limiter(request: Request) -> RateLimiter | None:
    if not request.app.state.settings.rate_limit_enabled:
        return None
    return request.app.state.rate_limiter


def check(request: Request, key: str, limit: Limit) -> None:
    """Засчитать запрос и ответить 429, если лимит исчерпан."""
    limiter = _limiter(request)
    if limiter is None:
        return
    wait = limiter.hit(key, limit)
    if wait is not None:
        raise too_many(wait)


def ensure_not_blocked(request: Request, key: str, limit: Limit) -> None:
    """Ответить 429, если лимит исчерпан, ничего не засчитывая (для подсчёта только неудач)."""
    limiter = _limiter(request)
    if limiter is None:
        return
    wait = limiter.retry_after(key, limit)
    if wait is not None:
        raise too_many(wait)


def record(request: Request, key: str, limit: Limit) -> None:
    limiter = _limiter(request)
    if limiter is not None:
        limiter.record(key, limit)


def per_ip(name: str, limit: Limit) -> Callable[[Request], None]:
    """FastAPI-зависимость: лимит на один IP-адрес для конкретного действия."""

    def dependency(request: Request) -> None:
        check(request, f"{name}:ip:{client_ip(request)}", limit)

    return dependency
