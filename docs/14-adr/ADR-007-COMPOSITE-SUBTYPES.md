# ADR-007-COMPOSITE-SUBTYPES

- **Estado:** Aceptada
- **Fecha:** 2026-12-11
- **Ámbito:** ADO-FINAL · PostgreSQL 18

## Contexto

Se necesita que solo empleados con `tipo_empleado='conductor'` existan en `conductor`.

## Decisión

`UNIQUE (empleado_id, tipo_empleado)` en `empleado`, columna generada
`tipo_empleado GENERATED ALWAYS AS ('conductor') STORED` en `conductor`, y FK compuesta.

## Alternativas consideradas

Trigger de validación (descartado por ADR-001) o validación solo en la aplicación.

## Justificación

La restricción es declarativa, inmutable y visible; impide el subtipo inválido incluso con
escrituras externas a la API.

## Consecuencias y riesgos

Añade una columna generada y una FK compuesta; el `ON DELETE CASCADE` debe entenderse bien.

## Evidencia

- `00_ado_database.sql`, `database/migrations/*.sql`
- `PROJECT_STATE.md`, `docs/02-database/DATABASE_CONSTRAINTS.md`
