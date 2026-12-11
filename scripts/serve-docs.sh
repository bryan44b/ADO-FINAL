#!/usr/bin/env bash
# Portal de documentación local (MkDocs Material) en http://127.0.0.1:8095
set -Eeuo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

if [[ ! -x "$ROOT_DIR/.venv-docs/bin/mkdocs" ]]; then
  log "Creando entorno de documentación"
  uv venv "$ROOT_DIR/.venv-docs" --python 3.13 >/dev/null
  uv pip install --python "$ROOT_DIR/.venv-docs/bin/python" mkdocs-material >/dev/null
fi

mkdir -p "$ROOT_DIR/evidencia/local"
log "Portal en http://127.0.0.1:8095 (Ctrl+C para detener)"
cd "$ROOT_DIR"
exec .venv-docs/bin/mkdocs serve -a 127.0.0.1:8095
