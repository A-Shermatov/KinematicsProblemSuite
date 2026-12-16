"""Классы и домашние задания.

Учитель создаёт класс и делится кодом-приглашением; ученик вступает по коду. Учитель выдаёт классу
домашнее задание — набор задач со сроком сдачи — и видит прогресс каждого ученика. Отдельной «сдачи» нет:
задание выполняется обычными попытками, как в каталоге и подборках.
"""

from __future__ import annotations

import re
import secrets
from datetime import UTC, datetime
from typing import Annotated, Literal
from zoneinfo import ZoneInfo

import asyncpg
from fastapi import APIRouter, Depends, HTTPException, Request, status
from pydantic import BaseModel, Field, field_validator

from app import ratelimit
from app.deps import Conn, CurrentUser, SettingsDep, Staff, User, not_found, require_roles
from app.i18n import RequestLang
from app.modules.classes import queries as q
from app.modules.content import queries as content_q
from app.modules.content.router import _public_task
from app.modules.content.schemas import TaskOut
from app.modules.telegram import notify
from app.storage import public_url

router = APIRouter(prefix="/classes", tags=["classes"])
homeworks_router = APIRouter(prefix="/homeworks", tags=["classes"])

Student = Annotated[CurrentUser, Depends(require_roles("student"))]

MAX_CLASSES_PER_TEACHER = 50
MAX_STUDENTS_PER_CLASS = 300
MAX_HOMEWORK_TASKS = 100

# Без похожих символов: нет O/0 и I/1, чтобы код легко продиктовать и переписать с доски.
INVITE_ALPHABET = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"
INVITE_LENGTH = 8


def new_invite_code() -> str:
    return "".join(secrets.choice(INVITE_ALPHABET) for _ in range(INVITE_LENGTH))


def normalize_invite_code(raw: str) -> str:
    """Ученик может ввести код с пробелами, дефисом или строчными буквами."""
    return re.sub(r"[\s-]+", "", raw).upper()


# ---------- Схемы ----------


class ClassIn(BaseModel):
    title: str = Field(min_length=1, max_length=100)
    description: str = Field(default="", max_length=1000)

    @field_validator("title", "description")
    @classmethod
    def strip(cls, value: str) -> str:
        return value.strip()


class JoinIn(BaseModel):
    code: str = Field(min_length=1, max_length=32)


class ClassOut(BaseModel):
    id: int
    title: str
    description: str
    teacher_id: int
    teacher_name: str
    invite_code: str | None  # только учителю класса
    students_count: int
    homeworks_count: int
    is_teacher: bool
    created_at: datetime
    updated_at: datetime


class ClassStudent(BaseModel):
    id: int
    username: str
    first_name: str
    last_name: str
    avatar_url: str | None
    joined_at: datetime
    completed_homeworks: int


class HomeworkIn(BaseModel):
    title: str = Field(min_length=1, max_length=150)
    description: str = Field(default="", max_length=2000)
    due_at: datetime
    task_ids: list[int] = Field(min_length=1, max_length=MAX_HOMEWORK_TASKS)

    @field_validator("title", "description")
    @classmethod
    def strip(cls, value: str) -> str:
        return value.strip()

    @field_validator("due_at")
    @classmethod
    def aware(cls, value: datetime) -> datetime:
        if value.tzinfo is None:
            raise ValueError("Срок сдачи должен быть с часовым поясом")
        return value

    @field_validator("task_ids")
    @classmethod
    def unique(cls, value: list[int]) -> list[int]:
        return list(dict.fromkeys(value))  # без повторов, порядок сохраняется


class HomeworkOut(BaseModel):
    id: int
    class_id: int
    class_title: str
    teacher_name: str
    title: str
    description: str
    due_at: datetime
    tasks_count: int
    solved_count: int  # решено текущим пользователем
    students_count: int
    completed_count: int | None  # сколько учеников решили всё — только учителю
    is_overdue: bool  # срок прошёл, а у текущего пользователя решено не всё
    can_edit: bool
    created_at: datetime
    updated_at: datetime


class ClassDetail(ClassOut):
    students: list[ClassStudent]  # только учителю класса
    homeworks: list[HomeworkOut]


class HomeworkDetail(HomeworkOut):
    tasks: list[TaskOut]


CellStatus = Literal["solved", "late", "pending", "tried", "none"]


class ProgressCell(BaseModel):
    task_id: int
    status: CellStatus
    solved_at: datetime | None
    attempts_count: int


class ProgressTask(BaseModel):
    id: int
    title: str


class ProgressStudent(BaseModel):
    id: int
    username: str
    first_name: str
    last_name: str
    avatar_url: str | None
    solved_count: int
    late_count: int
    cells: list[ProgressCell]


