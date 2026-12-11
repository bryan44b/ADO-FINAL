# Changelog — ADO-FINAL

Formato basado en [Keep a Changelog](https://keepachangelog.com/es/1.1.0/) y
[Semantic Versioning](https://semver.org/lang/es/).

## [1.0.0] — 2026-12-11 · `feature/postgresql-production`

### Añadido

- **Entorno Docker:** `docker-compose.yml` con PostgreSQL 18, volumen persistente, healthcheck,
  zona horaria `America/Mexico_City`, `pg_stat_statements` y `btree_gist`.
- **Scripts Bash:** `setup-local`, `start/stop/status-database`, `load_database`, `migrate`,
  `verify-database`, `healthcheck`, `backup-database`, `restore-database`, `setup-security`,
  `open-dbeaver`.
- **Migraciones aditivas:**
  - `001_integridad_y_rendimiento.sql`: secuencia de boletos, 18 índices, idempotencia de pagos.
  - `002_vistas_consulta.sql`: `vw_oferta`, `vw_ocupacion`, `vw_ingresos_diarios`, `vw_monedero`.
  - `003_folios_factura.sql`: secuencia de facturas, `vw_conciliacion`.
- **Seguridad:** roles `ado_owner`, `ado_migrator`, `ado_backend`, `ado_readonly`, `ado_auditor`,
  `ado_backup`; `REVOKE` de columnas críticas y `DELETE` en tablas financieras.
- **API REST (Fastify + TypeScript):** catálogo, reservaciones, pagos idempotentes, boletos,
  cancelaciones con abono, historial, monedero, facturación simulada, reportes, explorador y consola
  SQL de solo lectura; OpenAPI en `/docs`.
- **Consola web (React 19 + Vite + React Flow):** diagrama ER interactivo desde `pg_catalog`,
  venta guiada, explorador de tablas, reportes con gráficas y consola SQL.
- **Generadores:** `database/scripts/introspect.sql`, `generate_erd.mjs`, `generate_docs.mjs`.
- **Pruebas:** `tests/run_tests.sh`, `tests/api/run.mjs` (23 casos), `tests/performance/explain.sql`.
- **Documentación:** índice, resumen ejecutivo, arquitectura, diccionario de datos, restricciones,
  módulos, reglas de negocio, instalación, guías de DBeaver y usuario, API, pruebas, seguridad,
  amenazas, riesgos, rendimiento, runbook, respaldo, 12 ADR, trazabilidad y reporte final.
- **DBeaver:** conexiones `ADO-FINAL LOCAL` y `ADO-FINAL READONLY` registradas.

### Cambiado

- `README.md` reescrito con estado verificado, inicio rápido y banner del proyecto.
- Registro de migraciones movido a `ado_meta.schema_migrations` para conservar 30 tablas en `public`.

### Corregido

- `vw_oferta` devolvía el nombre del origen en la columna `destino` por un alias incorrecto; corregido
  y verificado contra los datos.
- El manejador de errores devolvía 500 ante parámetros inválidos; ahora responde 400 `VALIDACION`.
- El runner de pruebas podía usar una API obsoleta en el puerto 8091; ahora libera el puerto antes.

### No modificado (por diseño)

- Las 30 tablas originales, sus columnas, tipos y restricciones.
- Los 30 scripts de población y `cargar_ado.sql` (se usan como están).
- Cero triggers y cero funciones PL/pgSQL.

### Conocido / pendiente

- Autenticación de clientes no implementada.
- Facturación fiscal real requiere PAC.
- Sin job programado de expiración de reservaciones.
- Cupo por categoría no implementado como restricción.
