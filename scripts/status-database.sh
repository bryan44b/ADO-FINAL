#!/usr/bin/env bash
set -Eeuo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
load_env
compose ps
if psql -X -h "$ADO_DB_HOST" -p "$ADO_DB_PORT" -U "$ADO_DB_USER" -d "$ADO_DB_NAME" -tAc 'select 1' >/dev/null 2>&1; then
  ok "Conexion OK a $ADO_DB_NAME"
  psql_db -P pager=off -c "select count(*) as tablas_usuario from pg_class c join pg_namespace n on n.oid=c.relnamespace where n.nspname='public' and c.relkind='r';"
  psql_db -P pager=off -c "select relname as tabla, n_live_tup as filas from pg_stat_user_tables order by n_live_tup desc limit 10;"
else
  warn "Sin conexion a ${ADO_DB_HOST}:${ADO_DB_PORT}"
  exit 1
fi