class HomeworkProgress(BaseModel):
    homework: HomeworkOut
    tasks: list[ProgressTask]
    students: list[ProgressStudent]


# ---------- Доступ ----------


def _is_class_teacher(row: asyncpg.Record, user: CurrentUser) -> bool:
    return user.is_admin or row["teacher_id"] == user.id


async def _get_class(conn: asyncpg.Connection, class_id: int, user: CurrentUser) -> tuple[asyncpg.Record, bool]:
    """Класс и признак «учитель класса». Чужим класс не виден вовсе (404)."""
    row = await conn.fetchrow(q.GET_CLASS, class_id)
    if row is None:
        raise not_found("Класс")
    if _is_class_teacher(row, user):
        return row, True
    if await conn.fetchval(q.IS_MEMBER, class_id, user.id):
        return row, False
    raise not_found("Класс")


async def _teacher_class(conn: asyncpg.Connection, class_id: int, user: CurrentUser) -> asyncpg.Record:
    row, is_teacher = await _get_class(conn, class_id, user)
    if not is_teacher:
        raise HTTPException(status.HTTP_403_FORBIDDEN, detail="Изменять класс может только его учитель")
    return row


def _class_out(row: asyncpg.Record, is_teacher: bool) -> ClassOut:
    data = dict(row)
    if not is_teacher:
        data["invite_code"] = None
    return ClassOut(**data, is_teacher=is_teacher)


def _homework_out(row: asyncpg.Record, user: CurrentUser, now: datetime | None = None) -> HomeworkOut:
    data = dict(row)
    can_edit = user.is_admin or row["teacher_id"] == user.id
    data.pop("teacher_id")
    now = now or datetime.now(UTC)
    overdue = row["due_at"] < now and row["solved_count"] < row["tasks_count"]
    return HomeworkOut(
        **{**data, "completed_count": row["completed_count"] if can_edit else None},
        is_overdue=overdue and not can_edit,
        can_edit=can_edit,
    )


async def _get_homework(conn: asyncpg.Connection, homework_id: int, user: CurrentUser) -> asyncpg.Record:
    row = await conn.fetchrow(q.GET_HOMEWORK, user.id, homework_id)
    if row is None:
        raise not_found("Домашнее задание")
    await _get_class(conn, row["class_id"], user)  # 404, если пользователь не из этого класса
    return row


async def _editable_homework(conn: asyncpg.Connection, homework_id: int, user: CurrentUser) -> asyncpg.Record:
    row = await _get_homework(conn, homework_id, user)
    if not (user.is_admin or row["teacher_id"] == user.id):
        raise HTTPException(status.HTTP_403_FORBIDDEN, detail="Изменять задание может только учитель класса")
    return row


async def _save_tasks(conn: asyncpg.Connection, homework_id: int, task_ids: list[int]) -> None:
    existing = {r["id"] for r in await conn.fetch(q.EXISTING_TASKS, task_ids)}
    missing = [task_id for task_id in task_ids if task_id not in existing]
    if missing:
        raise HTTPException(status.HTTP_422_UNPROCESSABLE_ENTITY, detail=f"Задачи не найдены: {missing}")
    await conn.execute(q.CLEAR_TASKS, homework_id)
    await conn.execute(q.SET_TASKS, homework_id, task_ids)


# ---------- Классы ----------


@router.get("", response_model=list[ClassOut])
async def list_classes(user: User, conn: Conn) -> list[ClassOut]:
    rows = await conn.fetch(q.LIST_CLASSES, user.id)
    return [_class_out(row, _is_class_teacher(row, user)) for row in rows]


@router.post("", response_model=ClassOut, status_code=status.HTTP_201_CREATED)
async def create_class(data: ClassIn, user: Staff, conn: Conn) -> ClassOut:
    if await conn.fetchval(q.COUNT_TEACHER_CLASSES, user.id) >= MAX_CLASSES_PER_TEACHER:
        raise HTTPException(status.HTTP_409_CONFLICT, detail=f"Можно вести не больше {MAX_CLASSES_PER_TEACHER} классов")
    for _ in range(5):  # совпадение кода почти невозможно, но повторим
        try:
            async with conn.transaction():
                class_id = await conn.fetchval(q.INSERT_CLASS, data.title, data.description, user.id, new_invite_code())
            break
        except asyncpg.UniqueViolationError:
            continue
    else:  # pragma: no cover
        raise HTTPException(status.HTTP_503_SERVICE_UNAVAILABLE, detail="Не удалось создать код, попробуйте ещё раз")
    return _class_out(await conn.fetchrow(q.GET_CLASS, class_id), True)


