# Общие настройки скриптов выкатки. Подключается из других скриптов: . deploy/common.sh
# Запускать на сервере из любой папки: скрипты сами переходят в корень репозитория.

set -euo pipefail

# Папка со скриптами и корень репозитория на сервере. DONISH_ROOT нужен для первой выкатки,
# когда скрипты запускаются из временной папки (на сервере ещё старая версия без deploy/).
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="${DONISH_ROOT:-$(cd "$SCRIPT_DIR/.." && pwd)}"
cd "$ROOT"

# Команда Docker Compose. Можно переопределить, например: DOCKER_COMPOSE="docker-compose".
DOCKER_COMPOSE="${DOCKER_COMPOSE:-docker compose}"
# Куда складывать копии базы и загруженных файлов и сколько дней их хранить.
BACKUP_DIR="${BACKUP_DIR:-$ROOT/backups}"
BACKUP_KEEP_DAYS="${BACKUP_KEEP_DAYS:-14}"
# Здесь deploy.sh запоминает, какой коммит работал до выкатки (для отката).
# shellcheck disable=SC2034  # используется в deploy.sh и rollback.sh
STATE_DIR="$ROOT/deploy/.state"

compose() {
    # shellcheck disable=SC2086  # DOCKER_COMPOSE может состоять из нескольких слов
    $DOCKER_COMPOSE "$@"
}

log() {
    printf '[%s] %s\n' "$(date '+%Y-%m-%d %H:%M:%S')" "$*"
}

die() {
    log "ОШИБКА: $*" >&2
    exit 1
}

# Команда внутри контейнера базы; переменные POSTGRES_USER и POSTGRES_DB берутся из самого контейнера.
db_sh() {
    compose exec -T db sh -c "$1"
}

latest_dump() {
    # shellcheck disable=SC2012  # имена файлов наши, без пробелов
    ls -1t "$BACKUP_DIR"/donish-*.dump 2>/dev/null | head -n 1
}

api_healthy() {
    compose exec -T backend python -c \
        "import urllib.request,sys; sys.exit(0 if urllib.request.urlopen('http://127.0.0.1:8000/api/health', timeout=3).status == 200 else 1)" \
        > /dev/null 2>&1
}

# Ждёт до 2 минут, пока API ответит. Бэкенд перед этим применяет миграции, это может занять время.
wait_healthy() {
    for _ in $(seq 1 40); do
        api_healthy && return 0
        sleep 3
    done
    return 1
}

# Разворачивает копию (файл на stdin) в базу $1 через psql.
# pg_restore сам ставит пустой search_path, а копии, сделанные до миграции 027, без схемы public
# не восстанавливаются (функция task_text_key). Поэтому SQL идёт через psql с search_path = public.
restore_into() {
    # Конвейер собирается на сервере (bash с pipefail): ошибка pg_restore не потеряется.
    db_sh 'pg_restore --no-owner -f -' \
        | sed "s/set_config('search_path', '', false)/set_config('search_path', 'public', false)/" \
        | db_sh "psql -q -U \"\$POSTGRES_USER\" -d $1 -v ON_ERROR_STOP=1 > /dev/null"
}
