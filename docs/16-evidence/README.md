# Evidencia de carga y pruebas

La evidencia se genera ejecutando los comandos y se guarda en la carpeta `evidencia/` del
repositorio (no en `docs/`, porque son artefactos de ejecución). Índice y reglas:
`evidencia/README.md`.

## Captura del 2026-12-11

| Comprobación | Resultado | Archivo |
|---|---|---|
| Carga completa (esquema + 30 poblaciones + verificación) | 9,393 líneas, exit 0 | `evidencia/2026-12-11/carga_ado_final.log` |
| Integridad entre tablas | 53/53 reglas, 0 violaciones | `verificacion.log` |
| Suites SQL (E2E, transaccional, negativas) | 3/3 APROBADAS | `run_tests.log` |
| Pruebas HTTP | 23/23 PASS | `test_report.json` |
| Concurrencia (mismo asiento, dos compradores) | 1×201 + 1×409 | `test_report.json` (TC-023) |
| Healthcheck del entorno | 7/7 OK | `healthcheck.txt` |
| Persistencia tras reinicio | conteos idénticos | `persistencia.txt` |
| Respaldo / restauración | 36 MB / 30 tablas | documentado en `BACKUP_RECOVERY.md` |

## Regenerar

```bash
./scripts/capture-evidence.sh --load-log /tmp/carga.log      # Linux
pwsh -File scripts\windows\ado.ps1 evidence -LoadLog C:\ruta\carga.log   # Windows
```

Cada captura crea `evidencia/AAAA-MM-DD/` con `resumen.md` (commit documentado, métricas y
lista de archivos) y los logs crudos.

## Cómo leerla

- `resumen.md` es el punto de entrada: números medidos y commit.
- `run_tests.log` termina con `BATERÍA COMPLETA APROBADA` si todo pasó.
- `test_report.json` es la versión máquina-legible (ideal para CI).
- `verificacion.log` lista las 53 reglas con su conteo de violaciones.

> La evidencia no se edita a mano y no contiene credenciales ni datos personales reales.