@router.post("/join", response_model=ClassOut)
async def join_class(data: JoinIn, user: Student, conn: Conn, request: Request) -> ClassOut:
    # Считаем только неверные коды: так коды классов не подобрать перебором, а обычный вход не мешает.
    fails_key = f"class-join-fail:user:{user.id}"
    ratelimit.ensure_not_blocked(request, fails_key, ratelimit.CLASS_JOIN_PER_USER)
    row = await conn.fetchrow(q.GET_CLASS_BY_CODE, normalize_invite_code(data.code))
    if row is None:
        ratelimit.record(request, fails_key, ratelimit.CLASS_JOIN_PER_USER)
        raise HTTPException(status.HTTP_404_NOT_FOUND, detail="Класс с таким кодом не найден")
    if not await conn.fetchval(q.IS_MEMBER, row["id"], user.id):
        if await conn.fetchval(q.COUNT_MEMBERS, row["id"]) >= MAX_STUDENTS_PER_CLASS:
            raise HTTPException(status.HTTP_409_CONFLICT, detail="В классе уже максимум учеников")
        await conn.execute(q.JOIN_CLASS, row["id"], user.id)
    return _class_out(await conn.fetchrow(q.GET_CLASS, row["id"]), False)


@router.get("/{class_id}", response_model=ClassDetail)
async def get_class(class_id: int, user: User, conn: Conn) -> ClassDetail:
    row, is_teacher = await _get_class(conn, class_id, user)
    students: list[ClassStudent] = []
    if is_teacher:
        for r in await conn.fetch(q.STUDENTS, class_id):
            data = dict(r)
            data["avatar_url"] = public_url(data.pop("avatar_path"))
            students.append(ClassStudent(**data))
    now = datetime.now(UTC)
    homeworks = [_homework_out(r, user, now) for r in await conn.fetch(q.LIST_HOMEWORKS, user.id, class_id)]
    return ClassDetail(**_class_out(row, is_teacher).model_dump(), students=students, homeworks=homeworks)


@router.put("/{class_id}", response_model=ClassOut)
async def update_class(class_id: int, data: ClassIn, user: User, conn: Conn) -> ClassOut:
    await _teacher_class(conn, class_id, user)
    await conn.execute(q.UPDATE_CLASS, class_id, data.title, data.description)
    return _class_out(await conn.fetchrow(q.GET_CLASS, class_id), True)


@router.delete("/{class_id}", status_code=status.HTTP_204_NO_CONTENT)
async def delete_class(class_id: int, user: User, conn: Conn) -> None:
    await _teacher_class(conn, class_id, user)
    await conn.execute(q.DELETE_CLASS, class_id)


@router.post("/{class_id}/invite-code", response_model=ClassOut)
async def regenerate_invite_code(class_id: int, user: User, conn: Conn) -> ClassOut:
    """Новый код: старый перестаёт работать, ученики, которые уже в классе, остаются."""
    await _teacher_class(conn, class_id, user)
    for _ in range(5):
        try:
            async with conn.transaction():
                await conn.execute(q.SET_INVITE_CODE, class_id, new_invite_code())
            break
        except asyncpg.UniqueViolationError:
            continue
    return _class_out(await conn.fetchrow(q.GET_CLASS, class_id), True)


@router.delete("/{class_id}/students/{student_id}", status_code=status.HTTP_204_NO_CONTENT)
async def remove_student(class_id: int, student_id: int, user: User, conn: Conn) -> None:
    """Учитель исключает ученика; ученик может выйти из класса сам."""
    _, is_teacher = await _get_class(conn, class_id, user)
    if not is_teacher and student_id != user.id:
        raise HTTPException(status.HTTP_403_FORBIDDEN, detail="Исключать учеников может только учитель класса")
    await conn.execute(q.REMOVE_MEMBER, class_id, student_id)


@router.post("/{class_id}/homeworks", response_model=HomeworkOut, status_code=status.HTTP_201_CREATED)
async def create_homework(
    class_id: int, data: HomeworkIn, user: User, conn: Conn, settings: SettingsDep
) -> HomeworkOut:
    class_row = await _teacher_class(conn, class_id, user)
    if data.due_at <= datetime.now(UTC):
        raise HTTPException(status.HTTP_422_UNPROCESSABLE_ENTITY, detail="Срок сдачи должен быть в будущем")
    async with conn.transaction():
        homework_id = await conn.fetchval(
            q.INSERT_HOMEWORK, class_id, data.title, data.description, data.due_at, user.id
        )
        await _save_tasks(conn, homework_id, data.task_ids)
        due = data.due_at.astimezone(ZoneInfo(settings.timezone)).strftime("%d.%m.%Y %H:%M")
        text = (
            f"📚 Новое домашнее задание в классе «{notify.esc(class_row['title'])}»: "
            f"<b>{notify.esc(data.title)}</b>. Срок сдачи — {due}."
        )
        for r in await conn.fetch(q.MEMBER_IDS, class_id):
            await notify.enqueue(conn, r["student_id"], "homework", str(homework_id), text, f"/homeworks/{homework_id}")
    return _homework_out(await conn.fetchrow(q.GET_HOMEWORK, user.id, homework_id), user)


