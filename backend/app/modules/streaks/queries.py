"""SQL для серий дней."""

from app.modules.stats.queries import SOLVED_CONDITION

# Дни (по местному времени), когда пользователь решил хотя бы одну задачу. $1 пользователь, $2 часовой пояс.
SOLVED_DAYS = f"""
SELECT DISTINCT (a.created_at AT TIME ZONE $2::text)::date AS day
FROM attempts a
WHERE a.student_id = $1 AND {SOLVED_CONDITION}
"""
