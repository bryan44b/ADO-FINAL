# ADR-005-LOAD-ORDER

- **Estado:** Aceptada
- **Fecha:** 2026-12-11
- **Ámbito:** ADO-FINAL · PostgreSQL 18

## Contexto

El orden numérico de archivos (22 antes de 27) rompe FKs y deja carritos sin cliente.

## Decisión

`cargar_ado.sql` carga: esquema → geografía → flota → personal → tarifas/clientes/facturación →
ventas → verificación. Se documenta en `DATABASE_LOADING.md`.

## Alternativas consideradas

Ejecutar los archivos en orden numérico y corregir con `ALTER TABLE … DEFERRABLE`.

## Justificación

Respeta las dependencias reales sin tocar el esquema ni volver diferibles las FKs.

## Consecuencias y riesgos

El orden no es evidente a partir de los nombres; requiere leer la documentación.

## Evidencia

- `00_ado_database.sql`, `database/migrations/*.sql`
- `PROJECT_STATE.md`, `docs/02-database/DATABASE_CONSTRAINTS.md`
