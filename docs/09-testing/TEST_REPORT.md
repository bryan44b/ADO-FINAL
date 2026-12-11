# Reporte de pruebas — ADO-FINAL

> Ejecución real del 2026-12-11T10:37:02 contra `ado_final_test` (clonada por `TEMPLATE`
> de `ado_final`) y una API efímera en `127.0.0.1:8091`.
> **No se modificó la base de producción.**

## Resumen

| Métrica | Valor |
|---|---|
| Casos HTTP | 23 |
| PASS | 23 |
| FAIL | 0 |
| Tasa | **100%** |

Suites SQL ejecutadas en la misma base aislada:

| Suite | Resultado |
|---|---|
| `99_verificacion.sql` | 53/53 reglas OK |
| `tests/01_e2e_operativo.sql` | PASS |
| `tests/02_e2e_transaccional.sql` | PASS |
| `tests/03_pruebas_negativas.sql` | PASS |

## Matriz de casos

| ID | Módulo | Escenario | Esperado | Obtenido | ms | Estado |
|---|---|---|---|---|---|---|
| TC-001 | API | Healthcheck responde 200 y base arriba | 200 + validación | 200 {'status': 'ok', 'db': 'up', 'postgres': '18.7 (Debian 18.7-1.pgdg13+5)', 'timestamp': '2026-12-11T10:36:58.610Z'} | 37.88 | **PASS** |
| TC-002 | Catálogo | Listado de terminales con jerarquía estado/ciudad | 200 + validación | 200 {'total': 394, 'data': [{'terminal_id': 181, 'nombre': 'Calkiní', 'direccion': 'Terminal ADO Calkiní, Zona Centro, Calki | 9.42 | **PASS** |
| TC-003 | Catálogo | Búsqueda de corridas por origen/destino con asientos libres | 200 + validación | 200 {'total': 5, 'data': [{'corrida_id': 792, 'fecha_hora_salida': '2026-12-14 22:30:00', 'ruta': 'CDMX - COATZACOALCOS', 'm | 12.57 | **PASS** |
| TC-004 | Disponibilidad | Mapa de asientos con estado por tramo | 200 + validación | 200 {'corrida_id': 792, 'origen_id': 159, 'destino_id': 147, 'tramos': [14], 'asientos': [{'asiento_id': 30256, 'numero_asie | 5.31 | **PASS** |
| TC-005 | Tarifas | Tarifa vigente devuelve precio base positivo | 200 + validación | 200 {'total': 4, 'data': [{'tarifa_id': 16394, 'origen_id': 159, 'destino_id': 147, 'marca_id': 2, 'marca': 'AU', 'clase_ser | 3.5 | **PASS** |
| TC-006 | Venta | Reservación válida bloquea el asiento y congela precio | 201 + validación | 201 {'reservacion_id': 2512, 'clave_reservacion': '271CC29408', 'expira_en': '2026-12-11 04:51:58.692', 'total': 224, 'tarif | 22.32 | **PASS** |
| TC-007 | Venta | Consulta de reservación con detalle y asiento | 200 + validación | 200 {'reservacion_id': 2512, 'cliente_id': 1, 'clave_reservacion': '271CC29408', 'fecha_creacion': '2026-12-11 04:36:58.6823 | 4.19 | **PASS** |
| TC-008 | Pagos | Pago con monto distinto al total es rechazado | 422 + validación | 422 {'error': {'code': 'MONTO_NO_COINCIDE', 'message': 'El monto no coincide con el total de la reservación', 'request_id':  | 4.2 | **PASS** |
| TC-009 | Pagos | Pago aprobado emite boleto y ocupa el asiento | 200 + validación | 200 {'idempotente': False, 'pago_id': 2634, 'monto': 224, 'boletos': ['BOL-20260004182'], 'total': 224} | 10.95 | **PASS** |
| TC-010 | Boletos | Consulta de boleto con corrida, ruta y asientos | 200 + validación | 200 {'boleto_id': 'BOL-20260004182', 'estado': 'vigente', 'fecha_emision': '2026-12-11 04:36:58.70908', 'folio_factura': Non | 5.49 | **PASS** |
| TC-011 | Pagos | Reintento del mismo pago es idempotente (no duplica boletos) | <400 + validación | 200 {'idempotente': True, 'pago': {'pago_id': 2634, 'monto': '224.00', 'estado': 'aprobado', 'referencia': 'E2E-2512'}, 'bol | 6.65 | **PASS** |
| TC-012 | Cancelaciones | Cancelación reembolsa al monedero y libera el asiento | 201 + validación | 201 {'cancelacion_id': 419, 'boleto_id': 'BOL-20260004182', 'monto_reembolso': 224, 'estado_reembolso': 'abonado', 'boleto_e | 10.2 | **PASS** |
| TC-013 | Cancelaciones | Doble cancelación es bloqueada (idempotencia del reembolso) | 409 + validación | 409 {'error': {'code': 'BOLETO_NO_CANCELABLE', 'message': 'El boleto está cancelado', 'request_id': '775b03cc-d3a4-4389-9222 | 3.11 | **PASS** |
| TC-014 | Disponibilidad | Asiento ya bloqueado no se puede reservar | 409 + validación | 409 {'error': {'code': 'ASIENTO_OCUPADO', 'message': 'Uno o más asientos ya no están disponibles', 'details': {'asientos': [ | 4.53 | **PASS** |
| TC-015 | Catálogo | Corrida inexistente devuelve 404 | 404 | 404 {'error': {'code': 'CORRIDA_NO_EXISTE', 'message': 'Corrida no encontrada', 'request_id': 'b78f789c-f059-41b6-b68a-520a9 | 2.6 | **PASS** |
| TC-016 | Catálogo | Trayecto inválido en la ruta es rechazado | 422 + validación | 422 {'error': {'code': 'RUTA_INVALIDA', 'message': 'El origen/destino no pertenece a la ruta de la corrida', 'request_id': ' | 2.9 | **PASS** |
| TC-017 | Clientes | Cliente inexistente devuelve 404 | 404 | 404 {'error': {'code': 'CLIENTE_NO_EXISTE', 'message': 'Cliente no encontrado', 'request_id': 'a619a85a-4b20-49e9-b33f-7f836 | 2.79 | **PASS** |
| TC-018 | Seguridad | Inyección SQL en parámetro no altera el esquema | 400 + validación | 400 {'respuesta': {'error': {'code': 'VALIDACION', 'message': 'Parámetros inválidos', 'details': [{'campo': 'origen', 'mensa | 2.75 | **PASS** |
| TC-019 | Seguridad | Consola SQL rechaza sentencias de escritura | 422 + validación | 422 {'error': {'code': 'SOLO_LECTURA', 'message': 'Solo se permiten consultas SELECT/WITH', 'request_id': 'fe857099-dea8-49c | 1.64 | **PASS** |
| TC-020 | Seguridad | Consola SQL rechaza múltiples sentencias | 422 + validación | 422 {'error': {'code': 'UNA_SENTENCIA', 'message': 'Ejecuta una sola sentencia por vez', 'request_id': 'f3c80cea-ba7e-4363-b | 1.32 | **PASS** |
| TC-021 | Seguridad | Consola SQL permite SELECT y limita filas | 200 + validación | 200 {'filas': 5, 'columnas': ['terminal_id', 'nombre', 'direccion', 'ciudad_id'], 'duracion_ms': 0.94, 'data': [{'terminal_i | 2.7 | **PASS** |
| TC-022 | Reportes | Reporte administrativo agrega ingresos y ocupación | 200 + validación | 200 {'resumen': {'ingresos_totales': '3540723.01', 'pagos_aprobados': 2326, 'pagos_rechazados': 129, 'boletos_vigentes': 335 | 3895.04 | **PASS** |
| TC-023 | Concurrencia | Dos compradores simultáneos por el mismo asiento: sin sobreventa | 1 creada + 1 conflicto 409 | None None | 24.7 | **PASS** |

## Pruebas no ejecutadas y por qué

| Escenario del plan | Estado | Motivo |
|---|---|---|
| Acceso sin autorización (401) | **NOT RUN** | La API local no define `ADO_API_KEY`; el código existe y se activa al definirla |
| Doble devolución por pasarela | **NOT RUN** | No hay pasarela de pago integrada |
| Cupo por categoría | **BLOCKED** | Regla no implementada |
| Factura fiscal real | **BLOCKED** | Requiere PAC autorizado |
| Restauración de respaldo desde la API | **NOT RUN** | Se probó con `scripts/restore-database.sh` |

## Evidencia

- `evidencia/local/test_report.json` (detalle máquina-legible)
- `evidencia/local/http_tests.log`
- `evidencia/local/sql_01_e2e_operativo.log`, `sql_02…`, `sql_03…`
- `evidencia/local/verificacion.log`
- `evidencia/local/persistencia.txt`, `evidencia/local/restore.txt`

## Concurrencia

`TC-023` ejecutó dos `POST /api/reservaciones` simultáneos sobre el mismo asiento:
**1 respuesta 201 y 1 respuesta 409 `ASIENTO_OCUPADO`**. Cero sobreventa.
