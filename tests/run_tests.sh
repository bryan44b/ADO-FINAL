#!/usr/bin/env bash
# Batería completa de pruebas sobre una base AISLADA (ado_final_test).
# Las pruebas SQL envuelven todo en BEGIN/ROLLBACK; las HTTP corren contra una
# API efímera en el puerto 8091 apuntando a ado_final_test.
set -Eeuo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/../scripts/lib.sh"
load_env

TEST_DB="$ADO_DB_TEST_NAME"
API_PORT="${ADO_TEST_API_PORT:-8091}"
LOG="$ROOT_DIR/evidencia/local"
mkdir -p "$LOG"
FAILED=0

log "1/5 Clonando esquema y datos a '$TEST_DB' (TEMPLATE $ADO_DB_NAME)"
# La API de desarrollo mantiene conexiones al template: se cierran solo en local.
psql_db postgres -q -c "SELECT pg_terminate_backend(pid) FROM pg_stat_activity WHERE datname='$ADO_DB_NAME' AND pid <> pg_backend_pid();" >/dev/null
psql_db postgres -q -c "DROP DATABASE IF EXISTS \"$TEST_DB\";"
psql_db postgres -q -c "CREATE DATABASE \"$TEST_DB\" TEMPLATE \"$ADO_DB_NAME\" OWNER \"$ADO_DB_USER\";"
ok "Base de pruebas recreada"

log "2/5 Verificación de integridad (99_verificacion.sql)"
if psql_db "$TEST_DB" -q -f "$ROOT_DIR/99_verificacion.sql" > "$LOG/verificacion.log" 2>&1; then
  ok "53 reglas de integridad OK"
else
  warn "Verificación con hallazgos (ver $LOG/verificacion.log)"; FAILED=1
fi

log "3/5 Suites SQL E2E, transaccional y negativa"
for f in "$ROOT_DIR"/tests/0*.sql; do
  name="$(basename "$f" .sql)"
  if psql_db "$TEST_DB" -q -f "$f" > "$LOG/sql_${name}.log" 2>&1; then
    ok "SQL $name"
  else
    warn "SQL $name FALLÓ (ver $LOG/sql_${name}.log)"; FAILED=1
  fi
done

log "4/5 API efímera en 127.0.0.1:$API_PORT sobre '$TEST_DB'"
# Libera el puerto de pruebas si quedó un proceso de una corrida anterior.
if command -v fuser >/dev/null 2>&1; then fuser -k "${API_PORT}/tcp" >/dev/null 2>&1 || true; fi
pushd "$ROOT_DIR/backend" >/dev/null
PGDATABASE="$TEST_DB" PORT="$API_PORT" ADO_RESERVA_MIN=15 \
  setsid npx tsx src/server.ts > "$LOG/api_test.log" 2>&1 < /dev/null &
API_PID=$!
popd >/dev/null
trap 'kill $API_PID 2>/dev/null || true' EXIT
for _ in $(seq 1 40); do
  curl -sf "http://127.0.0.1:$API_PORT/api/health" >/dev/null 2>&1 && break
  sleep 1
done
curl -sf "http://127.0.0.1:$API_PORT/api/health" >/dev/null || die "La API de pruebas no arrancó (ver $LOG/api_test.log)"

log "5/5 Pruebas HTTP positivas, negativas y de concurrencia"
if node "$ROOT_DIR/tests/api/run.mjs" "http://127.0.0.1:$API_PORT" 2>&1 | tee "$LOG/http_tests.log"; then
  ok "Pruebas HTTP aprobadas"
else
  warn "Pruebas HTTP con fallos (ver $LOG/http_tests.log)"; FAILED=1
fi

kill $API_PID 2>/dev/null || true
trap - EXIT

echo
if [[ $FAILED -eq 0 ]]; then
  ok "BATERÍA COMPLETA APROBADA"
else
  warn "BATERÍA CON FALLOS — revisa $LOG"
fi
exit $FAILED