# ---------- Домашние задания ----------


@homeworks_router.get("", response_model=list[HomeworkOut])
async def list_homeworks(user: User, conn: Conn, class_id: int | None = None) -> list[HomeworkOut]:
    now = datetime.now(UTC)
    return [_homework_out(r, user, now) for r in await conn.fetch(q.LIST_HOMEWORKS, user.id, class_id)]


@homeworks_router.get("/{homework_id}", response_model=HomeworkDetail)
async def get_homework(homework_id: int, user: User, conn: Conn, lang: RequestLang) -> HomeworkDetail:
    row = await _get_homework(conn, homework_id, user)
    order = [r["task_id"] for r in await conn.fetch(q.TASK_IDS, homework_id)]
    rows = {r["id"]: r for r in await conn.fetch(content_q.TASKS_BY_IDS, order, user.id)}
    tasks = [_public_task(rows[task_id], lang, user) for task_id in order if task_id in rows]
    return HomeworkDetail(**_homework_out(row, user).model_dump(), tasks=tasks)


@homeworks_router.get("/{homework_id}/progress", response_model=HomeworkProgress)
async def get_progress(homework_id: int, user: User, conn: Conn, lang: RequestLang) -> HomeworkProgress:
    row = await _editable_homework(conn, homework_id, user)
    order = [r["task_id"] for r in await conn.fetch(q.TASK_IDS, homework_id)]
    task_rows = {r["id"]: r for r in await conn.fetch(content_q.TASKS_BY_IDS, order, user.id)}
    tasks = [
        ProgressTask(id=task_id, title=_public_task(task_rows[task_id], lang, user).title)
        for task_id in order
        if task_id in task_rows
    ]
    cells_by_student: dict[int, dict[int, asyncpg.Record]] = {}
    for r in await conn.fetch(q.PROGRESS, homework_id):
        cells_by_student.setdefault(r["student_id"], {})[r["task_id"]] = r

    due_at: datetime = row["due_at"]
    students: list[ProgressStudent] = []
    for s in await conn.fetch(q.STUDENTS, row["class_id"]):
        cells: list[ProgressCell] = []
        for task in tasks:
            r = cells_by_student.get(s["id"], {}).get(task.id)
            solved_at = r["solved_at"] if r else None
            attempts = r["attempts_count"] if r else 0
            if solved_at is not None:
                cell: CellStatus = "solved" if solved_at <= due_at else "late"
            elif r and r["pending"]:
                cell = "pending"
            elif attempts:
                cell = "tried"
            else:
                cell = "none"
            cells.append(ProgressCell(task_id=task.id, status=cell, solved_at=solved_at, attempts_count=attempts))
        students.append(
            ProgressStudent(
                id=s["id"],
                username=s["username"],
                first_name=s["first_name"],
                last_name=s["last_name"],
                avatar_url=public_url(s["avatar_path"]),
                solved_count=sum(c.status in ("solved", "late") for c in cells),
                late_count=sum(c.status == "late" for c in cells),
                cells=cells,
            )
        )
    return HomeworkProgress(homework=_homework_out(row, user), tasks=tasks, students=students)


@homeworks_router.put("/{homework_id}", response_model=HomeworkOut)
async def update_homework(homework_id: int, data: HomeworkIn, user: User, conn: Conn) -> HomeworkOut:
    await _editable_homework(conn, homework_id, user)
    async with conn.transaction():
        await conn.execute(q.UPDATE_HOMEWORK, homework_id, data.title, data.description, data.due_at)
        await _save_tasks(conn, homework_id, data.task_ids)
    return _homework_out(await conn.fetchrow(q.GET_HOMEWORK, user.id, homework_id), user)


@homeworks_router.delete("/{homework_id}", status_code=status.HTTP_204_NO_CONTENT)
async def delete_homework(homework_id: int, user: User, conn: Conn) -> None:
    await _editable_homework(conn, homework_id, user)
    await conn.execute(q.DELETE_HOMEWORK, homework_id)
