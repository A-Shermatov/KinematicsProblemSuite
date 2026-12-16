#!/usr/bin/env bash
# Откат на версию, которая работала до последней выкатки (её запомнил deploy/deploy.sh).
#
#   deploy/rollback.sh
#
# Базу НЕ восстанавливает: миграции Donish только добавляют таблицы и колонки, и старая версия кода
# с ними работает, а данные, которые ученики внесли после выкатки, сохраняются.
# Если выкатка испортила данные, после отката восстановите копию, сделанную перед выкаткой:
#   deploy/restore.sh "$(cat deploy/.state/previous_dump)"

# shellcheck source-path=SCRIPTDIR source=common.sh
. "$(dirname "$0")/common.sh"

# Всё тело — в функции: bash прочитает скрипт целиком до git checkout,
# который может заменить или удалить сам этот файл (у старых версий нет папки deploy/).
main() {
    [ -f "$STATE_DIR/previous_commit" ] || die "не знаю, на что откатывать: нет $STATE_DIR/previous_commit"
    previous="$(cat "$STATE_DIR/previous_commit")"
    log "Откатываю на $(git log -1 --format='%h %s' "$previous")"

    git checkout --detach "$previous"
    compose build
    compose up -d --remove-orphans
    wait_healthy || die "старая версия тоже не поднялась — смотрите $DOCKER_COMPOSE logs backend"

    echo "$previous" > "$STATE_DIR/current_commit"
    log "Откат выполнен. Копия базы перед неудачной выкаткой: $(cat "$STATE_DIR/previous_dump" 2>/dev/null || echo 'не записана')"
}

main "$@"
