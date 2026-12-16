#!/usr/bin/env bash
# Проверка, что копия базы восстанавливается. Рабочую базу НЕ трогает:
# разворачивает копию во временную базу donish_restore_check, считает строки и удаляет её.
#
#   deploy/restore-check.sh                         — последняя копия из backups/
#   deploy/restore-check.sh backups/donish-….dump   — конкретная копия
#
# Запускайте раз в неделю (cron) и после каждой выкатки: копия, которую ни разу не восстанавливали,
# может оказаться бесполезной ровно тогда, когда понадобится.
#   0 4 * * 0 /srv/donish/deploy/restore-check.sh >> /var/log/donish-backup.log 2>&1

# Одинарные кавычки намеренно: $POSTGRES_USER и $POSTGRES_DB раскрываются внутри контейнера db.
# shellcheck disable=SC2016
# shellcheck source-path=SCRIPTDIR source=common.sh
. "$(dirname "$0")/common.sh"

dump="${1:-$(latest_dump)}"
[ -n "$dump" ] && [ -f "$dump" ] || die "нет копии базы в $BACKUP_DIR — сначала deploy/backup.sh"

check_db=donish_restore_check
log "Проверяю $dump во временной базе $check_db"
db_sh "dropdb -U \"\$POSTGRES_USER\" --if-exists $check_db && createdb -U \"\$POSTGRES_USER\" $check_db"

cleanup() {
    db_sh "dropdb -U \"\$POSTGRES_USER\" --if-exists $check_db" || true
}
trap cleanup EXIT

restore_into "$check_db" < "$dump"

count() {
    db_sh "psql -U \"\$POSTGRES_USER\" -d $check_db -tAc \"$1\""
}
users="$(count 'SELECT count(*) FROM users')"
tasks="$(count 'SELECT count(*) FROM tasks')"
last_migration="$(count 'SELECT max(name) FROM schema_migrations')"
log "Восстановилось: пользователей $users, задач $tasks, последняя миграция $last_migration"
[ "${users:-0}" -gt 0 ] || die "в восстановленной базе нет пользователей — копия подозрительная"
log "Копия в порядке."
