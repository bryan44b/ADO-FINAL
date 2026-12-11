# ADR-010-LEDGER-INTEGRITY

- **Estado:** Aceptada
- **Fecha:** 2026-12-11
- **Ámbito:** ADO-FINAL · PostgreSQL 18

## Contexto

`detalle_saldo_max` registra abonos y cargos; un movimiento huérfano o duplicado rompe la
conciliación.

## Decisión

`CHECK` que obliga a que un abono tenga `cancelacion_id` (y no `pago_id`) y un cargo al revés,
más índices únicos parciales por cada origen.

## Alternativas consideradas

Solo validación en la aplicación.

## Justificación

El ledger queda consistente por construcción y la conciliación es auditable con `vw_conciliacion`.

## Consecuencias y riesgos

No garantiza que el monto del movimiento coincida con el pago/cancelación; eso lo valida el backend.

## Evidencia

- `00_ado_database.sql`, `database/migrations/*.sql`
- `PROJECT_STATE.md`, `docs/02-database/DATABASE_CONSTRAINTS.md`
