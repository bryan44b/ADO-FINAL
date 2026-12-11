#!/usr/bin/env bash
# Ejecuta 99_verificacion.sql sobre la base indicada (por defecto ado_final).
set -Eeuo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
load_env
DB="${1:-$ADO_DB_NAME}"
psql_db "$DB" -P pager=off -f "$ROOT_DIR/99_verificacion.sql" 2>&1 | tail -20
