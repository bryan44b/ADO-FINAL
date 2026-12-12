#!/usr/bin/env bash
# Restaura un respaldo en una base independiente (nunca sobre produccion).
# Uso: scripts/restore-database.sh backups/archivo.dump [base_destino]
set -Eeuo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
load_env
[[ $# -ge 1 ]] || die "Uso: $0 <archivo.dump> [base_destino]"
FILE="$1"; TARGET="${2:-ado_final_restore}"
[[ -f "$FILE" ]] || die "No existe $FILE"
if [[ "$TARGET" == "$ADO_DB_NAME" ]]; then die "Rechazado: restauracion sobre la base de produccion"; fi
psql_db postgres -c "DROP DATABASE IF EXISTS \"$TARGET\";" 
psql_db postgres -c "CREATE DATABASE \"$TARGET\" OWNER \"$ADO_DB_USER\";"
pg_restore -h "$ADO_DB_HOST" -p "$ADO_DB_PORT" -U "$ADO_DB_USER" -d "$TARGET" \
  --no-owner --no-privileges --exit-on-error "$FILE"
COUNT="$(psql_db "$TARGET" -tAc "select count(*) from pg_class c join pg_namespace n on n.oid=c.relnamespace where n.nspname='public' and c.relkind='r'")"
[[ "$COUNT" == "30" ]] || die "Restauracion incompleta: $COUNT tablas"
ok "Restauracion verificada en '$TARGET' (30 tablas)"
