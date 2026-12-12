#!/usr/bin/env bash
# Crea ado_final_test si falta. No toca bases existentes.
set -Eeuo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
load_env
exists="$(psql_db postgres -tAc "select 1 from pg_database where datname='$ADO_DB_TEST_NAME'")"
if [[ "$exists" == "1" ]]; then ok "Base $ADO_DB_TEST_NAME ya existe"; else
  psql_db postgres -c "CREATE DATABASE \"$ADO_DB_TEST_NAME\" OWNER \"$ADO_DB_USER\";"
  ok "Base $ADO_DB_TEST_NAME creada"
fi
