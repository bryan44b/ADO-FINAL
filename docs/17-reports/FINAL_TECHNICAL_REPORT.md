# Reporte técnico final — ADO-FINAL

**Fecha:** 2026-12-11 · **Rama:** `feature/postgresql-production`
**Entorno:** Arch Linux / Omarchy · Docker 29 · PostgreSQL 18.7 · Node 26 · DBeaver 26.2.5

## 1. Veredicto

**El proyecto es funcional en local y está verificado de extremo a extremo.**
Cumple los criterios de aceptación de base de datos, carga, integridad, flujo de venta,
concurrencia, respaldo/restauración, persistencia y documentación.
Queda **parcialmente funcional** en dos áreas declaradas: facturación fiscal real (requiere PAC)
y autenticación de clientes (no implementada).

## 2. Criterios de aceptación

| Criterio | Estado | Evidencia |
|---|---|---|
| Instalación reproducible | **CUMPLE** | `scripts/setup-local.sh` idempotente |
| 30 tablas originales cargadas | **CUMPLE** | `pg_class` = 30; `/api/meta` = 30 |
| Migraciones sin errores | **CUMPLE** | `ado_meta.schema_migrations` = 3 |
| Cero registros huérfanos | **CUMPLE** | 53/53 reglas de `99_verificacion.sql` |
| Cero violaciones de integridad | **CUMPLE** | 0 violaciones reportadas |
| Cero sobreventas en concurrencia | **CUMPLE** | TC-023: 1×201, 1×409 |
| Cero duplicación de pagos/reembolsos | **CUMPLE** | TC-011, TC-013 |
| CRUD autorizado | **CUMPLE** | API + DBeaver |
| Flujo completo de reservación | **CUMPLE** | TC-006 → TC-012 |
| Cancelaciones | **CUMPLE** | TC-012 con abono al monedero |
| Persistencia tras reinicio | **CUMPLE** | `persistencia.txt` |
| Restauración de respaldo | **CUMPLE** | 30 tablas, 4,181 boletos |
| Pruebas críticas aprobadas | **CUMPLE** | 23/23 HTTP, 3/3 SQL |
| Documentación actualizada | **CUMPLE** | `docs/DOCUMENTATION_INDEX.md` |
| Sin vulnerabilidades críticas conocidas | **PARCIAL** | Ver riesgo RISK-05 (autenticación) |

## 3. Lo que se construyó sobre el repositorio original

El repositorio ya contenía el esquema de 30 tablas con restricciones nativas y los scripts de
población. **No se reconstruyó**: se conservó íntegro y se le añadió la capa operativa:

1. Entorno reproducible (Docker + scripts Bash).
2. Verificación ejecutada (53 reglas + 3 suites SQL).
3. Migraciones aditivas (índices, vistas, secuencias).
4. API REST transaccional.
5. Consola visual con React Flow.
6. Seguridad por roles.
7. Pruebas HTTP positivas/negativas/de concurrencia.
8. Documentación generada desde el catálogo + documentos de ingeniería.
9. DBeaver configurado.

## 4. Números medidos

| Métrica | Valor |
|---|---|
| Tablas / columnas / FKs / índices | 30 / 164 / 41 / 80 |
| Triggers / funciones PL-pgSQL | 0 / 0 |
| Filas totales principales | 3.6 M asientos, 3.9 M disponibilidad, 93,947 corridas |
| Tamaño de base | 859 MB |
| Carga completa | 2 min 03 s |
| Respaldo | 36 MB comprimido |
| Restauración | ~2 min, 30 tablas |
| Pruebas HTTP | 23/23 PASS |
| Integridad | 53/53 reglas OK |
| Tarifa vigente | 0.035 ms (vs 5.746 ms sin índice) |
| Corridas por OD | 2.423 ms (vs 19.735 ms sin índice) |

## 5. Hallazgos relevantes

| # | Hallazgo | Gravedad | Estado |
|---|---|---|---|
| H-01 | `cargar_ado.sql` usaba sintaxis PowerShell dentro de `\set`, incompatible con Bash | Media | Resuelto con `-v run_verificacion=1` en el script Bash |
| H-02 | 18 FKs sin índice, con riesgo de seq scans y bloqueos amplios | Media | Corregido en migración 001 |
| H-03 | No existía idempotencia explícita de pagos | Alta | Índice único parcial + lectura previa |
| H-04 | `vw_oferta` devolvía el origen como destino | Media | Corregido y verificado |
| H-05 | `schema_migrations` en `public` rompía el conteo de 30 tablas | Baja | Movido a `ado_meta` |
| H-06 | Sin autenticación de clientes | Alta | **Pendiente** (declarado) |
| H-07 | Facturación sin PAC | Alta | **Pendiente** (simulada y marcada) |
| H-08 | Sin job de expiración | Media | Pendiente (liberación al pagar) |
| H-09 | Tipos `TIMESTAMP` sin zona | Media | Documentado como deuda técnica |

## 6. Cómo reproducir todo

```bash
./scripts/setup-local.sh
./scripts/load_database.sh ado_final
./scripts/migrate.sh
./scripts/setup-security.sh
cd backend && npm install && npm run dev
cd ../frontend && npm install && npm run build
./tests/run_tests.sh
./scripts/backup-database.sh
./scripts/restore-database.sh backups/<dump>
./scripts/open-dbeaver.sh
```

## 7. Recomendación final

El sistema está listo para **demostración, evaluación académica y desarrollo local**.
Para llevarlo a producción se requiere, en este orden: autenticación y autorización,
TLS, cifrado de respaldos, integración con PAC, job de expiración y particionamiento
de las tablas de mayor volumen.
