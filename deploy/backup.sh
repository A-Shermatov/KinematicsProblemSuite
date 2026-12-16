#!/usr/bin/env bash
# Резервная копия базы PostgreSQL и загруженных файлов (фото решений, аватары, сертификаты).
#
#   deploy/backup.sh            — копия в backups/, старше BACKUP_KEEP_DAYS дней удаляются
#
# Каждую ночь (cron на сервере, 03:00 по времени сервера):
#   0 3 * * * /srv/donish/deploy/backup.sh >> /var/log/donish-backup.log 2>&1
#
# Копии лежат на том же диске, что и база. Раз в неделю переносите свежую копию на другой компьютер
# или в облако: если сервер сломается целиком, копия на нём не поможет.

# Одинарные кавычки намеренно: $POSTGRES_USER и $POSTGRES_DB раскрываются внутри контейнера db.
# shellcheck disable=SC2016
# shellcheck source-path=SCRIPTDIR source=common.sh
. "$(dirname "$0")/common.sh"

mkdir -p "$BACKUP_DIR"
stamp="$(date '+%Y%m%d-%H%M%S')"
dump="$BACKUP_DIR/donish-$stamp.dump"
files="$BACKUP_DIR/uploads-$stamp.tar.gz"

log "Копия базы → $dump"
# Сначала во временный файл: оборванная копия не должна выглядеть готовой.
if ! db_sh 'pg_dump -U "$POSTGRES_USER" -d "$POSTGRES_DB" --format=custom' > "$dump.part"; then
    rm -f "$dump.part"
    die "pg_dump не сработал. Запущен ли контейнер db? ($DOCKER_COMPOSE ps)"
fi
[ -s "$dump.part" ] || { rm -f "$dump.part"; die "копия базы пустая"; }
# Проверяем, что архив читается: pg_restore --list разбирает оглавление файла.
if ! db_sh 'pg_restore --list > /dev/null' < "$dump.part"; then
    rm -f "$dump.part"
    die "копия базы не читается pg_restore"
fi
mv "$dump.part" "$dump"
log "База: $(du -h "$dump" | cut -f1)"

# Загруженные файлы лежат в томе uploads у бэкенда. Если бэкенд не запущен, пропускаем с предупреждением.
if compose exec -T backend tar -C /data -czf - uploads > "$files.part" 2>/dev/null; then
    mv "$files.part" "$files"
    log "Файлы: $files ($(du -h "$files" | cut -f1))"
else
    rm -f "$files.part"
    log "ВНИМАНИЕ: файлы не сохранены — контейнер backend не запущен. База сохранена."
fi

# Старые копии.
find "$BACKUP_DIR" -maxdepth 1 -type f \( -name 'donish-*.dump' -o -name 'uploads-*.tar.gz' \) \
    -mtime +"$BACKUP_KEEP_DAYS" -print -delete | sed 's/^/Удалена старая копия: /'

log "Готово."
