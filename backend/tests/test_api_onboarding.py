"""Первый вход ученика: класс, предметы, цель и первая лёгкая задача."""

from tests.conftest import ApiClient


def _subject(client: ApiClient, title: str) -> tuple[int, int]:
    """Предмет с одной темой: (id предмета, id темы)."""
    admin = client.admin_token()
    subject = client.post("/api/admin/subjects", admin, json={"title": title}).json()
    theme = client.post("/api/admin/themes", admin, json={"subject_id": subject["id"], "title": f"{title}: тема"})
    assert theme.status_code == 201, theme.text
    return subject["id"], theme.json()["id"]


def test_new_student_needs_onboarding(client: ApiClient) -> None:
    client.register("newbie")
    login = client.login("newbie")
    assert login["user"]["onboarding_needed"] is True
    assert login["user"]["grade"] is None and login["user"]["subject_ids"] == []
    token = login["access_token"]
    assert client.get("/api/users/me", token).json()["onboarding_needed"] is True

    # Учителю и администратору знакомство не показываем.
    teacher = client.teacher()
    assert client.get("/api/users/me", teacher).json()["onboarding_needed"] is False
    assert client.get("/api/users/me", client.admin_token()).json()["onboarding_needed"] is False


def test_save_onboarding(client: ApiClient) -> None:
    physics, _ = _subject(client, "Физика")
    math, _ = _subject(client, "Математика")
    token = client.student("ali")

    saved = client.put(
        "/api/users/me/onboarding", token, json={"grade": 8, "subject_ids": [math, physics, math], "goal": "olympiad"}
    )
    assert saved.status_code == 200, saved.text
    user = saved.json()
    assert user["onboarding_needed"] is False
    assert user["grade"] == 8 and user["goal"] == "olympiad"
    assert user["subject_ids"] == sorted([math, physics])
    assert client.get("/api/users/me", token).json()["subject_ids"] == sorted([math, physics])

    # Повторно — просто меняем выбор.
    again = client.put("/api/users/me/onboarding", token, json={"grade": 9, "subject_ids": [physics], "goal": "exam"})
    assert again.json()["grade"] == 9 and again.json()["subject_ids"] == [physics] and again.json()["goal"] == "exam"

    # Неверные значения.
    assert client.put("/api/users/me/onboarding", token, json={"grade": 12}).status_code == 422
    assert client.put("/api/users/me/onboarding", token, json={"goal": "fun"}).status_code == 422
    assert client.put("/api/users/me/onboarding", token, json={"subject_ids": [999999]}).status_code == 422
    assert client.put("/api/users/me/onboarding", None, json={}).status_code == 401

    # Другие пользователи не видят класс, цель и предметы.
    other = client.student("vali")
    seen = client.get(f"/api/users/{user['id']}", other).json()
    assert seen["grade"] is None and seen["goal"] is None and seen["subject_ids"] == []
    assert client.get(f"/api/users/{user['id']}", client.admin_token()).json()["grade"] == 9


def test_skip_onboarding(client: ApiClient) -> None:
    token = client.student("skipper")
    skipped = client.put("/api/users/me/onboarding", token, json={})
    assert skipped.status_code == 200, skipped.text
    assert skipped.json()["onboarding_needed"] is False and skipped.json()["grade"] is None


