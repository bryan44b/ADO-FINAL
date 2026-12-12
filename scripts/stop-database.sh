#!/usr/bin/env bash
# Detiene el contenedor SIN borrar datos (el volumen ado_pgdata se conserva).
set -Eeuo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
compose stop
ok "Contenedor detenido. Los datos permanecen en el volumen ado_pgdata."
