#!/usr/bin/env bash
# Utilidades comunes para los scripts de ADO-FINAL.
# No imprime secretos: solo rutas, estados y resultados.

set -Eeuo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
export ROOT_DIR

ADO_ENV_FILE="${ADO_ENV_FILE:-$HOME/.config/ado/ado.env}"

log()  { printf '\033[1;34m[ado]\033[0m %s\n' "$*"; }
ok()   { printf '\033[1;32m[ok ]\033[0m %s\n' "$*"; }
warn() { printf '\033[1;33m[warn]\033[0m %s\n' "$*" >&2; }
die()  { printf '\033[1;31m[err ]\033[0m %s\n' "$*" >&2; exit 1; }

require_cmd() {
  command -v "$1" >/dev/null 2>&1 || die "Falta el comando '$1'. Instálalo antes de continuar."
}

load_env() {
  if [[ -f "$ADO_ENV_FILE" ]]; then
    set -a
    # shellcheck disable=SC1090
    . "$ADO_ENV_FILE"
    set +a
  else
    die "No existe $ADO_ENV_FILE. Ejecuta scripts/setup-local.sh para generarlo."
  fi
  export PGPASSWORD="${POSTGRES_PASSWORD:?POSTGRES_PASSWORD no definido}"
  ADO_DB_HOST="${ADO_DB_HOST:-127.0.0.1}"
  ADO_DB_PORT="${ADO_DB_PORT:-5435}"
  ADO_DB_NAME="${ADO_DB_NAME:-ado_final}"
  ADO_DB_TEST_NAME="${ADO_DB_TEST_NAME:-ado_final_test}"
  ADO_DB_USER="${ADO_DB_USER:-ado_admin}"
  export ADO_DB_HOST ADO_DB_PORT ADO_DB_NAME ADO_DB_TEST_NAME ADO_DB_USER
}

psql_db() {
  local db="$ADO_DB_NAME"
  # El primer argumento es la base solo si no es una opción de psql.
  if [[ $# -gt 0 && "${1:0:1}" != "-" ]]; then db="$1"; shift; fi
  psql -X -v ON_ERROR_STOP=1 \
    -h "$ADO_DB_HOST" -p "$ADO_DB_PORT" -U "$ADO_DB_USER" -d "$db" "$@"
}

compose() {
  docker compose --project-directory "$ROOT_DIR" --env-file "$ADO_ENV_FILE" "$@"
}

wait_healthy() {
  local tries="${1:-60}"
  local status=""
  for _ in $(seq 1 "$tries"); do
    status="$(docker inspect -f '{{.State.Health.Status}}' ado-postgres 2>/dev/null || echo missing)"
    [[ "$status" == "healthy" ]] && { ok "PostgreSQL saludable"; return 0; }
    sleep 2
  done
  die "PostgreSQL no alcanzó estado healthy (último: $status)"
}
