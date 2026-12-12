#!/usr/bin/env bash
# Instala y habilita los servicios de usuario systemd para la API y el portal de docs.
set -Eeuo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

UNIT_DIR="$HOME/.config/systemd/user"
mkdir -p "$UNIT_DIR"

if [[ ! -f "$ROOT_DIR/backend/dist/server.js" ]]; then
  log "Compilando backend (npm run build)"
  ( cd "$ROOT_DIR/backend" && npm run build >/dev/null )
fi
if [[ ! -x "$ROOT_DIR/.venv-docs/bin/mkdocs" ]]; then
  log "Preparando entorno de documentación"
  uv venv "$ROOT_DIR/.venv-docs" --python 3.13 >/dev/null
  uv pip install --python "$ROOT_DIR/.venv-docs/bin/python" mkdocs-material >/dev/null
fi

for unit in ado-api ado-docs; do
  sed "s|__ROOT__|$ROOT_DIR|g" "$ROOT_DIR/scripts/systemd/$unit.service" > "$UNIT_DIR/$unit.service"
  ok "instalado $UNIT_DIR/$unit.service"
done

systemctl --user daemon-reload
systemctl --user enable ado-api.service ado-docs.service >/dev/null
systemctl --user restart ado-api.service ado-docs.service
ok "servicios habilitados: arrancan al iniciar sesión"

for _ in $(seq 1 20); do
  curl -sf -m 2 "http://127.0.0.1:${PORT:-8090}/api/health" >/dev/null 2>&1 \
    && curl -sf -m 2 "http://127.0.0.1:8095/" >/dev/null 2>&1 && break
  sleep 1
done
./scripts/status-all.sh || true
