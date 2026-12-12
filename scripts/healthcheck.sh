#!/usr/bin/env bash
# Comprobaciones de salud del entorno local. No modifica datos.
set -Eeuo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
load_env

fail=0
ok_or_fail() { if [[ "$2" == "$3" ]]; then ok "$1 ($2)"; else warn "FALLA: $1 (obtenido '$2', esperado '$3')"; fail=1; fi; }

health="$(docker inspect -f '{{.State.Health.Status}}' ado-postgres 2>/dev/null || echo missing)"
ok_or_fail "contenedor healthy" "$health" "healthy"

conn="$(psql_db -tAc 'select 1' 2>/dev/null || echo error)"
ok_or_fail "conexion psql" "$conn" "1"

tablas="$(psql_db -tAc "select count(*) from pg_class c join pg_namespace n on n.oid=c.relnamespace where n.nspname='public' and c.relkind='r'" 2>/dev/null || echo 0)"
ok_or_fail "30 tablas de negocio" "$tablas" "30"

btg="$(psql_db -tAc "select count(*) from pg_extension where extname='btree_gist'" 2>/dev/null || echo 0)"
ok_or_fail "extension btree_gist" "$btg" "1"

tz="$(psql_db -tAc 'show timezone' 2>/dev/null || echo '')"
ok_or_fail "zona horaria" "$tz" "America/Mexico_City"

trg="$(psql_db -tAc "select count(*) from pg_trigger t join pg_class c on c.oid=t.tgrelid join pg_namespace n on n.oid=c.relnamespace where not t.tgisinternal and n.nspname='public'" 2>/dev/null || echo -1)"
ok_or_fail "sin triggers de usuario" "$trg" "0"

mig="$(psql_db -tAc "select count(*) from ado_meta.schema_migrations" 2>/dev/null || echo 0)"
if [[ "$mig" -ge 3 ]]; then ok "migraciones aplicadas ($mig)"; else warn "FALLA: migraciones aplicadas ($mig)"; fail=1; fi

exit $fail