def test_starter_task(client: ApiClient) -> None:
    physics, physics_theme = _subject(client, "Физика")
    math, math_theme = _subject(client, "Математика")
    teacher = client.teacher()
    hard_physics = client.task(teacher, physics_theme, difficulty=500)
    easy_physics = client.task(teacher, physics_theme, difficulty=200)
    manual = client.task(teacher, physics_theme, difficulty=100, check_mode="manual")
    easy_math = client.task(teacher, math_theme, difficulty=100, answer="4", unit=None)

    token = client.student("ali")
    # Без выбранных предметов — самая лёгкая с автопроверкой из любых (ручная проверка не подходит).
    first = client.get("/api/users/me/starter-task", token)
    assert first.status_code == 200, first.text
    assert first.json()["id"] == easy_math["id"] and "answer" not in first.json()
    assert first.json()["id"] != manual["id"]

    # Выбрал физику — сначала физика, даже если в математике есть задача полегче.
    client.put("/api/users/me/onboarding", token, json={"grade": 7, "subject_ids": [physics]})
    assert client.get("/api/users/me/starter-task", token).json()["id"] == easy_physics["id"]
    # «Другая задача».
    other = client.get("/api/users/me/starter-task", token, params={"skip": easy_physics["id"]})
    assert other.json()["id"] == hard_physics["id"]

    # Взялся за задачу — следующей предлагаем другую.
    assert client.attempt(token, easy_physics["id"], "20").json()["status"] == "correct"
    assert client.get("/api/users/me/starter-task", token).json()["id"] == hard_physics["id"]
    assert client.attempt(token, hard_physics["id"], "1").json()["status"] == "incorrect"
    # В физике больше нечего предложить — берём из других предметов.
    assert client.get("/api/users/me/starter-task", token).json()["id"] == easy_math["id"]
    client.attempt(token, easy_math["id"], "4")
    assert client.get("/api/users/me/starter-task", token).json() is None


def test_starter_task_prefers_popular(client: ApiClient) -> None:
    _, theme = _subject(client, "Физика")
    teacher = client.teacher()
    quiet = client.task(teacher, theme, difficulty=100)
    popular = client.task(teacher, theme, difficulty=100)
    for name in ("fan1", "fan2"):
        assert client.attempt(client.student(name), popular["id"], "20").json()["status"] == "correct"
    assert quiet["id"] < popular["id"]
    assert client.get("/api/users/me/starter-task", client.student("newbie")).json()["id"] == popular["id"]


def test_start_difficulty_by_grade(client: ApiClient) -> None:
    token = client.student("ali")
    assert client.get("/api/users/me", token).json()["start_difficulty"] == 100
    for grade, level in ((7, 100), (8, 100), (9, 200), (10, 200), (11, 300)):
        saved = client.put("/api/users/me/onboarding", token, json={"grade": grade})
        assert saved.json()["start_difficulty"] == level, grade
    # Чужим класс не виден — и уровень тоже.
    me = client.get("/api/users/me", token).json()
    assert client.get(f"/api/users/{me['id']}", client.student("vali")).json()["start_difficulty"] == 100


def test_starter_task_by_grade(client: ApiClient) -> None:
    _, theme = _subject(client, "Физика")
    teacher = client.teacher()
    easy = client.task(teacher, theme, difficulty=100)
    middle = client.task(teacher, theme, difficulty=200)
    hard = client.task(teacher, theme, difficulty=400)

    # 7-й класс — самая лёгкая, 9-й — с 200, 11-й (старт 300) — ближайшая посложнее, 400.
    for name, grade, expected in (("grade7", 7, easy), ("grade9", 9, middle), ("grade11", 11, hard)):
        token = client.student(name)
        client.put("/api/users/me/onboarding", token, json={"grade": grade})
        assert client.get("/api/users/me/starter-task", token).json()["id"] == expected["id"], grade

    # Задач не ниже стартовой нет — даём самую сложную из тех, что легче, а не самую лёгкую.
    token = client.student("grade11b")
    client.put("/api/users/me/onboarding", token, json={"grade": 11})
    client.attempt(token, hard["id"], "20")
    assert client.get("/api/users/me/starter-task", token).json()["id"] == middle["id"]


def test_theme_tasks_from_easy_to_hard(client: ApiClient) -> None:
    _, theme = _subject(client, "Физика")
    teacher = client.teacher()
    for level in (500, 100, 300, 100, 200):
        client.task(teacher, theme, difficulty=level)
    tasks = client.get("/api/tasks", None, params={"theme_id": theme}).json()
    assert [task["difficulty"] for task in tasks] == [100, 100, 200, 300, 500]
    # При равной сложности — в порядке добавления.
    assert tasks[0]["id"] < tasks[1]["id"]
