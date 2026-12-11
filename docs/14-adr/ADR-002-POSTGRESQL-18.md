# ADR-002-POSTGRESQL-18

- **Estado:** Aceptada
- **Fecha:** 2026-12-11
- **Ámbito:** ADO-FINAL · PostgreSQL 18

## Contexto

El proyecto requiere `GENERATED AS IDENTITY`, `EXCLUDE USING gist`, columnas generadas
`STORED` y `pg_stat_statements`.

## Decisión

Usar PostgreSQL 18 (imagen oficial `postgres:18`), fijado en `docker-compose.yml`.

## Alternativas consideradas

PostgreSQL 16/17 (suficientes para casi todo salvo detalles de sintaxis), MySQL (sin EXCLUDE),
SQLite (sin concurrencia real).

## Justificación

Cumple todos los requisitos sin extensiones exóticas y es el motor declarado por el proyecto.

## Consecuencias y riesgos

Obliga a mantener actualizado el cliente `psql` (18.x) y a fijar la versión de la imagen.

## Evidencia

- `00_ado_database.sql`, `database/migrations/*.sql`
- `PROJECT_STATE.md`, `docs/02-database/DATABASE_CONSTRAINTS.md`
