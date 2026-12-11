# ADR-012-DBEAVER-LOCAL

- **Estado:** Aceptada
- **Fecha:** 2026-12-11
- **Ámbito:** ADO-FINAL · PostgreSQL 18

## Contexto

Se requiere inspección visual del esquema, diagramas ER y consultas ad hoc.

## Decisión

DBeaver Community 26.2.5 con dos conexiones: `ADO-FINAL LOCAL` (escritura) y
`ADO-FINAL READONLY` (solo lectura).

## Alternativas consideradas

pgAdmin 4 (más pesado), DataGrip (de pago), psql (sin diagramas).

## Justificación

Gratuito, multiplataforma, con diagramas ER exportables y soporte PostgreSQL 18.

## Consecuencias y riesgos

Configuración por usuario; la contraseña no se versiona y se solicita al conectar.

## Evidencia

- `00_ado_database.sql`, `database/migrations/*.sql`
- `PROJECT_STATE.md`, `docs/02-database/DATABASE_CONSTRAINTS.md`
