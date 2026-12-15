# Классы и домашние задания. Модуль меняет только classes, class_members, homeworks, homework_tasks;
# задачи и попытки читает через JOIN.

# Задача решена: верный ответ или оценка учителя от 50 (как в подборках и прогрессе каталога).
_SOLVED = "a.status IN ('correct', 'graded') AND COALESCE(a.teacher_grade, a.system_grade, 0) >= 50"

_CLASS_COLUMNS = """
c.id, c.title, c.description, c.teacher_id, c.invite_code, c.created_at, c.updated_at,
trim(u.first_name || ' ' || u.last_name) AS teacher_name,
(SELECT count(*) FROM class_members m WHERE m.class_id = c.id)::int AS students_count,
(SELECT count(*) FROM homeworks h WHERE h.class_id = c.id)::int AS homeworks_count
"""

# $1 пользователь: классы, где он учитель или ученик
LIST_CLASSES = f"""
SELECT {_CLASS_COLUMNS}
FROM classes c
JOIN users u ON u.id = c.teacher_id
WHERE c.teacher_id = $1 OR EXISTS (SELECT 1 FROM class_members m WHERE m.class_id = c.id AND m.student_id = $1)
ORDER BY c.created_at DESC
"""

GET_CLASS = f"""
SELECT {_CLASS_COLUMNS}
FROM classes c
JOIN users u ON u.id = c.teacher_id
WHERE c.id = $1
"""

GET_CLASS_BY_CODE = f"""
SELECT {_CLASS_COLUMNS}
FROM classes c
JOIN users u ON u.id = c.teacher_id
WHERE c.invite_code = $1
"""

IS_MEMBER = "SELECT EXISTS (SELECT 1 FROM class_members WHERE class_id = $1 AND student_id = $2)"

COUNT_TEACHER_CLASSES = "SELECT count(*) FROM classes WHERE teacher_id = $1"

COUNT_MEMBERS = "SELECT count(*) FROM class_members WHERE class_id = $1"

INSERT_CLASS = """
INSERT INTO classes (title, description, teacher_id, invite_code) VALUES ($1, $2, $3, $4) RETURNING id
"""

UPDATE_CLASS = "UPDATE classes SET title = $2, description = $3, updated_at = now() WHERE id = $1"

SET_INVITE_CODE = "UPDATE classes SET invite_code = $2, updated_at = now() WHERE id = $1"

DELETE_CLASS = "DELETE FROM classes WHERE id = $1"

JOIN_CLASS = """
INSERT INTO class_members (class_id, student_id) VALUES ($1, $2) ON CONFLICT DO NOTHING
"""

REMOVE_MEMBER = "DELETE FROM class_members WHERE class_id = $1 AND student_id = $2"

# $1 класс: ученики и сколько домашних заданий каждый выполнил целиком
STUDENTS = f"""
SELECT u.id, u.username, u.first_name, u.last_name, u.avatar_path, m.joined_at,
       (SELECT count(*) FROM homeworks h
        WHERE h.class_id = m.class_id
          AND EXISTS (SELECT 1 FROM homework_tasks ht JOIN tasks k ON k.id = ht.task_id AND k.is_active
                      WHERE ht.homework_id = h.id)
          AND NOT EXISTS (
              SELECT 1 FROM homework_tasks ht JOIN tasks k ON k.id = ht.task_id AND k.is_active
              WHERE ht.homework_id = h.id
                AND NOT EXISTS (SELECT 1 FROM attempts a
                                WHERE a.task_id = ht.task_id AND a.student_id = m.student_id AND {_SOLVED}))
       )::int AS completed_homeworks
FROM class_members m
JOIN users u ON u.id = m.student_id
WHERE m.class_id = $1
ORDER BY lower(u.last_name), lower(u.first_name), lower(u.username)
"""

