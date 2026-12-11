# ADR-011-ROLLBACK-TESTING

- **Estado:** Aceptada
- **Fecha:** 2026-12-11
- **Ámbito:** ADO-FINAL · PostgreSQL 18

## Contexto

Las suites E2E deben probar DML real sin dejar residuos ni exigir recrear la base.

## Decisión

`tests/02_e2e_transaccional.sql` usa `BEGIN`, `SAVEPOINT` y `ROLLBACK`; el runner verifica
que las tablas clave queden sin cambios.

## Alternativas consideradas

Recrear la base por prueba (lento) o usar datos desechables.

## Justificación

Rápido, repetible y sin efectos secundarios.

## Consecuencias y riesgos

No prueba confirmaciones reales; para eso están las pruebas HTTP sobre `ado_final_test`.

## Evidencia

- `00_ado_database.sql`, `database/migrations/*.sql`
- `PROJECT_STATE.md`, `docs/02-database/DATABASE_CONSTRAINTS.md`
