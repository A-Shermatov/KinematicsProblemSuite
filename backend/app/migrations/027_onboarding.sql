-- Первый вход ученика: класс (параллель), предметы и цель. Нужно, чтобы новичок не попадал в пустой кабинет:
-- после выбора ему сразу дают одну лёгкую задачу.
ALTER TABLE users
    ADD COLUMN grade        SMALLINT CHECK (grade BETWEEN 1 AND 11),
    ADD COLUMN goal         TEXT CHECK (goal IN ('olympiad', 'exam', 'school')),
    -- Когда ученик прошёл (или пропустил) знакомство. NULL — ещё не проходил.
    ADD COLUMN onboarded_at TIMESTAMPTZ;

-- Тем, кто зарегистрировался раньше, знакомство не показываем.
UPDATE users SET onboarded_at = created_at;

CREATE TABLE user_subjects (
    user_id    BIGINT NOT NULL REFERENCES users (id) ON DELETE CASCADE,
    subject_id BIGINT NOT NULL REFERENCES subjects (id) ON DELETE CASCADE,
    PRIMARY KEY (user_id, subject_id)
);
