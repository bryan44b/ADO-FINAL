# ADR-001-NATIVE-CONSTRAINTS-WITHOUT-TRIGGERS

- **Estado:** Aceptada
- **Fecha:** 2026-12-11
- **Ámbito:** ADO-FINAL · PostgreSQL 18

## Contexto

El esquema debe impedir datos inválidos sin lógica procedural oculta. El repositorio original
declara explícitamente 0 `CREATE TRIGGER`.

## Decisión

Mantener toda la integridad en restricciones declarativas (PK, FK, UNIQUE, CHECK, EXCLUDE,
índices únicos parciales, columnas generadas y transacciones del backend). No se introducen
triggers ni funciones PL/pgSQL.

## Alternativas consideradas

1. Triggers de validación. 2. Funciones de aplicación en la base. 3. Reglas `RULE`.

## Justificación

Las restricciones son visibles en `pg_constraint`, se documentan solas y las aplica el motor
antes de confirmar. No hay efectos secundarios invisibles ni problemas de orden de ejecución.
El rendimiento es predecible y `pg_dump`/restauración reproducen el comportamiento exacto.

## Consecuencias y riesgos

Las reglas entre filas o tablas (sobreventa, saldo, cupos) deben vivir en el backend. Si un
proceso escribe fuera de la API, esas reglas no se aplican. La auditoría se hace con
`99_verificacion.sql`, que **detecta** pero no **impide**.

## Evidencia

- `00_ado_database.sql`, `database/migrations/*.sql`
- `PROJECT_STATE.md`, `docs/02-database/DATABASE_CONSTRAINTS.md`
