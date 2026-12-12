#!/usr/bin/env bash
# Carga esquema + datos + verificacion en la base indicada.
# Uso: scripts/load_database.sh [ado_final|ado_final_test] [--no-verify]
set -Eeuo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
load_env
DB="${1:-$ADO_DB_NAME}"; VERIFY=1
[[ "${2:-}" == "--no-verify" ]] && VERIFY=0
log "Cargando ADO-FINAL en '$DB' (verificacion=$VERIFY)"
psql_db "$DB" -v run_verificacion="$VERIFY" -f "$ROOT_DIR/cargar_ado.sql" 2>&1 | tail -25
ok "Carga finalizada en $DB"
