-- Серии дней: сама серия считается на лету из решённых попыток (см. app/modules/streaks/service.py),
-- здесь только настройка вечернего напоминания в Telegram «серия под угрозой».
ALTER TABLE telegram_links
    ADD COLUMN streak_reminder BOOLEAN NOT NULL DEFAULT TRUE;
