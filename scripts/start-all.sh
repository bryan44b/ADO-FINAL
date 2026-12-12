#!/usr/bin/env bash
# Levanta todo el entorno local: PostgreSQL, API + consola y portal de documentación.
# Idempotente: si algo ya está arriba, no lo duplica.
set -Eeuo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
load_env

API_URL="http://127.0.0.1:${PORT:-8090}"
DOCS_URL="http://127.0.0.1:8095"

log "1/3 PostgreSQL 18 (Docker)"
compose up -d
wait_healthy

log "2/3 API + consola"
if systemctl --user is-enabled ado-api.service >/dev/null 2>&1; then
  systemctl --user start ado-api.service
  ok "ado-api.service iniciado (systemd)"
else
  if curl -sf -m 2 "$API_URL/api/health" >/dev/null 2>&1; then
    ok "API ya estaba respondiendo"
  else
    ( cd "$ROOT_DIR/backend" && setsid nohup npx tsx src/server.ts > /tmp/ado_api.log 2>&1 < /dev/null & )
    ok "API iniciada manualmente (log: /tmp/ado_api.log)"
  fi
fi

log "3/3 Portal de documentación"
if systemctl --user is-enabled ado-docs.service >/dev/null 2>&1; then
  systemctl --user start ado-docs.service
  ok "ado-docs.service iniciado (systemd)"
else
  if curl -sf -m 2 "$DOCS_URL" >/dev/null 2>&1; then
    ok "Portal ya estaba respondiendo"
  else
    ( setsid nohup "$ROOT_DIR/scripts/serve-docs.sh" > /tmp/ado_docs.log 2>&1 < /dev/null & )
    ok "Portal iniciado manualmente (log: /tmp/ado_docs.log)"
  fi
fi

log "Esperando respuestas HTTP"
API_CODE="000"; DOCS_CODE="000"
for _ in $(seq 1 30); do
  API_CODE="$(curl -s -m 2 -o /dev/null -w '%{http_code}' "$API_URL/api/health" || true)"
  DOCS_CODE="$(curl -s -m 2 -o /dev/null -w '%{http_code}' "$DOCS_URL/" || true)"
  [[ "$API_CODE" == "200" && "$DOCS_CODE" == "200" ]] && break
  sleep 1
done

echo
[[ "$API_CODE" == "200" ]] && ok "API        $API_URL/app/" || warn "API sin respuesta ($API_CODE)"
[[ "$DOCS_CODE" == "200" ]] && ok "Portal     $DOCS_URL/" || warn "Portal sin respuesta ($DOCS_CODE)"
ok "Base de datos  ${ADO_DB_HOST}:${ADO_DB_PORT}/${ADO_DB_NAME}"
[[ "$API_CODE" == "200" && "$DOCS_CODE" == "200" ]] || die "Algo no arrancó; revisa scripts/status-all.sh"
