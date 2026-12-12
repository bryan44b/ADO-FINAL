# Casos de prueba — ADO-FINAL

Los resultados y evidencias están en [`TEST_REPORT.md`](TEST_REPORT.md).
`SQLSTATE` se indica cuando la prueba depende de una restricción del motor.

## Positivos

| ID | Escenario | Entrada | Esperado | SQLSTATE |
|---|---|---|---|---|
| TC-001 | Healthcheck | `GET /api/health` | 200 `status=ok` | — |
| TC-002 | Terminales | `GET /api/terminales` | 200, 394 filas | — |
| TC-003 | Búsqueda de corridas | `origen=159&destino=147` | 200 con datos | — |
| TC-004 | Mapa de asientos | `corrida 792` | 200, asientos por tramo | — |
| TC-005 | Tarifa vigente | par 159→147 | 200, precio > 0 | — |
| TC-006 | Reservación | 1 pasajero, asiento libre | 201 `pendiente` | — |
| TC-007 | Consulta reservación | `GET /api/reservaciones/2501` | 200 con detalle | — |
| TC-009 | Pago | referencia `E2E-2501` | 200, 1 boleto | — |
| TC-010 | Boleto | `GET /api/boletos/BOL-…` | 200 `vigente` | — |
| TC-011 | Idempotencia | misma referencia | `idempotente=true` | `23505` evitado por lectura previa |
| TC-012 | Cancelación | `abonar_monedero=true` | 201 `abonado` | — |
| TC-021 | Consola SQL | `SELECT` válido | 200, ≤500 filas | — |
| TC-022 | Reportes | `GET /api/admin/reportes` | 200 con resumen | — |

## Negativos

| ID | Escenario | Entrada | Esperado | SQLSTATE |
|---|---|---|---|---|
| TC-008 | Monto alterado | `monto=1` | 422 `MONTO_NO_COINCIDE` | — |
| TC-013 | Doble cancelación | mismo boleto | 409 `BOLETO_NO_CANCELABLE` | `23505` (uq_cancelacion_boleto) |
| TC-014 | Asiento ocupado | asiento bloqueado | 409 `ASIENTO_OCUPADO` | — |
| TC-015 | Corrida inexistente | `99999999` | 404 | — |
| TC-016 | Ruta inválida | origen 1 / destino 394 | 422 `RUTA_INVALIDA` | — |
| TC-017 | Cliente inexistente | `99999999` | 404 | — |
| TC-018 | Inyección SQL | `origen=1;DROP TABLE boleto` | 400 y 30 tablas intactas | — |
| TC-019 | Escritura en consola | `DELETE FROM boleto` | 422 `SOLO_LECTURA` | — |
| TC-020 | Múltiples sentencias | `SELECT 1; DROP TABLE boleto` | 422 `UNA_SENTENCIA` | — |

## Concurrencia

| ID | Escenario | Esperado | Resultado real |
|---|---|---|---|
| TC-023 | Dos reservas simultáneas del mismo asiento | 1×201 y 1×409 | **1 y 1** |

## Pruebas SQL de restricciones (en `tests/03_pruebas_negativas.sql`)

| Escenario | SQLSTATE esperado |
|---|---|
| Asiento duplicado en la misma corrida | `23505` |
| Traslape de tarifas | `23P01` |
| Precio negativo | `23514` |
| RFC inválido | `23514` |
| Factura con `total ≠ subtotal + impuestos` | `23514` |
| Factura vigente sin `uuid_sat` | `23514` |
| Pago aprobado sin referencia | `23514` |
| Abono sin cancelación en el ledger | `23514` |
| Empleado no conductor en `conductor` | `23503` |
| Segundo titular en la misma corrida | `23505` |
| Bloqueo sin fecha de expiración | `23514` |
| Reservación con más de 2 horas | `23514` |

## Recuperación

| Escenario | Comando | Verificación |
|---|---|---|
| Respaldo | `scripts/backup-database.sh` | `pg_restore --list` OK, 36 MB |
| Restauración | `scripts/restore-database.sh <dump>` | 30 tablas, 4,181 boletos |
| Reinicio | `docker restart ado-postgres` | conteos idénticos |
