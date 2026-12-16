#!/usr/bin/env bash
# Выкатка новой версии на сервер: копия базы → свежий код → сборка → перезапуск → проверка.
#
#   deploy/deploy.sh             — выкатить последнюю версию ветки master
#   deploy/deploy.sh <коммит>    — выкатить конкретный коммит или тег
#
# Миграции базы применяет сам бэкенд при старте, поэтому копия базы делается ДО перезапуска.
# Если что-то пошло не так — deploy/rollback.sh вернёт предыдущую версию.

# shellcheck source-path=SCRIPTDIR source=common.sh
. "$(dirname "$0")/common.sh"

# Всё тело — в функции: bash прочитает скрипт целиком до git checkout,
# который может заменить или удалить сам этот файл (у старых версий нет папки deploy/).
main() {
    target="${1:-origin/master}"

    [ -f .env ] || die "нет файла .env (cp .env.example .env и заполните)"
    if [ -n "$(git status --porcelain --untracked-files=no)" ]; then
        die "в папке есть незакоммиченные изменения кода — разберитесь с ними перед выкаткой (git status)"
    fi

    mkdir -p "$STATE_DIR"
    previous="$(git rev-parse HEAD)"

    log "Получаю код"
    git fetch --tags origin
    new="$(git rev-parse --verify "$target^{commit}")" || die "не найден коммит $target"
    if [ "$new" = "$previous" ]; then
        log "Уже выкачена эта версия ($(git log -1 --format='%h %s' "$new")). Перезапуск не нужен."
        exit 0
    fi
    log "Было:  $(git log -1 --format='%h %s' "$previous")"
    log "Будет: $(git log -1 --format='%h %s' "$new")"
    new_migrations="$(git diff --name-only "$previous" "$new" -- backend/app/migrations/ || true)"
    if [ -n "$new_migrations" ]; then
        log "Новые миграции базы:"
        while read -r name; do echo "    $name"; done <<< "$new_migrations"
    fi

    log "Копия базы и файлов перед выкаткой"
    "$SCRIPT_DIR/backup.sh"
    echo "$previous" > "$STATE_DIR/previous_commit"
    latest_dump > "$STATE_DIR/previous_dump"

    log "Переключаю код на $new"
    git checkout --detach "$new"

    log "Собираю образы (сайт продолжает работать на старой версии)"
    if ! compose build; then
        git checkout --detach "$previous"
        die "сборка не удалась, код возвращён на $previous, сайт не трогали"
    fi

    log "Перезапускаю сервисы (бэкенд при старте применит миграции)"
    compose up -d --remove-orphans

    if ! wait_healthy; then
        log "Новая версия не поднялась. Логи бэкенда:"
        compose logs --tail=60 backend || true
        die "выкатка не удалась. Откат: deploy/rollback.sh"
    fi

    echo "$new" > "$STATE_DIR/current_commit"
    log "Выкачено: $(git log -1 --format='%h %s' "$new")"
    log "Откат при проблемах: deploy/rollback.sh (вернёт $(git rev-parse --short "$previous"))"
}

main "$@"
