# ADR-003-BTREE_GIST

- **Estado:** Aceptada
- **Fecha:** 2026-12-11
- **Ámbito:** ADO-FINAL · PostgreSQL 18

## Contexto

`EXCLUDE USING gist` combina igualdad en tres columnas escalares con solapamiento de `daterange`.
GiST no soporta `=` sobre enteros sin `btree_gist`.

## Decisión

`CREATE EXTENSION IF NOT EXISTS btree_gist;` en `00_ado_database.sql`.

## Alternativas consideradas

Validar el traslape en el backend con `SELECT … FOR UPDATE` y comparaciones manuales.

## Justificación

Es la única forma declarativa de impedir dos precios vigentes para el mismo par/marca/día.
La alternativa transaccional es más frágil y no protege escrituras externas.

## Consecuencias y riesgos

Requiere superusuario para crear la extensión; en producción se aprovisiona una vez.

## Evidencia

- `00_ado_database.sql`, `database/migrations/*.sql`
- `PROJECT_STATE.md`, `docs/02-database/DATABASE_CONSTRAINTS.md`
