-- Классы и домашние задания.
-- Учитель создаёт класс, ученики вступают по коду-приглашению. Учитель выдаёт классу домашнее задание:
-- набор задач со сроком сдачи. Прогресс считается по обычным попыткам (attempts), отдельной сдачи нет.
CREATE TABLE classes (
    id          BIGSERIAL PRIMARY KEY,
    title       TEXT        NOT NULL CHECK (char_length(title) BETWEEN 1 AND 100),
    description TEXT        NOT NULL DEFAULT '' CHECK (char_length(description) <= 1000),
    teacher_id  BIGINT      NOT NULL REFERENCES users (id) ON DELETE CASCADE,
    -- Код-приглашение: 8 символов без похожих букв и цифр (нет O/0, I/1), хранится в верхнем регистре.
    invite_code TEXT        NOT NULL UNIQUE CHECK (invite_code ~ '^[A-Z2-9]{8}$'),
    created_at  TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at  TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX classes_teacher_idx ON classes (teacher_id);

CREATE TABLE class_members (
    class_id   BIGINT      NOT NULL REFERENCES classes (id) ON DELETE CASCADE,
    student_id BIGINT      NOT NULL REFERENCES users (id) ON DELETE CASCADE,
    joined_at  TIMESTAMPTZ NOT NULL DEFAULT now(),
    PRIMARY KEY (class_id, student_id)
);
CREATE INDEX class_members_student_idx ON class_members (student_id);

CREATE TABLE homeworks (
    id          BIGSERIAL PRIMARY KEY,
    class_id    BIGINT      NOT NULL REFERENCES classes (id) ON DELETE CASCADE,
    title       TEXT        NOT NULL CHECK (char_length(title) BETWEEN 1 AND 150),
    description TEXT        NOT NULL DEFAULT '' CHECK (char_length(description) <= 2000),
    due_at      TIMESTAMPTZ NOT NULL,
    created_by  BIGINT      REFERENCES users (id) ON DELETE SET NULL,
    created_at  TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at  TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX homeworks_class_idx ON homeworks (class_id, due_at DESC);

CREATE TABLE homework_tasks (
    homework_id BIGINT   NOT NULL REFERENCES homeworks (id) ON DELETE CASCADE,
    task_id     BIGINT   NOT NULL REFERENCES tasks (id) ON DELETE CASCADE,
    position    SMALLINT NOT NULL,
    PRIMARY KEY (homework_id, task_id)
);
CREATE INDEX homework_tasks_task_idx ON homework_tasks (task_id);
