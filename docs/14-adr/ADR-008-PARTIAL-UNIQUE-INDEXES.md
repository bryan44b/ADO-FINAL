# ADR-008-PARTIAL-UNIQUE-INDEXES

- **Estado:** Aceptada
- **Fecha:** 2026-12-11
- **Ámbito:** ADO-FINAL · PostgreSQL 18

## Contexto

Reglas como “un solo titular por corrida” o “un movimiento por pago” solo aplican a un
subconjunto de filas.

## Decisión

Usar `CREATE UNIQUE INDEX … WHERE condición`:
`uq_corrida_conductor_titular`, `uq_detalle_saldo_max_pago`, `uq_detalle_saldo_max_cancelacion`,
`uq_pago_idempotencia`.

## Alternativas consideradas

Columna bandera + UNIQUE completo, o validación transaccional.

## Justificación

Expresan la regla exacta con coste mínimo y sin columnas artificiales.

## Consecuencias y riesgos

El optimizador solo usa el índice cuando la consulta satisface el predicado.

## Evidencia

- `00_ado_database.sql`, `database/migrations/*.sql`
- `PROJECT_STATE.md`, `docs/02-database/DATABASE_CONSTRAINTS.md`
