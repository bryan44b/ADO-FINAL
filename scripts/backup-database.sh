#!/usr/bin/env bash
# Respaldo comprimido con pg_dump -Fc y verificacion de integridad del archivo.
set -Eeuo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
load_env
mkdir -p "$ROOT_DIR/backups"
STAMP="$(date +%Y%m%d_%H%M%S)"
OUT="$ROOT_DIR/backups/${ADO_DB_NAME}_${STAMP}.dump"
log "Respaldando $ADO_DB_NAME -> $OUT"
pg_dump -h "$ADO_DB_HOST" -p "$ADO_DB_PORT" -U "$ADO_DB_USER" -d "$ADO_DB_NAME" \
  --format=custom --compress=9 --no-owner --no-privileges --file "$OUT"
pg_restore --list "$OUT" >/dev/null || die "El respaldo no es legible"
ok "Respaldo verificado: $(du -h "$OUT" | cut -f1)"
echo "RETENCION_DIAS=${RETENCION_DIAS:-14}"
find "$ROOT_DIR/backups" -name '*.dump' -mtime +"${RETENCION_DIAS:-14}" -print -delete | sed 's/^/eliminado: /' || true