# $1 зритель (для его прогресса). Задачи и прогресс — только по активным задачам.
_HOMEWORK_COLUMNS = f"""
h.id, h.class_id, c.title AS class_title, c.teacher_id,
trim(u.first_name || ' ' || u.last_name) AS teacher_name,
h.title, h.description, h.due_at, h.created_at, h.updated_at,
(SELECT count(*) FROM homework_tasks ht JOIN tasks k ON k.id = ht.task_id AND k.is_active
 WHERE ht.homework_id = h.id)::int AS tasks_count,
(SELECT count(DISTINCT ht.task_id) FROM homework_tasks ht
 JOIN tasks k ON k.id = ht.task_id AND k.is_active
 JOIN attempts a ON a.task_id = ht.task_id AND a.student_id = $1 AND {_SOLVED}
 WHERE ht.homework_id = h.id)::int AS solved_count,
(SELECT count(*) FROM class_members m WHERE m.class_id = h.class_id)::int AS students_count,
(SELECT count(*) FROM class_members m
 WHERE m.class_id = h.class_id
   AND NOT EXISTS (
       SELECT 1 FROM homework_tasks ht JOIN tasks k ON k.id = ht.task_id AND k.is_active
       WHERE ht.homework_id = h.id
         AND NOT EXISTS (SELECT 1 FROM attempts a
                         WHERE a.task_id = ht.task_id AND a.student_id = m.student_id AND {_SOLVED}))
)::int AS completed_count
"""

_HOMEWORK_FROM = """
FROM homeworks h
JOIN classes c ON c.id = h.class_id
JOIN users u ON u.id = c.teacher_id
"""

# $1 пользователь, $2 класс (или NULL — все его классы). Сначала текущие (ближайший срок первым), потом прошедшие.
LIST_HOMEWORKS = f"""
SELECT {_HOMEWORK_COLUMNS}
{_HOMEWORK_FROM}
WHERE (c.teacher_id = $1
       OR EXISTS (SELECT 1 FROM class_members m WHERE m.class_id = c.id AND m.student_id = $1))
  AND ($2::bigint IS NULL OR h.class_id = $2)
ORDER BY h.due_at < now(),
         CASE WHEN h.due_at >= now() THEN h.due_at END ASC,
         h.due_at DESC
LIMIT 300
"""

GET_HOMEWORK = f"""
SELECT {_HOMEWORK_COLUMNS}
{_HOMEWORK_FROM}
WHERE h.id = $2
"""

INSERT_HOMEWORK = """
INSERT INTO homeworks (class_id, title, description, due_at, created_by) VALUES ($1, $2, $3, $4, $5) RETURNING id
"""

UPDATE_HOMEWORK = """
UPDATE homeworks SET title = $2, description = $3, due_at = $4, updated_at = now() WHERE id = $1
"""

DELETE_HOMEWORK = "DELETE FROM homeworks WHERE id = $1"

TASK_IDS = "SELECT task_id FROM homework_tasks WHERE homework_id = $1 ORDER BY position"

CLEAR_TASKS = "DELETE FROM homework_tasks WHERE homework_id = $1"

# $1 домашнее задание, $2 массив id задач по порядку
SET_TASKS = """
INSERT INTO homework_tasks (homework_id, task_id, position)
SELECT $1, id, ord::smallint
FROM unnest($2::bigint[]) WITH ORDINALITY AS x(id, ord)
"""

EXISTING_TASKS = "SELECT id FROM tasks WHERE id = ANY($1::bigint[]) AND is_active"

MEMBER_IDS = "SELECT student_id FROM class_members WHERE class_id = $1"

# $1 домашнее задание: по каждому ученику класса и каждой активной задаче — когда решил, есть ли решение
# на проверке и сколько было попыток. Попытки, сделанные до выдачи задания, тоже засчитываются.
PROGRESS = f"""
SELECT m.student_id, ht.task_id,
       min(a.created_at) FILTER (WHERE {_SOLVED}) AS solved_at,
       COALESCE(bool_or(a.status = 'pending'), FALSE) AS pending,
       count(a.id)::int AS attempts_count
FROM homeworks h
JOIN class_members m ON m.class_id = h.class_id
JOIN homework_tasks ht ON ht.homework_id = h.id
JOIN tasks k ON k.id = ht.task_id AND k.is_active
LEFT JOIN attempts a ON a.student_id = m.student_id AND a.task_id = ht.task_id
WHERE h.id = $1
GROUP BY m.student_id, ht.task_id
"""
