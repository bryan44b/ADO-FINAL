#!/usr/bin/env bash
# Aplica database/migrations/*.sql en orden, con registro en schema_migrations.
set -Eeuo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
load_env
DB="${1:-$ADO_DB_NAME}"
psql_db "$DB" -q -c "CREATE SCHEMA IF NOT EXISTS ado_meta; CREATE TABLE IF NOT EXISTS ado_meta.schema_migrations (version text primary key, applied_at timestamptz not null default now());"
# Migra el registro histórico si quedó en public (mantiene public con 30 tablas de negocio).
if [[ "$(psql_db "$DB" -tAc "select to_regclass('public.schema_migrations') is not null")" == "t" ]]; then
  psql_db "$DB" -q -c "INSERT INTO ado_meta.schema_migrations(version, applied_at) SELECT version, applied_at FROM public.schema_migrations ON CONFLICT DO NOTHING; DROP TABLE public.schema_migrations;"
fi
shopt -s nullglob
for f in "$ROOT_DIR"/database/migrations/*.sql; do
  v="$(basename "$f")"
  done_="$(psql_db "$DB" -tAc "select 1 from ado_meta.schema_migrations where version='$v'")"
  if [[ "$done_" == "1" ]]; then log "omitida $v"; continue; fi
  log "aplicando $v"
  psql_db "$DB" -f "$f"
  psql_db "$DB" -q -c "insert into ado_meta.schema_migrations(version) values ('$v');"
done
ok "Migraciones al dia en $DB"
