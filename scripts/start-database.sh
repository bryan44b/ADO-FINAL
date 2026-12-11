#!/usr/bin/env bash
set -Eeuo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
load_env
compose up -d
wait_healthy
ok "PostgreSQL arriba en ${ADO_DB_HOST}:${ADO_DB_PORT}"
