# Evidencia — ADO-FINAL

Evidencia **generada ejecutando** los comandos, no redactada a mano. Se regenera con:

```bash
./scripts/capture-evidence.sh --load-log /tmp/carga.log   # Linux
pwsh -File scripts\windows\ado.ps1 evidence -LoadLog C:\ruta\carga.log   # Windows
```

## Carpetas

| Carpeta | Contenido |
|---|---|
| `2026-12-11/` | Captura del entorno local: carga, verificación e integridad, pruebas y persistencia |
| `local/` | Logs de la última ejecución de `tests/run_tests.sh` (ignorada por Git) |
| `carga_ado_final.log` | Log de carga original del repositorio |
| `run_tests_full.log` | Log de pruebas original del repositorio |

## Qué demuestra cada archivo (carpeta `2026-12-11/`)

| Archivo | Demuestra |
|---|---|
| `resumen.md` | Resumen legible con los números medidos y el commit documentado |
| `carga_ado_final.log` | Salida real de `cargar_ado.sql` (9,393 líneas): esquema, 30 poblaciones y verificación |
| `verificacion.log` | 53 reglas cruzadas de `99_verificacion.sql`, con 0 violaciones |
| `run_tests.log` | Salida completa de `tests/run_tests.sh`: 3 suites SQL + 23 casos HTTP + concurrencia |
| `test_report.json` | Resultado máquina-legible de los 23 casos (módulo, esperado, obtenido, ms, estado) |
| `sql_01_e2e_operativo.log` | Suite E2E operativa |
| `sql_02_e2e_transaccional.log` | Flujos transaccionales con `SAVEPOINT` y `ROLLBACK` |
| `sql_03_pruebas_negativas.log` | Restricciones y errores esperados |
| `http_tests.log` | Resumen de pruebas HTTP en la API efímera (`:8091`) |
| `healthcheck.txt` | 7 comprobaciones del entorno (contenedor, conexión, 30 tablas, `btree_gist`, zona horaria, 0 triggers, migraciones) |
| `estado_base.txt` | Contenedor y tablas principales |
| `conteos.csv` | Filas y bytes por tabla |
| `persistencia.txt` | Conteos antes/después de `docker restart` |

## Cómo leer los resultados

- En `run_tests.log`, la línea final `BATERÍA COMPLETA APROBADA` indica éxito global.
- En `test_report.json`, `resumen.tasa` debe ser `100%` y `resumen.fail` debe ser `0`.
- En `verificacion.log`, cada fila muestra `0` en la columna de violaciones.

## Reglas

1. La evidencia no se edita: se regenera.
2. No contiene contraseñas ni datos personales reales (datos sintéticos).
3. No se ejecuta sobre la base de producción: las pruebas usan `ado_final_test`.
4. Cada captura indica el commit documentado en `resumen.md`.

## Verificación rápida

```bash
grep -c "✅" evidencia/2026-12-11/run_tests.log      # 23
grep "BATERÍA COMPLETA APROBADA" evidencia/2026-12-11/run_tests.log
grep '"fail": 0' evidencia/2026-12-11/test_report.json
grep "reglas OK" evidencia/2026-12-11/verificacion.log
```
