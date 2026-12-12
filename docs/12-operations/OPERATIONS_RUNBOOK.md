# Runbook operativo — ADO-FINAL

## 1. Ciclo de vida

| Objetivo | Comando | Validación |
|---|---|---|
| Iniciar | `./scripts/start-database.sh` | `health=healthy` |
| Detener (conserva datos) | `./scripts/stop-database.sh` | `docker compose ps` vacío |
| Reiniciar | `docker restart ado-postgres` | `docker inspect -f '{{.State.Health.Status}}'` |
| Estado | `./scripts/status-database.sh` | 30 tablas |
| Salud completa | `./scripts/healthcheck.sh` | 6 comprobaciones |

## 1b. Todo el entorno de una vez

| Objetivo | Comando |
|---|---|
| Arrancar base + API + portal | `./scripts/start-all.sh` |
| Estado consolidado | `./scripts/status-all.sh` (exit 1 si algo está caído) |
| Instalar arranque automático | `./scripts/install-services.sh` |
| Logs de la API | `journalctl --user -u ado-api -f` |

## 2. Diagnóstico de conexiones

```sql
SELECT pid, usename, application_name, state,
       now() - query_start AS duracion, left(query, 100) AS consulta
FROM pg_stat_activity
WHERE datname = current_database() ORDER BY query_start;
```

| Síntoma | Consulta |
|---|---|
| Conexiones colgadas | `state = 'idle in transaction'` |
| Bloqueos | `SELECT pid, pg_blocking_pids(pid) FROM pg_stat_activity WHERE cardinality(pg_blocking_pids(pid)) > 0;` |
| Consulta lenta | `now() - query_start > interval '30 seconds'` |
| Límite alcanzado | `SELECT count(*) FROM pg_stat_activity;` vs `max_connections=100` |

## 3. Bloqueos

```sql
-- Quién bloquea a quién
SELECT blocked.pid AS bloqueado, blocking.pid AS bloqueante,
       left(blocked.query, 80) AS consulta
FROM pg_stat_activity blocked
JOIN pg_stat_activity blocking ON blocking.pid = ANY(pg_blocking_pids(blocked.pid));

-- Cancelar (no destructivo)
SELECT pg_cancel_backend(<pid>);
-- Terminar (cierra la sesión y hace rollback)
SELECT pg_terminate_backend(<pid>);
```

`GET /api/admin/actividad` expone lo mismo desde la API.

## 4. Espacio y memoria

```bash
docker system df
docker exec ado-postgres df -h /var/lib/postgresql
psql -d ado_final -c "SELECT pg_size_pretty(pg_database_size('ado_final'));"
```

## 5. Estadísticas

```sql
ANALYZE;                          -- tras cargas masivas
VACUUM (ANALYZE) asiento;
SELECT relname, last_analyze, last_autoanalyze FROM pg_stat_user_tables ORDER BY relname;
```

## 6. Verificación de integridad

```bash
./scripts/verify-database.sh        # 53 reglas
./tests/run_tests.sh                # suites completas en base aislada
```

## 7. Secuencias

```sql
SELECT last_value, is_called FROM ado_boleto_seq;
SELECT setval('ado_boleto_seq', (SELECT max(right(boleto_id,7)::bigint) FROM boleto) + 1, false);
```

## 8. Errores frecuentes de restricciones

| SQLSTATE | Significado | Acción |
|---|---|---|
| `23505` | Duplicado | Revisar clave única; usar idempotencia |
| `23503` | FK inválida | Orden de carga / dato inexistente |
| `23514` | CHECK violada | Revisar regla de negocio |
| `23P01` | EXCLUDE (traslape de tarifas) | Ajustar vigencias |
| `40001` | Serialización | Reintentar la transacción |
| `40P01` | Deadlock | Reintentar; revisar orden de bloqueo |

## 9. Respaldo y restauración

```bash
./scripts/backup-database.sh
./scripts/restore-database.sh backups/ado_final_YYYYmmdd_HHMMSS.dump ado_final_restore
```

## 10. Escalamiento

| Nivel | Responsable | Cuándo |
|---|---|---|
| 1 | Operador local | Reinicio, estado, respaldo |
| 2 | DBA | Bloqueos, corrupción, restauración |
| 3 | Desarrollo | Errores de API o reglas de negocio |

## 11. Reversión de cambios

- Migraciones: son aditivas; para revertir, aplicar el script inverso documentado en el propio archivo.
- Datos: restaurar el respaldo previo en una base nueva y validar antes de sustituir.
- Código: `git revert <commit>`; la rama `main` permanece intacta.
