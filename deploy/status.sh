#!/usr/bin/env bash
# Состояние сервисов: работает ли API, последняя применённая миграция, сколько пользователей и классов.
#
#   deploy/status.sh

# Одинарные кавычки намеренно: $POSTGRES_USER и $POSTGRES_DB раскрываются внутри контейнера db.
# shellcheck disable=SC2016
# shellcheck source-path=SCRIPTDIR source=common.sh
. "$(dirname "$0")/common.sh"

compose ps
if api_healthy; then
    log "API: работает"
else
    log "API: НЕ отвечает — смотрите $DOCKER_COMPOSE logs --tail=100 backend"
    exit 1
fi

sql() {
    db_sh "psql -U \"\$POSTGRES_USER\" -d \"\$POSTGRES_DB\" -tAc \"$1\""
}
log "Последняя миграция: $(sql 'SELECT max(name) FROM schema_migrations')"
log "Пользователей: $(sql 'SELECT count(*) FROM users')"
log "Классов: $(sql 'SELECT count(*) FROM classes' 2>/dev/null || echo 'таблицы ещё нет')"
