# Evidencia de carga y verificación — 2026-12-11

Generada por `scripts/capture-evidence.sh` el 2026-12-11T05:52:28-06:00.
Commit documentado: `eb9bd33`.

## Entorno

| Dato | Valor |
|---|---|
| PostgreSQL | 18.7 (Debian 18.7-1.pgdg13+5) |
| Base | ado_final en 127.0.0.1:5435 |
| Tamaño | 859 MB |
| Tablas de negocio | 30 |
| Triggers de usuario | 0 |
| Healthcheck | OK (7/7) |
| Verificación de integridad | 53/53 reglas OK |

## Volumen cargado

| Tabla | Filas |
|---|---|
| asiento | 3618441 |
| disponibilidad | 3969413 |
| boleto | 4181 |
| Ingresos aprobados | $3540275.01 |

Log de carga: `carga_ado_final.log` (9393 líneas).

## Pruebas

| Suite | Resultado |
|---|---|
| Suite completa `tests/run_tests.sh` | APROBADA — ver `run_tests.log` |
| HTTP | 23/23 PASS |
| SQL E2E operativo | ver `sql_01_e2e_operativo.log` |
| SQL transaccional | ver `sql_02_e2e_transaccional.log` |
| SQL negativas | ver `sql_03_pruebas_negativas.log` |

## Archivos

| Archivo | Contenido |
|---|---|
| `healthcheck.txt` | 7 comprobaciones del entorno |
| `estado_base.txt` | Contenedor, conexión, tablas principales |
| `conteos.csv` | Filas estimadas y bytes por tabla |
| `verificacion.log` | Salida completa de `99_verificacion.sql` |
| `carga_ado_final.log` | Salida de la carga (si se adjuntó) |
| `test_report.json` | Resultado máquina-legible de las pruebas HTTP |
| `run_tests.log` | Salida completa de `tests/run_tests.sh` (SQL + HTTP + concurrencia) |
| `persistencia.txt` | Conteos antes/después del reinicio |

## Cómo reproducir

```bash
./scripts/capture-evidence.sh --load-log /tmp/carga.log
./tests/run_tests.sh
```

> La evidencia se genera ejecutando los comandos; no se edita a mano.
