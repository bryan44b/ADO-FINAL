#!/usr/bin/env bash
# Estado consolidado: PostgreSQL, API, consola, portal y servicios systemd.
# Código de salida 1 si algo está caído.
set -Eeuo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
load_env

PORT="${PORT:-8090}"
API_URL="http://127.0.0.1:${PORT}"
DOCS_URL="http://127.0.0.1:8095"
FAIL=0

printf '\nADO-FINAL · estado del entorno\n%s\n' "────────────────────────────────────────────"

# --- PostgreSQL ---
HEALTH="$(docker inspect -f '{{.State.Health.Status}}' ado-postgres 2>/dev/null || echo missing)"
if [[ "$HEALTH" == "healthy" ]]; then
  printf '  %-12s %s\n' "PostgreSQL" "healthy · ${ADO_DB_HOST}:${ADO_DB_PORT}/${ADO_DB_NAME}"
else
  printf '  %-12s %s\n' "PostgreSQL" "CAÍDO ($HEALTH)"; FAIL=1
fi

if [[ "$HEALTH" == "healthy" ]]; then
  TABLAS="$(psql_db -tAc "select count(*) from pg_class c join pg_namespace n on n.oid=c.relnamespace where n.nspname='public' and c.relkind='r'" 2>/dev/null || echo 0)"
  BOLETOS="$(psql_db -tAc 'select count(*) from boleto' 2>/dev/null || echo '?')"
  if [[ "$TABLAS" == "30" ]]; then
    printf '  %-12s %s\n' "Esquema" "30 tablas · ${BOLETOS} boletos"
  else
    printf '  %-12s %s\n' "Esquema" "inesperado ($TABLAS tablas)"; FAIL=1
  fi
fi

# --- API ---
API_CODE="$(curl -s -m 3 -o /tmp/ado_status_api.json -w '%{http_code}' "$API_URL/api/health" 2>/dev/null || true)"
[[ -z "$API_CODE" ]] && API_CODE=000
if [[ "$API_CODE" == "200" ]]; then
  PGVER="$(python3 -c "import json;print(json.load(open('/tmp/ado_status_api.json')).get('postgres',''))" 2>/dev/null || echo '')"
  printf '  %-12s %s\n' "API" "200 · $API_URL/api/health · PostgreSQL $PGVER"
else
  printf '  %-12s %s\n' "API" "CAÍDA (HTTP $API_CODE)"; FAIL=1
fi

APP_CODE="$(curl -s -m 3 -o /dev/null -w '%{http_code}' "$API_URL/app/" 2>/dev/null || true)"
[[ -z "$APP_CODE" ]] && APP_CODE=000
if [[ "$APP_CODE" == "200" ]]; then
  printf '  %-12s %s\n' "Consola" "200 · $API_URL/app/"
else
  printf '  %-12s %s\n' "Consola" "CAÍDA (HTTP $APP_CODE)"; FAIL=1
fi

# --- Portal de documentación ---
DOCS_CODE="$(curl -s -m 3 -o /dev/null -w '%{http_code}' "$DOCS_URL/" 2>/dev/null || true)"
[[ -z "$DOCS_CODE" ]] && DOCS_CODE=000
if [[ "$DOCS_CODE" == "200" ]]; then
  printf '  %-12s %s\n' "Portal" "200 · $DOCS_URL/"
else
  printf '  %-12s %s\n' "Portal" "CAÍDO (HTTP $DOCS_CODE)"; FAIL=1
fi

# --- Servicios systemd (si están instalados) ---
if systemctl --user list-unit-files ado-api.service >/dev/null 2>&1 \
   && systemctl --user is-enabled ado-api.service >/dev/null 2>&1; then
  for unit in ado-api ado-docs; do
    state="$(systemctl --user is-active "$unit.service" 2>/dev/null || true)"
    if [[ "$state" == "active" ]]; then
      printf '  %-12s %s\n' "systemd" "$unit.service: active"
    else
      printf '  %-12s %s\n' "systemd" "$unit.service: $state"; FAIL=1
    fi
  done
else
  printf '  %-12s %s\n' "systemd" "servicios no instalados (modo manual)"
fi

# --- Puertos ---
echo
ss -ltn 2>/dev/null | awk 'NR==1 || /:5435|:8090|:8095/' | sed 's/^/  /'

echo
if [[ $FAIL -eq 0 ]]; then
  ok "Todo operativo"
else
  warn "Hay componentes caídos. Arráncalos con: ./scripts/start-all.sh"
fi
exit $FAIL
