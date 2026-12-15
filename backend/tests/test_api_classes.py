from datetime import UTC, datetime, timedelta

from app.modules.classes.router import INVITE_ALPHABET, new_invite_code, normalize_invite_code
from tests.conftest import ApiClient


def _future(days: int = 7) -> str:
    return (datetime.now(UTC) + timedelta(days=days)).isoformat()


def test_invite_code_format() -> None:
    code = new_invite_code()
    assert len(code) == 8 and set(code) <= set(INVITE_ALPHABET)
    assert not set("01IO") & set(INVITE_ALPHABET)
    assert normalize_invite_code(" abcd-ef 23 ") == "ABCDEF23"


def test_class_lifecycle(client: ApiClient) -> None:
    teacher = client.teacher()
    other_teacher = client.teacher("other")
    assert client.post("/api/classes", client.student("intruder"), json={"title": "7 А"}).status_code == 403

    created = client.post("/api/classes", teacher, json={"title": " 9 «Б», физика ", "description": "Школа №1"})
    assert created.status_code == 201, created.text
    klass = created.json()
    assert klass["title"] == "9 «Б», физика" and klass["is_teacher"] is True
    assert len(klass["invite_code"]) == 8 and klass["students_count"] == 0
    url = f"/api/classes/{klass['id']}"

    # Ученик вступает по коду (регистр, пробелы и дефис не важны), повторное вступление ничего не ломает.
    student = client.student("ali")
    code = klass["invite_code"]
    messy = f" {code[:4].lower()}-{code[4:]} "
    joined = client.post("/api/classes/join", student, json={"code": messy})
    assert joined.status_code == 200, joined.text
    assert joined.json()["invite_code"] is None and joined.json()["is_teacher"] is False
    assert client.post("/api/classes/join", student, json={"code": code}).status_code == 200
    assert client.post("/api/classes/join", student, json={"code": "ZZZZZZZZ"}).status_code == 404
    # Учитель по коду не вступает.
    assert client.post("/api/classes/join", other_teacher, json={"code": code}).status_code == 403

    # Учитель видит учеников и код, ученик — нет; чужим класс не виден.
    detail = client.get(url, teacher).json()
    assert [s["username"] for s in detail["students"]] == ["ali"] and detail["students_count"] == 1
    as_student = client.get(url, student).json()
    assert as_student["students"] == [] and as_student["invite_code"] is None
    assert client.get(url, other_teacher).status_code == 404
    assert [c["id"] for c in client.get("/api/classes", student).json()] == [klass["id"]]
    assert client.get("/api/classes", other_teacher).json() == []

    # Изменять класс может только учитель.
    assert client.put(url, student, json={"title": "Взлом"}).status_code == 403
    assert client.put(url, teacher, json={"title": "9 Б"}).json()["title"] == "9 Б"

    # Новый код: старый больше не работает, ученики остаются.
    renewed = client.post(f"{url}/invite-code", teacher).json()
    assert renewed["invite_code"] != code and renewed["students_count"] == 1
    late = client.student("late")
    assert client.post("/api/classes/join", late, json={"code": code}).status_code == 404
    assert client.post("/api/classes/join", late, json={"code": renewed["invite_code"]}).status_code == 200

    # Ученик не может исключить другого, но может выйти сам; учитель исключает.
    late_id = client.get("/api/users/me", late).json()["id"]
    ali_id = client.get("/api/users/me", student).json()["id"]
    assert client.delete(f"{url}/students/{ali_id}", late).status_code == 403
    assert client.delete(f"{url}/students/{late_id}", late).status_code == 204
    assert client.get(url, late).status_code == 404
    assert client.delete(f"{url}/students/{ali_id}", teacher).status_code == 204
    assert client.get(url, teacher).json()["students"] == []

    assert client.delete(url, student).status_code == 404
    assert client.delete(url, teacher).status_code == 204
    assert client.get(url, teacher).status_code == 404


