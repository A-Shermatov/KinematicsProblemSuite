from __future__ import annotations

from typing import Annotated

from fastapi import APIRouter, File, HTTPException, Query, UploadFile, status

from app.deps import Conn, SettingsDep, User, not_found
from app.i18n import RequestLang
from app.modules.auth import queries as auth_q
from app.modules.auth.router import check_password, check_region
from app.modules.content import queries as content_q
from app.modules.content.levels import start_difficulty
from app.modules.content.router import _public_task
from app.modules.content.schemas import TaskOut
from app.modules.users import queries as q
from app.modules.users.schemas import (
    OnboardingIn,
    PasswordChange,
    ProfileUpdate,
    UserOut,
)
from app.security import hash_password, verify_password
from app.storage import delete_file, save_image

router = APIRouter(prefix="/users", tags=["users"])


@router.get("/me", response_model=UserOut)
async def get_me(user: User, conn: Conn) -> UserOut:
    row = await conn.fetchrow(q.GET_BY_ID, user.id)
    return UserOut.from_row(row)


@router.patch("/me", response_model=UserOut)
async def update_me(data: ProfileUpdate, user: User, conn: Conn) -> UserOut:
    if await conn.fetchval(q.USERNAME_TAKEN, data.username, user.id):
        raise HTTPException(status.HTTP_409_CONFLICT, detail="Имя пользователя уже занято")
    await check_region(conn, data.country_code, data.region_id)
    row = await conn.fetchrow(
        q.UPDATE_PROFILE,
        user.id,
        data.username,
        data.first_name,
        data.last_name,
        data.city,
        data.school,
        data.country_code,
        data.region_id,
    )
    return UserOut.from_row(row)


@router.post("/me/password", status_code=status.HTTP_204_NO_CONTENT)
async def change_password(data: PasswordChange, user: User, conn: Conn) -> None:
    row = await conn.fetchrow(q.GET_AUTH_BY_USERNAME, user.username)
    if row is None or not verify_password(data.current_password, row["password_hash"]):
        raise HTTPException(status.HTTP_400_BAD_REQUEST, detail="Текущий пароль указан неверно")
    await check_password(conn, data.new_password, user.username)
    async with conn.transaction():
        await conn.execute(q.UPDATE_PASSWORD, user.id, hash_password(data.new_password))
        # После смены пароля все остальные сессии должны перелогиниться.
        await conn.execute(auth_q.REVOKE_ALL_FOR_USER, user.id)


@router.put("/me/avatar", response_model=UserOut)
async def upload_avatar(
    user: User,
    conn: Conn,
    settings: SettingsDep,
    file: Annotated[UploadFile, File()],
) -> UserOut:
    path = await save_image(file, upload_dir=settings.upload_dir, subdir="avatars", max_bytes=settings.max_upload_bytes)
    old = await conn.fetchrow(q.GET_BY_ID, user.id)
    row = await conn.fetchrow(q.UPDATE_AVATAR, user.id, path)
    delete_file(settings.upload_dir, old["avatar_path"])
    return UserOut.from_row(row)


@router.delete("/me/avatar", response_model=UserOut)
async def delete_avatar(user: User, conn: Conn, settings: SettingsDep) -> UserOut:
    old = await conn.fetchrow(q.GET_BY_ID, user.id)
    row = await conn.fetchrow(q.UPDATE_AVATAR, user.id, None)
    delete_file(settings.upload_dir, old["avatar_path"])
    return UserOut.from_row(row)


@router.put("/me/onboarding", response_model=UserOut)
async def save_onboarding(data: OnboardingIn, user: User, conn: Conn) -> UserOut:
    """Первый вход: класс, предметы и цель. Повторный вызов просто обновляет выбор."""
    if data.subject_ids and await conn.fetchval(q.COUNT_ACTIVE_SUBJECTS, data.subject_ids) != len(data.subject_ids):
        raise HTTPException(422, detail="Такого предмета нет")
    async with conn.transaction():
        await conn.execute(q.CLEAR_SUBJECTS, user.id)
        if data.subject_ids:
            await conn.execute(q.ADD_SUBJECTS, user.id, data.subject_ids)
        row = await conn.fetchrow(q.SAVE_ONBOARDING, user.id, data.grade, data.goal)
    return UserOut.from_row(row)


@router.get("/me/starter-task", response_model=TaskOut | None)
async def starter_task(
    user: User,
    conn: Conn,
    lang: RequestLang,
    skip: Annotated[int | None, Query(description="Не предлагать эту задачу (кнопка «Другая задача»)")] = None,
) -> TaskOut | None:
    """Одна задача для новичка: с автопроверкой, из его предметов, за которую он ещё не брался.

    Сложность — по классу из первого входа (класс задаёт только, с чего начать, и ничего не скрывает).
    """
    prefs = await conn.fetchrow(q.STARTER_PREFS, user.id)
    row = await conn.fetchrow(
        content_q.STARTER_TASK, user.id, list(prefs["subject_ids"] or []), skip, start_difficulty(prefs["grade"])
    )
    return _public_task(row, lang, user) if row else None


@router.get("/{user_id}", response_model=UserOut)
async def get_user(user_id: int, viewer: User, conn: Conn) -> UserOut:
    row = await conn.fetchrow(q.GET_BY_ID, user_id)
    if row is None:
        raise not_found("Пользователь")
    out = UserOut.from_row(row)
    return out if viewer.id == user_id or viewer.role == "admin" else out.public()
