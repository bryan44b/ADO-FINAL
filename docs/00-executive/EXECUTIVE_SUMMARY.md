# Resumen ejecutivo — ADO-FINAL

**Proyecto:** Base de datos relacional y consola de operación para una empresa de autotransporte de pasajeros.
**Motor:** PostgreSQL 18. **Alcance:** 30 tablas, 7 módulos, 0 triggers, 0 funciones PL/pgSQL.
**Repositorio:** `github.com/bryan44b/ADO-FINAL` (rama de trabajo `feature/postgresql-production`).

## 1. Problema que resuelve

Una empresa de autobuses necesita vender asientos por tramos (no solo por ruta completa), con
tarifas por marca y vigencia, descuentos por categoría de pasajero, monedero electrónico,
cancelaciones con reembolso y facturación. El modelo debe impedir sobreventa, precios
manipulados, doble pago y doble reembolso sin depender de triggers.

## 2. Qué se entregó

| Capacidad | Estado | Cómo se comprobó |
|---|---|---|
| Esquema de 30 tablas con integridad declarativa | **VERIFICADO** | 53/53 reglas de `99_verificacion.sql` |
| Carga masiva (3.6 M asientos, 3.9 M disponibilidad) | **VERIFICADO** | `scripts/load_database.sh` en 2 min |
| Venta por tramos con reutilización de asiento | **VERIFICADO** | `TC-004`, mapa por tramo |
| Bloqueo temporal y expiración | **VERIFICADO** | `ck_carrito_reservacion_expira` + pago rechazado al expirar |
| Prevención de sobreventa concurrente | **VERIFICADO** | `TC-023`: 1 creada, 1 conflicto 409 |
| Pago idempotente | **VERIFICADO** | `TC-011`: `idempotente=true`, sin boleto duplicado |
| Cancelación y reembolso al monedero | **VERIFICADO** | `TC-012`, `TC-013` |
| API REST + OpenAPI | **VERIFICADO** | `/docs`, `/api/health` |
| Consola React Flow con ERD real | **VERIFICADO** | `/app/`, `erd.json` desde `pg_catalog` |
| Respaldo y restauración | **VERIFICADO** | 36 MB, 30 tablas restauradas |
| Persistencia tras reinicio | **VERIFICADO** | conteos idénticos antes/después |

## 3. Qué **no** se entregó (declarado, no simulado)

- **Facturación fiscal real:** no hay integración con PAC; los CFDI son simulados y se marcan como tales.
- **Autenticación de clientes:** existe `password_hash` en `cuenta`, pero no flujo de login/sesión.
- **Cupo por categoría** (INAPAM, estudiante): requiere lógica transaccional adicional.
- **Liberación programada de reservaciones expiradas:** se libera al intentar pagar; falta un job.

## 4. Cifras clave del entorno local

- Base `ado_final`: **859 MB**, 80 índices, 30 tablas.
- Ingresos registrados en datos sintéticos: **$3,540,275.01** en 2,321 pagos aprobados.
- Pruebas HTTP: **23/23 PASS**; suites SQL: **3/3**; integridad: **53/53**.
- Consulta de tarifa vigente: **0.035 ms** con índice vs **5.746 ms** sin acceso por índice.

## 5. Riesgos principales

1. La base local escucha solo en `127.0.0.1`; no debe exponerse a Internet sin TLS y `pg_hba` restrictivo.
2. Los scripts de prueba recrean `ado_final_test` con `TEMPLATE`, lo que exige cerrar conexiones del backend.
3. Los datos son sintéticos; no deben usarse como fuente de verdad operativa.
4. Sin triggers, algunas reglas cruzadas dependen del backend: documentadas en `TRANSACTION_MANAGEMENT.md`.

## 6. Conclusión

El proyecto es **funcional y verificable en local**: instala, carga, opera, resiste concurrencia,
se respalda y se restaura. Las funcionalidades fiscales y de autenticación quedan explícitamente
fuera de alcance y así se documentan.
