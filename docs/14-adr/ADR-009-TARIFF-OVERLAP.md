# ADR-009-TARIFF-OVERLAP

- **Estado:** Aceptada
- **Fecha:** 2026-12-11
- **Ámbito:** ADO-FINAL · PostgreSQL 18

## Contexto

Dos tarifas vigentes para el mismo origen/destino/marca permitirían precios ambiguos.

## Decisión

`EXCLUDE USING gist (… WITH =, … WITH =, … WITH =, daterange(inicio, fin, '[]') WITH &&)`.

## Alternativas consideradas

Comprobar en el backend antes de insertar.

## Justificación

Impide el traslape incluso en inserciones concurrentes o manuales; `[]` incluye extremos.

## Consecuencias y riesgos

Añade coste de escritura en `tarifa` (GiST) y depende de `btree_gist`.

## Evidencia

- `00_ado_database.sql`, `database/migrations/*.sql`
- `PROJECT_STATE.md`, `docs/02-database/DATABASE_CONSTRAINTS.md`
