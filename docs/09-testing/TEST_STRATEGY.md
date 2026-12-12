# Estrategia de pruebas — ADO-FINAL

## 1. Pirámide aplicada

| Nivel | Herramienta | Qué cubre |
|---|---|---|
| Integridad de esquema | `99_verificacion.sql` (psql) | 53 reglas cruzadas entre tablas |
| Unitario SQL | `tests/0*.sql` | Restricciones, transacciones con `ROLLBACK` |
| Integración API | `tests/api/run.mjs` (fetch) | Contrato HTTP, validaciones, errores |
| Concurrencia | `Promise.all` en el runner | Sobreventa, idempotencia |
| Rendimiento | `EXPLAIN (ANALYZE, BUFFERS)` | Planes y tiempos |
| Recuperación | `scripts/backup-database.sh` + restore | Integridad del respaldo |

## 2. Aislamiento

`tests/run_tests.sh` clona `ado_final` → `ado_final_test` con `CREATE DATABASE … TEMPLATE`,
levanta una API en el puerto 8091 apuntando a la base de pruebas y la destruye en la siguiente
corrida. **Las pruebas nunca escriben en `ado_final`.**

> Efecto secundario controlado: crear la base desde `TEMPLATE` exige cerrar conexiones activas a
> `ado_final`; la API de desarrollo se reconecta automáticamente.

## 3. Datos

- Los datos existentes son sintéticos (clientes `@example.com`, RFC `XAXX…`).
- Cada corrida usa asientos libres reales; no se inventan disponibilidades.
- Las pruebas que necesitan un cliente usan uno existente del catálogo.

## 4. Criterios de aprobación

| Criterio | Umbral |
|---|---|
| Integridad | 53/53 reglas, 0 violaciones |
| Suites SQL | 3/3 sin error |
| API | 100 % PASS; cualquier FAIL bloquea la entrega |
| Concurrencia | Exactamente 1 éxito y 1 conflicto por asiento |
| Respaldo | `pg_restore --list` legible y restauración con 30 tablas |
| Rendimiento | Consultas críticas < 50 ms en caliente |

## 5. Lo que no se prueba

- Carga con usuarios reales concurrentes (solo 2 sesiones simultáneas).
- Integración con PAC/SAT.
- Compatibilidad con versiones anteriores a PostgreSQL 18.
- Failover/replicación (no configurada).
