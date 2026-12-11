# Índice de documentación — ADO-FINAL

> Documentación técnica del proyecto, organizada por dominio. Todo lo marcado
> **VERIFICADO** se comprobó ejecutando el sistema en este equipo; lo marcado
> **PROPUESTO** es diseño, no implementación.

## 00 · Ejecutiva
- [Resumen ejecutivo](00-executive/EXECUTIVE_SUMMARY.md)

## 01 · Arquitectura
- [Arquitectura del sistema (C4, AS-IS/TO-BE)](01-architecture/SYSTEM_ARCHITECTURE.md)

## 02 · Base de datos
- [Arquitectura de la base de datos](02-database/DATABASE_ARCHITECTURE.md)
- [Diccionario de datos (generado del catálogo)](02-database/DATA_DICTIONARY.md)
- [Catálogo de restricciones nativas](02-database/DATABASE_CONSTRAINTS.md)
- [Modelo entidad-relación](02-database/ENTITY_RELATIONSHIP.md)
- [Orden de carga y dependencias](02-database/DATABASE_LOADING.md)
- [Gestión de secuencias e identidades](02-database/SEQUENCE_MANAGEMENT.md)
- [Transacciones y concurrencia](02-database/TRANSACTION_MANAGEMENT.md)

## 03 · Módulos
- [Documentación de los 7 módulos](03-modules/MODULE_DOCUMENTATION.md)

## 04 · Reglas de negocio
- [Catálogo de reglas RN-xxx](04-business-rules/BUSINESS_RULES.md)

## 05 · Diagramas
- [ERD global SVG](erd/ado_full.svg) · [PNG](erd/ado_full.png) · [PDF](erd/ado_full.pdf)
- [Mermaid](erd/ado_full.mermaid) · [DBML](erd/ado_full.dbml)
- Diagramas por módulo: `docs/erd/modules/m1…m7.(mermaid|svg)`

## 06 · Instalación
- [Arch Linux / Omarchy](06-installation/INSTALL_ARCH_LINUX.md)
- [Windows (PowerShell original)](06-installation/INSTALL_WINDOWS.md)
- [Docker Compose](06-installation/INSTALL_DOCKER.md)
- [Credenciales: qué existe y cómo se crean](06-installation/PRODUCTION_SECRETS.md)

## 07 · Guías de usuario
- [Guía de DBeaver](07-user-guides/DBEAVER_USER_GUIDE.md)
- [Manual de usuario de la consola web](07-user-guides/USER_MANUAL.md)

## 08 · Guías de desarrollo
- [Guía del desarrollador](08-developer-guides/DEVELOPER_GUIDE.md)
- [Cómo contribuir](08-developer-guides/CONTRIBUTING.md)
- [Documentación de la API](08-developer-guides/API_DOCUMENTATION.md)

## 09 · Pruebas
- [Estrategia de pruebas](09-testing/TEST_STRATEGY.md)
- [Casos de prueba](09-testing/TEST_CASES.md)
- [Reporte de pruebas](09-testing/TEST_REPORT.md)

## 10 · Seguridad
- [Arquitectura de seguridad](10-security/SECURITY_ARCHITECTURE.md)
- [Modelo de amenazas STRIDE](10-security/THREAT_MODEL.md)
- [Registro de riesgos](10-security/RISK_REGISTER.md)

## 11 · Rendimiento
- [Reporte de rendimiento (medido)](11-performance/PERFORMANCE_REPORT.md)
- [Planes EXPLAIN completos](11-performance/measurements.txt)

## 12 · Operaciones
- [Runbook operativo](12-operations/OPERATIONS_RUNBOOK.md)
- [Solución de problemas](12-operations/TROUBLESHOOTING.md)

## 13 · Respaldo y recuperación
- [Respaldo y recuperación](13-backup-recovery/BACKUP_RECOVERY.md)

## 14 · Decisiones arquitectónicas (ADR)
- [ADR-001 Restricciones nativas sin triggers](14-adr/ADR-001-NATIVE-CONSTRAINTS-WITHOUT-TRIGGERS.md)
- [ADR-002 PostgreSQL 18](14-adr/ADR-002-POSTGRESQL-18.md)
- [ADR-003 Extensión btree_gist](14-adr/ADR-003-BTREE_GIST.md)
- [ADR-004 Arquitectura modular](14-adr/ADR-004-MODULAR-ARCHITECTURE.md)
- [ADR-005 Orden de carga](14-adr/ADR-005-LOAD-ORDER.md)
- [ADR-006 IDs explícitos y secuencias](14-adr/ADR-006-EXPLICIT-IDS.md)
- [ADR-007 Subtipos por llave compuesta](14-adr/ADR-007-COMPOSITE-SUBTYPES.md)
- [ADR-008 Índices únicos parciales](14-adr/ADR-008-PARTIAL-UNIQUE-INDEXES.md)
- [ADR-009 Prevención de traslapes de tarifas](14-adr/ADR-009-TARIFF-OVERLAP.md)
- [ADR-010 Integridad del ledger](14-adr/ADR-010-LEDGER-INTEGRITY.md)
- [ADR-011 Pruebas con ROLLBACK](14-adr/ADR-011-ROLLBACK-TESTING.md)
- [ADR-012 Administración local con DBeaver](14-adr/ADR-012-DBEAVER-LOCAL.md)

## 15 · Trazabilidad
- [Matriz de trazabilidad](15-traceability/TRACEABILITY_MATRIX.md)

## 16 · Evidencia
- [Evidencia de carga y pruebas](16-evidence/README.md)

## 17 · Reportes
- [Reporte técnico final](17-reports/FINAL_TECHNICAL_REPORT.md)

## Documentos raíz
- [Inicio del portal](README.md) · [Estado del proyecto](PROJECT_STATE.md)
- [Changelog](CHANGELOG.md) · [Glosario](GLOSSARY.md)
