#!/usr/bin/env bash
# Rota las contraseñas de los roles locales de ADO-FINAL.
#
# Uso:
#   scripts/rotate-credentials.sh                 # rota ado_admin y ado_readonly
#   scripts/rotate-credentials.sh --only readonly # solo el rol de lectura
#   scripts/rotate-credentials.sh --only admin    # solo el administrador
#   scripts/rotate-credentials.sh --restart-api   # además reinicia la API de desarrollo
#
# Efectos:
#   1. ALTER ROLE con contraseñas nuevas de 32 caracteres alfanuméricos.
#   2. Actualiza ~/.config/ado/ado.env (600) y backend/.env si existe.
#   3. Verifica la conexión con las credenciales nuevas.
#
# No imprime secretos. No toca datos ni el esquema.
set -Eeuo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
load_env

ONLY="all"
RESTART_API=0
for arg in "$@"; do
  case "$arg" in
    --only) shift || true ;;
    admin|readonly) ONLY="$arg" ;;
    --restart-api) RESTART_API=1 ;;
    -h|--help) sed -n '2,18p' "${BASH_SOURCE[0]}"; exit 0 ;;
    *) die "Argumento no reconocido: $arg" ;;
  esac
done

require_cmd psql
require_cmd openssl

gen_pw() { openssl rand -base64 48 | tr -dc 'A-Za-z0-9' | head -c 32; }

NEW_ADMIN=""
NEW_RO=""
[[ "$ONLY" == "all" || "$ONLY" == "admin" ]] && NEW_ADMIN="$(gen_pw)"
[[ "$ONLY" == "all" || "$ONLY" == "readonly" ]] && NEW_RO="$(gen_pw)"

log "Rotando contraseñas ($ONLY)"

SQL=""
[[ -n "$NEW_ADMIN" ]] && SQL+="ALTER ROLE ado_admin PASSWORD '$NEW_ADMIN';"$'\n'
[[ -n "$NEW_RO" ]] && SQL+="ALTER ROLE ado_readonly PASSWORD '$NEW_RO';"$'\n'

# Se usa la contraseña actual (cargada por load_env) para autenticar el cambio.
printf '%s' "$SQL" | psql_db -q -v ON_ERROR_STOP=1 -f - >/dev/null
ok "Roles actualizados en PostgreSQL"

# Actualiza el archivo de entorno de forma atómica, conservando permisos 600.
update_env_file() {
  local file="$1" tmp
  tmp="$(mktemp)"
  cp -p "$file" "$tmp"
  if [[ -n "$NEW_ADMIN" ]]; then
    if grep -q '^POSTGRES_PASSWORD=' "$tmp"; then
      sed -i "s|^POSTGRES_PASSWORD=.*|POSTGRES_PASSWORD=${NEW_ADMIN}|" "$tmp"
    else
      printf 'POSTGRES_PASSWORD=%s\n' "$NEW_ADMIN" >> "$tmp"
    fi
  fi
  if [[ -n "$NEW_RO" ]]; then
    if grep -q '^ADO_READONLY_PASSWORD=' "$tmp"; then
      sed -i "s|^ADO_READONLY_PASSWORD=.*|ADO_READONLY_PASSWORD=${NEW_RO}|" "$tmp"
    else
      printf 'ADO_READONLY_PASSWORD=%s\n' "$NEW_RO" >> "$tmp"
    fi
  fi
  chmod 600 "$tmp"
  mv "$tmp" "$file"
}

update_env_file "$ADO_ENV_FILE"
ok "Actualizado $ADO_ENV_FILE"

if [[ -f "$ROOT_DIR/backend/.env" && -n "$NEW_ADMIN" ]]; then
  sed -i "s|^PGPASSWORD=.*|PGPASSWORD=${NEW_ADMIN}|" "$ROOT_DIR/backend/.env"
  chmod 600 "$ROOT_DIR/backend/.env"
  ok "Actualizado backend/.env"
fi

# Verificación con las credenciales nuevas (sin exponerlas).
check_login() {
  local user="$1" pw="$2" expected="$3"
  local got
  got="$(PGPASSWORD="$pw" psql -X -tA -h "$ADO_DB_HOST" -p "$ADO_DB_PORT" -U "$user" -d "$ADO_DB_NAME" -c 'select 1' 2>/dev/null || echo error)"
  [[ "$got" == "1" ]] && ok "login $user verificado" || die "login $user falló tras la rotación (¿$expected?)"
}

[[ -n "$NEW_ADMIN" ]] && check_login ado_admin "$NEW_ADMIN" "conexión"
[[ -n "$NEW_RO" ]] && check_login ado_readonly "$NEW_RO" "rol de lectura"

if [[ $RESTART_API -eq 1 ]]; then
  # Preferimos un servicio gestionado; si no existe, detenemos la API de desarrollo
  # y pedimos reiniciarla, en lugar de lanzar procesos duraderos desde este script.
  if systemctl --user list-unit-files ado-api.service >/dev/null 2>&1 \
     && systemctl --user is-enabled ado-api.service >/dev/null 2>&1; then
    log "Reiniciando ado-api.service"
    systemctl --user restart ado-api.service
  else
    PIDS="$(pgrep -f "tsx .*src/server\.ts" || true)"
    if [[ -n "$PIDS" ]]; then
      # shellcheck disable=SC2086
      kill $PIDS 2>/dev/null || true
      warn "API de desarrollo detenida. Reiníciala con: cd backend && npm run dev"
    else
      warn "No hay API de desarrollo corriendo"
    fi
  fi
else
  warn "Si la API o DBeaver están abiertos, reinícialos para tomar la contraseña nueva"
fi

echo
echo
ok "Rotación completada. Consulta las nuevas con:"
echo "    grep -E 'POSTGRES_PASSWORD|ADO_READONLY_PASSWORD' $ADO_ENV_FILE"
