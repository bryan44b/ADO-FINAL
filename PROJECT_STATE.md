# PROJECT_STATE — ADO-FINAL

> Archivo de contexto persistente. Se actualiza al final de cada sprint para no repetir análisis.
> **Revisión documentada:** rama `feature/postgresql-production`, base `ado_final` en PostgreSQL 18.7.

## 1. Entorno verificado

| Elemento | Valor medido |
|---|---|
| SO | Omarchy / Arch Linux (kernel local) |
| PostgreSQL | 18.7 (imagen oficial `postgres:18`), contenedor `ado-postgres` |
| Puerto | `127.0.0.1:5435` (el clúster nativo del host sigue en 5432, sin tocar) |
| Volumen | `ado_pgdata` (persistente) |
| Cliente | `psql` 18.7 del host |
| Node.js | v26.13.0 · npm 12 |
| DBeaver | 26.2.5 |
| Docker | 29.10.1 · Compose 5.8.1 |

## 2. Inventario medido

- 30 tablas de negocio en `public` (+ `ado_meta.schema_migrations`).
- 164 columnas, 41 relaciones FK, 80 índices, **0 triggers**, **0 funciones**.
- Volumen: 3,618,441 asientos · 3,969,413 filas de disponibilidad · 93,947 corridas ·
  25,200 tarifas · 11,392 empleados · 2,000 clientes · 4,181 boletos · 859 MB.
- 155 restricciones catalogadas con ID `RN-xxx` en `docs/02-database/DATABASE_CONSTRAINTS.md`.

## 3. Decisiones técnicas

1. PostgreSQL 18 en Docker con puerto 5435 para no interferir con el clúster del host.
2. Se conserva la arquitectura sin triggers/PL-pgSQL: restricciones declarativas + transacciones del backend.
3. Migraciones **aditivas** (índices, vistas, secuencias de folios); no se alteraron tablas ni datos.
4. Registro de migraciones en `ado_meta`, no en `public`, para mantener 30 tablas de negocio.
5. API Fastify valida y calcula precios en servidor; el cliente nunca envía importes definitivos.
6. Idempotencia de pagos con índice único parcial sobre `(reservacion_id, referencia)`.
7. Uso de `TEMPLATE` para clonar `ado_final` → `ado_final_test` antes de cada corrida de pruebas.
8. Facturación simulada explícita (`timbrado: false`, UUID marcado como no fiscal).

## 4. Documentos completados

- [x] README, DOCUMENTATION_INDEX
- [x] EXECUTIVE_SUMMARY, SYSTEM_ARCHITECTURE, DATABASE_ARCHITECTURE
- [x] DATA_DICTIONARY, DATABASE_CONSTRAINTS, ENTITY_RELATIONSHIP (generados del catálogo)
- [x] MODULE_DOCUMENTATION, BUSINESS_RULES
- [x] DATABASE_LOADING, SEQUENCE_MANAGEMENT, TRANSACTION_MANAGEMENT
- [x] INSTALL_ARCH_LINUX, INSTALL_WINDOWS, INSTALL_DOCKER
- [x] DBEAVER_USER_GUIDE, USER_MANUAL
- [x] DEVELOPER_GUIDE, CONTRIBUTING, API_DOCUMENTATION
- [x] TEST_STRATEGY, TEST_CASES, TEST_REPORT
- [x] SECURITY_ARCHITECTURE, THREAT_MODEL, RISK_REGISTER
- [x] PERFORMANCE_REPORT + mediciones
- [x] OPERATIONS_RUNBOOK, TROUBLESHOOTING
- [x] BACKUP_RECOVERY
- [x] ADR-001 … ADR-012
- [x] TRACEABILITY_MATRIX
- [x] FINAL_TECHNICAL_REPORT, CHANGELOG, GLOSSARY

## 5. Pruebas ejecutadas (2026-12-11)

| Suite | Resultado |
|---|---|
| `99_verificacion.sql` | 53/53 reglas OK |
| `tests/01_e2e_operativo.sql` | OK |
| `tests/02_e2e_transaccional.sql` | OK |
| `tests/03_pruebas_negativas.sql` | OK |
| `tests/api/run.mjs` | 23/23 PASS (incluye concurrencia y seguridad) |
| Respaldo | 36 MB, `pg_restore --list` OK |
| Restauración | 30 tablas, 4,181 boletos, 3,618,441 asientos |
| Reinicio del contenedor | datos intactos |

## 5b. Operación

- Servicios de usuario instalados: `ado-api.service` (8090) y `ado-docs.service` (8095),
  habilitados en `default.target` → arrancan al iniciar sesión.
- `scripts/start-all.sh` (idempotente) y `scripts/status-all.sh` (exit 1 si algo cae).
- PostgreSQL vuelve solo por `restart: unless-stopped`.

## 6. Pendientes y bloqueos

| Tema | Estado |
|---|---|
| Integración con PAC/SAT para CFDI real | **BLOQUEADO** por falta de credenciales y autorización |
| Autenticación de clientes (login) | **NO IMPLEMENTADO**: existe `password_hash`, sin flujo de sesión |
| Job de liberación de reservaciones expiradas | **PARCIAL**: liberación en línea al pagar; falta proceso programado (cron) |
| Cupo por categoría (INAPAM/estudiante) | **NO IMPLEMENTADO** como restricción: requiere lógica transaccional |
| TLS para conexiones remotas | **NO APLICA** en local (solo loopback); documentado para producción |
| Portal MkDocs | Configurado; requiere `pip install mkdocs-material` |

## 7. Próxima tarea sugerida

1. Programar `scripts/expire_reservations.sh` en cron/systemd timer.
2. Añadir autenticación (Argon2id) y sesiones para `/api/clientes/*`.
3. Definir política de respaldos automática con `systemd timer` y retención.
