#!/usr/bin/env bash
# Восстановление рабочей базы из копии. ЗАМЕНЯЕТ текущие данные: всё, что ученики и учителя
# сделали после копии, пропадёт. Нужно только если выкатка испортила данные; для обычного отката
# кода (deploy/rollback.sh) база не восстанавливается.
#
#   deploy/restore.sh backups/donish-20261216-030000.dump [backups/uploads-20261216-030000.tar.gz]

# Одинарные кавычки намеренно: $POSTGRES_USER и $POSTGRES_DB раскрываются внутри контейнера db.
# shellcheck disable=SC2016
# shellcheck source-path=SCRIPTDIR source=common.sh
. "$(dirname "$0")/common.sh"

dump="${1:-}"
files="${2:-}"
[ -n "$dump" ] && [ -f "$dump" ] || die "укажите файл копии: deploy/restore.sh backups/donish-….dump"

echo "Рабочая база будет заменена копией $dump."
echo "Всё, что изменилось после неё, пропадёт. Перед этим будет сделана ещё одна копия текущего состояния."
read -r -p "Чтобы продолжить, введите RESTORE: " answer
[ "$answer" = "RESTORE" ] || die "отменено"

log "Копия текущего состояния на всякий случай"
"$SCRIPT_DIR/backup.sh"

log "Останавливаю сайт, бэкенд и бота, чтобы никто не писал в базу"
compose stop web admin bot backend

log "Восстанавливаю базу"
db_sh 'dropdb -U "$POSTGRES_USER" "$POSTGRES_DB" && createdb -U "$POSTGRES_USER" "$POSTGRES_DB"'
restore_into '"$POSTGRES_DB"' < "$dump"

if [ -n "$files" ]; then
    [ -f "$files" ] || die "нет файла $files"
    log "Восстанавливаю загруженные файлы"
    compose run --rm --no-deps -T --entrypoint sh backend -c 'rm -rf /data/uploads/* && tar -C /data -xzf -' < "$files"
fi

log "Запускаю всё обратно"
compose up -d
log "Готово. Проверьте сайт и deploy/status.sh"
