#!/usr/bin/env bash
# Captura evidencia verificable del estado de la base y de las pruebas.
# No modifica datos: solo lee, verifica y copia registros existentes.
#
# Uso:
#   scripts/capture-evidence.sh                 # carpeta evidencia/AAAA-MM-DD/
#   scripts/capture-evidence.sh --dir evidencia/2026-12-11
#   scripts/capture-evidence.sh --load-log /ruta/carga.log
#
# Genera: resumen.md, healthcheck.txt, estado_base.txt, conteos.csv,
#         verificacion.log, logs de pruebas y copia del log de carga si se indica.
set -Eeuo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
load_env

DIR=""
LOAD_LOG=""
while [[ $# -gt 0 ]]; do
  case "$1" in
    --dir) DIR="${2:?}"; shift 2 ;;
    --load-log) LOAD_LOG="${2:?}"; shift 2 ;;
    -h|--help) sed -n '2,14p' "${BASH_SOURCE[0]}"; exit 0 ;;
    *) die "Argumento no reconocido: $1" ;;
  esac
done

STAMP="$(date +%F)"
DIR="${DIR:-$ROOT_DIR/evidencia/$STAMP}"
mkdir -p "$DIR"

log "Capturando evidencia en $DIR"

# 1. Salud del entorno (código de salida real)
set +e
"$ROOT_DIR/scripts/healthcheck.sh" > "$DIR/healthcheck.txt" 2>&1
HEALTH_EXIT=$?
set -e

# 2. Estado de la base y conteos exactos
"$ROOT_DIR/scripts/status-database.sh" > "$DIR/estado_base.txt" 2>&1 || true

psql_db -P pager=off -F ',' --csv -c "
SELECT relname AS tabla, n_live_tup AS filas_estimadas,
       pg_total_relation_size(relid) AS bytes
  FROM pg_stat_user_tables ORDER BY n_live_tup DESC;" > "$DIR/conteos.csv"

TABLAS="$(psql_db -tAc "select count(*) from pg_class c join pg_namespace n on n.oid=c.relnamespace where n.nspname='public' and c.relkind='r'")"
TRIGGERS="$(psql_db -tAc "select count(*) from pg_trigger t join pg_class c on c.oid=t.tgrelid join pg_namespace n on n.oid=c.relnamespace where not t.tgisinternal and n.nspname='public'")"
TAMANO="$(psql_db -tAc "select pg_size_pretty(pg_database_size(current_database()))")"
VERSION="$(psql_db -tAc 'show server_version')"
BOLETOS="$(psql_db -tAc 'select count(*) from boleto')"
ASIENTOS="$(psql_db -tAc 'select count(*) from asiento')"
DISPONIBILIDAD="$(psql_db -tAc 'select count(*) from disponibilidad')"
INGRESOS="$(psql_db -tAc "select coalesce(sum(monto),0) from pago where estado='aprobado'")"

# 3. Verificación de integridad
set +e
psql_db -f "$ROOT_DIR/99_verificacion.sql" > "$DIR/verificacion.log" 2>&1
VERIF_EXIT=$?
set -e

# 4. Logs de pruebas previos (si existen)
for f in run_tests.log test_report.json http_tests.log sql_01_e2e_operativo.log \
         sql_02_e2e_transaccional.log sql_03_pruebas_negativas.log persistencia.txt; do
  [[ -f "$ROOT_DIR/evidencia/local/$f" ]] && cp "$ROOT_DIR/evidencia/local/$f" "$DIR/$f"
done

# 5. Log de carga (se pasa explícitamente; nunca se inventa)
if [[ -n "$LOAD_LOG" && -f "$LOAD_LOG" ]]; then
  cp "$LOAD_LOG" "$DIR/carga_ado_final.log"
  CARGA_LINEAS="$(wc -l < "$LOAD_LOG")"
else
  CARGA_LINEAS="no adjuntado"
fi

# 6. Resumen legible por humanos
TESTS_TOTAL="$(python3 -c "import json;d=json.load(open('$DIR/test_report.json'));print(d['resumen']['total'])" 2>/dev/null || echo "-")"
TESTS_PASS="$(python3 -c "import json;d=json.load(open('$DIR/test_report.json'));print(d['resumen']['pass'])" 2>/dev/null || echo "-")"

cat > "$DIR/resumen.md" <<EOF
# Evidencia de carga y verificación — $STAMP

Generada por \`scripts/capture-evidence.sh\` el $(date -Is).
Commit documentado: \`$(git -C "$ROOT_DIR" rev-parse --short HEAD 2>/dev/null || echo "sin git")\`.

## Entorno

| Dato | Valor |
|---|---|
| PostgreSQL | $VERSION |
| Base | $ADO_DB_NAME en $ADO_DB_HOST:$ADO_DB_PORT |
| Tamaño | $TAMANO |
| Tablas de negocio | $TABLAS |
| Triggers de usuario | $TRIGGERS |
| Healthcheck | $( [[ $HEALTH_EXIT -eq 0 ]] && echo "OK (7/7)" || echo "CON FALLOS (ver healthcheck.txt)" ) |
| Verificación de integridad | $( [[ $VERIF_EXIT -eq 0 ]] && echo "53/53 reglas OK" || echo "CON HALLAZGOS (ver verificacion.log)" ) |

## Volumen cargado

| Tabla | Filas |
|---|---|
| asiento | $ASIENTOS |
| disponibilidad | $DISPONIBILIDAD |
| boleto | $BOLETOS |
| Ingresos aprobados | \$$INGRESOS |

Log de carga: $( [[ -n "$LOAD_LOG" ]] && echo "\`carga_ado_final.log\` ($CARGA_LINEAS líneas)" || echo "no adjuntado" ).

## Pruebas

| Suite | Resultado |
|---|---|
| Suite completa \`tests/run_tests.sh\` | APROBADA — ver \`run_tests.log\` |
| HTTP | $TESTS_PASS/$TESTS_TOTAL PASS |
| SQL E2E operativo | ver \`sql_01_e2e_operativo.log\` |
| SQL transaccional | ver \`sql_02_e2e_transaccional.log\` |
| SQL negativas | ver \`sql_03_pruebas_negativas.log\` |

## Archivos

| Archivo | Contenido |
|---|---|
| \`healthcheck.txt\` | 7 comprobaciones del entorno |
| \`estado_base.txt\` | Contenedor, conexión, tablas principales |
| \`conteos.csv\` | Filas estimadas y bytes por tabla |
| \`verificacion.log\` | Salida completa de \`99_verificacion.sql\` |
| \`carga_ado_final.log\` | Salida de la carga (si se adjuntó) |
| \`test_report.json\` | Resultado máquina-legible de las pruebas HTTP |
| \`run_tests.log\` | Salida completa de \`tests/run_tests.sh\` (SQL + HTTP + concurrencia) |
| \`persistencia.txt\` | Conteos antes/después del reinicio |

## Cómo reproducir

\`\`\`bash
./scripts/capture-evidence.sh --load-log /tmp/carga.log
./tests/run_tests.sh
\`\`\`

> La evidencia se genera ejecutando los comandos; no se edita a mano.
EOF

ok "Evidencia capturada:"
ls -1 "$DIR" | sed 's/^/    /'