def test_homework_progress(client: ApiClient) -> None:
    theme = client.theme()
    teacher = client.teacher()
    tasks = [client.task(teacher, theme["id"], title=f"Задача {i}") for i in range(3)]
    manual = client.task(teacher, theme["id"], title="С фото", check_mode="manual", answer="Решение")
    klass = client.post("/api/classes", teacher, json={"title": "8 В"}).json()
    hw_url = f"/api/classes/{klass['id']}/homeworks"
    alice, bob = client.student("alice"), client.student("bob")
    for token in (alice, bob):
        client.post("/api/classes/join", token, json={"code": klass["invite_code"]})
    # Telegram у Алисы привязан — ей придёт уведомление о новом задании.
    alice_id = client.get("/api/users/me", alice).json()["id"]
    client.sql("INSERT INTO telegram_links (user_id, chat_id) VALUES ($1, 1001)", alice_id)

    ids = [tasks[1]["id"], tasks[0]["id"], manual["id"], tasks[1]["id"]]  # повтор отбрасывается
    payload = {"title": "Равномерное движение", "description": "До пятницы", "due_at": _future(), "task_ids": ids}
    assert client.post(hw_url, alice, json=payload).status_code == 403
    past = {**payload, "due_at": (datetime.now(UTC) - timedelta(hours=1)).isoformat()}
    assert client.post(hw_url, teacher, json=past).status_code == 422
    assert client.post(hw_url, teacher, json={**payload, "task_ids": []}).status_code == 422
    assert client.post(hw_url, teacher, json={**payload, "task_ids": [999999]}).status_code == 422
    assert client.post(hw_url, teacher, json={**payload, "due_at": "2030-01-01T10:00:00"}).status_code == 422

    created = client.post(hw_url, teacher, json=payload)
    assert created.status_code == 201, created.text
    homework = created.json()
    assert homework["tasks_count"] == 3 and homework["completed_count"] == 0 and homework["can_edit"] is True
    url = f"/api/homeworks/{homework['id']}"

    # Ученик видит задание с задачами в порядке учителя; прогресс — его собственный.
    detail = client.get(url, alice).json()
    assert [t["id"] for t in detail["tasks"]] == [tasks[1]["id"], tasks[0]["id"], manual["id"]]
    assert detail["can_edit"] is False and detail["completed_count"] is None and detail["solved_count"] == 0
    client.attempt(alice, tasks[0]["id"], "20")
    client.attempt(alice, tasks[1]["id"], "20")
    client.attempt(bob, tasks[0]["id"], "5")
    client.attempt(bob, manual["id"], "Решение в тетради")
    assert client.get(url, alice).json()["solved_count"] == 2
    mine = client.get("/api/homeworks", alice).json()
    assert [(h["id"], h["solved_count"], h["is_overdue"]) for h in mine] == [(homework["id"], 2, False)]
    assert client.get(url, client.student("stranger")).status_code == 404
    assert client.get(f"{url}/progress", alice).status_code == 403

    # Прогресс для учителя: по каждому ученику и каждой задаче.
    progress = client.get(f"{url}/progress", teacher).json()
    assert [t["id"] for t in progress["tasks"]] == [tasks[1]["id"], tasks[0]["id"], manual["id"]]
    by_name = {s["username"]: [c["status"] for c in s["cells"]] for s in progress["students"]}
    assert by_name == {"alice": ["solved", "solved", "none"], "bob": ["none", "tried", "pending"]}

    # Срок прошёл: решение после срока помечается «late», у ученика — просрочено.
    client.sql("UPDATE homeworks SET due_at = now() - interval '1 minute' WHERE id = $1", homework["id"])
    client.attempt(bob, tasks[0]["id"], "20")
    progress = client.get(f"{url}/progress", teacher).json()
    bob_row = next(s for s in progress["students"] if s["username"] == "bob")
    assert [c["status"] for c in bob_row["cells"]] == ["none", "late", "pending"]
    assert (bob_row["solved_count"], bob_row["late_count"]) == (1, 1)
    assert client.get(url, bob).json()["is_overdue"] is True

    # Учитель видит, сколько учеников выполнили задание целиком.
    attempt_id = client.attempt(alice, manual["id"], "Фото решения").json()["id"]
    graded = client.post(f"/api/attempts/{attempt_id}/grade", teacher, json={"grade": 90, "feedback": "Хорошо"})
    assert graded.status_code == 200, graded.text
    assert client.get(url, teacher).json()["completed_count"] == 1
    students = client.get(f"/api/classes/{klass['id']}", teacher).json()["students"]
    assert {s["username"]: s["completed_homeworks"] for s in students} == {"alice": 1, "bob": 0}

    # Уведомление в Telegram получила только Алиса (у Боба бот не привязан).
    rows = client.sql_value("SELECT array_agg(user_id) FROM notifications WHERE kind = 'homework'")
    assert rows == [alice_id]

    # Изменение и удаление — только учитель класса.
    update = {**payload, "title": "Равномерное движение (исправлено)", "task_ids": [tasks[2]["id"]]}
    assert client.put(url, alice, json=update).status_code == 403
    updated = client.put(url, teacher, json=update).json()
    assert (updated["title"], updated["tasks_count"]) == ("Равномерное движение (исправлено)", 1)
    assert client.delete(url, alice).status_code == 403
    assert client.delete(url, teacher).status_code == 204
    assert client.get(url, teacher).status_code == 404

    # Удаление класса удаляет и его задания.
    second = client.post(hw_url, teacher, json=payload).json()
    client.delete(f"/api/classes/{klass['id']}", teacher)
    assert client.get(f"/api/homeworks/{second['id']}", teacher).status_code == 404
