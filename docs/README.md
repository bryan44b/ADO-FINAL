<div align="center">
  <img src="assets/ado-final-banner.png" alt="ADO-FINAL · Base de Datos LIS" width="90%">
</div>

# ADO-FINAL · Portal de documentación

Base de datos **PostgreSQL 18** para autotransporte de pasajeros: 30 tablas, 7 módulos,
0 triggers, API REST y consola web con diagrama entidad-relación interactivo.

## Empieza aquí

| Necesito… | Documento |
|---|---|
| Entender el proyecto | [Resumen ejecutivo](00-executive/EXECUTIVE_SUMMARY.md) |
| Instalarlo en mi equipo | [Arch Linux](06-installation/INSTALL_ARCH_LINUX.md) · [Docker](06-installation/INSTALL_DOCKER.md) |
| Conectarme con DBeaver | [Guía de DBeaver](07-user-guides/DBEAVER_USER_GUIDE.md) |
| Ver las tablas y columnas | [Diccionario de datos](02-database/DATA_DICTIONARY.md) |
| Ver el modelo relacional | [ERD global](erd/ado_full.svg) · [Por módulo](05-diagrams/README.md) |
| Usar la API | [API REST](08-developer-guides/API_DOCUMENTATION.md) |
| Saber qué se probó | [Reporte de pruebas](09-testing/TEST_REPORT.md) |
| Operar y respaldar | [Runbook](12-operations/OPERATIONS_RUNBOOK.md) · [Respaldo](13-backup-recovery/BACKUP_RECOVERY.md) |
| Revisar decisiones | [ADR](14-adr/ADR-001-NATIVE-CONSTRAINTS-WITHOUT-TRIGGERS.md) |
| Ver el estado global | [Reporte técnico final](17-reports/FINAL_TECHNICAL_REPORT.md) |

## Estado verificado

| Área | Resultado |
|---|---|
| Integridad | 53/53 reglas |
| Pruebas HTTP | 23/23 PASS |
| Suites SQL | 3/3 |
| Sobreventa concurrente | 0 |
| Respaldo / restauración | 36 MB / 30 tablas |
| Persistencia tras reinicio | OK |
