-- Копия базы (pg_dump) должна восстанавливаться. pg_restore создаёт таблицы с пустым search_path,
-- и колонка tasks.condition_key не создавалась: task_text_key вызывала task_text_norm без схемы.
-- Логика функции не меняется, поэтому сохранённые значения condition_key пересчитывать не нужно.
CREATE OR REPLACE FUNCTION task_text_key(title TEXT, condition TEXT) RETURNS TEXT
LANGUAGE sql IMMUTABLE PARALLEL SAFE AS $$
    SELECT CASE WHEN char_length(c) >= 20 THEN c ELSE public.task_text_norm(title) || '|' || c END
    FROM (SELECT public.task_text_norm(condition) AS c) AS normalized
$$;
