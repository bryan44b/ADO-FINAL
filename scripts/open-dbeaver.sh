#!/usr/bin/env bash
# Abre DBeaver con un proyecto preconfigurado para ADO-FINAL.
set -Eeuo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
load_env
require_cmd dbeaver
CFG="$ROOT_DIR/dbeaver"
mkdir -p "$CFG"
cat > "$CFG/README_CONEXION.md" <<EOF
# Conexion DBeaver — ADO-FINAL LOCAL
Host: $ADO_DB_HOST
Puerto: $ADO_DB_PORT
Base: $ADO_DB_NAME
Usuario: $ADO_DB_USER
Password: definida en $ADO_ENV_FILE (no se versiona)
EOF
log "Abriendo DBeaver con las conexiones ADO-FINAL LOCAL y ADO-FINAL READONLY"
exec dbeaver -name "ADO-FINAL" "$@"
