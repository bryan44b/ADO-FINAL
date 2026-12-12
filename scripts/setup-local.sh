#!/usr/bin/env bash
# Prepara el entorno local: dependencias, variables, contenedor PostgreSQL 18.
# Es idempotente: no borra datos existentes.
set -Eeuo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

log "Verificando dependencias"
for c in docker psql openssl; do require_cmd "$c"; done
docker compose version >/dev/null 2>&1 || die "Docker Compose (plugin v2) no disponible"

log "Variables de entorno"
if [[ ! -f "$ADO_ENV_FILE" ]]; then
  mkdir -p "$(dirname "$ADO_ENV_FILE")"
  umask 077
  PW="$(openssl rand -base64 24 | tr -d '/+=' | head -c 28)"
  cat > "$ADO_ENV_FILE" <<EOF
POSTGRES_PASSWORD=$PW
ADO_DB_HOST=127.0.0.1
ADO_DB_PORT=5435
ADO_DB_NAME=ado_final
ADO_DB_TEST_NAME=ado_final_test
ADO_DB_USER=ado_admin
EOF
  ok "Creado $ADO_ENV_FILE (permisos 600)"
else
  ok "Reutilizando $ADO_ENV_FILE"
fi
chmod 600 "$ADO_ENV_FILE"

load_env

log "Levantando PostgreSQL 18 en Docker (127.0.0.1:$ADO_DB_PORT)"
compose up -d
wait_healthy

log "Estado de la base"
psql_db -tAc "select 'PostgreSQL ' || current_setting('server_version') || ' | ' || current_setting('TimeZone');"
ok "Entorno listo"
