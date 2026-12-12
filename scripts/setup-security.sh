#!/usr/bin/env bash
# Crea los roles de mínimo privilegio y fija la contraseña del rol de lectura.
set -Eeuo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
load_env

if grep -q '^ADO_READONLY_PASSWORD=' "$ADO_ENV_FILE"; then
  RO_PW="$(grep '^ADO_READONLY_PASSWORD=' "$ADO_ENV_FILE" | cut -d= -f2-)"
else
  RO_PW="$(openssl rand -base64 24 | tr -d '/+=' | head -c 24)"
  umask 077
  printf 'ADO_READONLY_PASSWORD=%s\n' "$RO_PW" >> "$ADO_ENV_FILE"
fi

sed "s/CAMBIAR_EN_SETUP/${RO_PW}/" "$ROOT_DIR/database/security/roles.sql" | psql_db "$ADO_DB_NAME" -q -v ON_ERROR_STOP=1
ok "Roles creados: ado_owner, ado_migrator, ado_backend, ado_readonly, ado_auditor, ado_backup"
ok "Contraseña de ado_readonly en $ADO_ENV_FILE (no versionada)"
