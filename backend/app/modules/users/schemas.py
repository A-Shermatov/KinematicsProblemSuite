from __future__ import annotations

from datetime import datetime
from typing import Any, Literal

from pydantic import BaseModel, Field, field_validator

from app.modules.content.levels import DEFAULT_START_DIFFICULTY, start_difficulty
from app.modules.geo.countries import COUNTRY_CODES, DEFAULT_COUNTRY
from app.storage import public_url

Role = Literal["student", "teacher", "admin"]
Goal = Literal["olympiad", "exam", "school"]

# Класс (параллель), который ученик выбирает при первом входе. Предметы физики начинаются с 7-го.
GRADE_MIN, GRADE_MAX = 1, 11

USERNAME_PATTERN = r"^[A-Za-z0-9_.-]{3,50}$"


class UserOut(BaseModel):
    id: int
    username: str
    first_name: str
    last_name: str
    role: Role
    is_active: bool
    avatar_url: str | None
    country_code: str = "TJ"
    region_id: int | None = None
    region_name: str | None = None
    city: str | None
    school: str | None
    created_at: datetime
    # Первый вход: класс, цель и предметы, которые выбрал ученик. Видны только ему и администратору.
    grade: int | None = None
    goal: Goal | None = None
    subject_ids: list[int] = []
    # Ученику ещё не показывали знакомство с платформой.
    onboarding_needed: bool = False
    # С какой сложности начинать в теме (зависит от класса). Задачи по классам не скрываются.
    start_difficulty: int = DEFAULT_START_DIFFICULTY

    @classmethod
    def from_row(cls, row: Any) -> UserOut:
        return cls(
            id=row["id"],
            username=row["username"],
            first_name=row["first_name"],
            last_name=row["last_name"],
            role=row["role"],
            is_active=row["is_active"],
            avatar_url=public_url(row["avatar_path"]),
            country_code=row["country_code"],
            region_id=row["region_id"],
            region_name=row["region_name"],
            city=row["city"],
            school=row["school"],
            created_at=row["created_at"],
            grade=row["grade"],
            goal=row["goal"],
            subject_ids=list(row["subject_ids"] or []),
            onboarding_needed=row["role"] == "student" and row["onboarded_at"] is None,
            start_difficulty=start_difficulty(row["grade"]),
        )

    def public(self) -> UserOut:
        """Для чужих глаз: без класса, цели и предметов."""
        return self.model_copy(
            update={
                "grade": None,
                "goal": None,
                "subject_ids": [],
                "onboarding_needed": False,
                "start_difficulty": DEFAULT_START_DIFFICULTY,
            }
        )


def clean_place(value: str | None) -> str | None:
    """«  лицей   №1 » → «лицей №1»; пустая строка → None."""
    if value is None:
        return None
    return " ".join(value.split()) or None


class LocationFields(BaseModel):
    """Страна (по умолчанию Таджикистан), область, город и школа. Всё, кроме страны, необязательно."""

    country_code: str = DEFAULT_COUNTRY
    region_id: int | None = None
    city: str | None = Field(default=None, max_length=60)
    school: str | None = Field(default=None, max_length=120)

    @field_validator("city", "school")
    @classmethod
    def clean(cls, value: str | None) -> str | None:
        return clean_place(value)

    @field_validator("country_code")
    @classmethod
    def country(cls, value: str) -> str:
        value = value.strip().upper()
        if value not in COUNTRY_CODES:
            raise ValueError("Неизвестная страна")
        return value


class ProfileUpdate(LocationFields):
    username: str = Field(pattern=USERNAME_PATTERN)
    first_name: str = Field(min_length=1, max_length=50)
    last_name: str = Field(default="", max_length=50)

    @field_validator("first_name", "last_name")
    @classmethod
    def strip(cls, value: str) -> str:
        return value.strip()


class PasswordChange(BaseModel):
    current_password: str
    # Требования (длина из настроек, буква, цифра) проверяет роутер.
    new_password: str = Field(min_length=1, max_length=72)


class ActiveUpdate(BaseModel):
    is_active: bool


class RoleUpdate(BaseModel):
    role: Role


class OnboardingIn(BaseModel):
    """Знакомство с платформой. Всё необязательно: ученик может пропустить любой шаг."""

    grade: int | None = Field(default=None, ge=GRADE_MIN, le=GRADE_MAX)
    subject_ids: list[int] = Field(default_factory=list, max_length=50)
    goal: Goal | None = None

    @field_validator("subject_ids")
    @classmethod
    def unique(cls, value: list[int]) -> list[int]:
        return list(dict.fromkeys(value))
