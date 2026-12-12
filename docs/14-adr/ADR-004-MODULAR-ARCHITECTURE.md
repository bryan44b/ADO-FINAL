# ADR-004-MODULAR-ARCHITECTURE

- **Estado:** Aceptada
- **Fecha:** 2026-12-11
- **Ámbito:** ADO-FINAL · PostgreSQL 18

## Contexto

30 tablas con responsabilidades distintas (geografía, flota, personal, tarifas, clientes,
facturación y venta).

## Decisión

Mantener 7 módulos lógicos dentro de un único esquema `public`, sin esquemas separados.

## Alternativas consideradas

Un esquema por módulo (mayor aislamiento, más joins calificados) o una base por dominio.

## Justificación

Simplifica la carga, los joins y las pruebas; el aislamiento se consigue con roles y vistas.

## Consecuencias y riesgos

No hay fronteras físicas: un error de permisos afecta a todo `public`. Se mitiga con roles.

## Evidencia

- `00_ado_database.sql`, `database/migrations/*.sql`
- `PROJECT_STATE.md`, `docs/02-database/DATABASE_CONSTRAINTS.md`
