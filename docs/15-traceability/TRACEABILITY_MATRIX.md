# Matriz de trazabilidad — ADO-FINAL

> Relaciona módulo → tabla → restricciones → pruebas ejecutadas.
> Las pruebas `TC-xxx` provienen de `tests/api/run.mjs`; `99_verificacion.sql` aporta 53 reglas cruzadas.

| Módulo | Tablas | Restricciones | Pruebas | Evidencia |
|---|---|---|---|---|
| 01 · Geografía, rutas y terminales | estado, ciudad, terminal, ruta, tramo | 5 FK + CHECK/UNIQUE | TC-001, TC-002, TC-003, TC-004 | `evidencia/local/test_report.json` |
| 02 · Flota, corridas y asientos | marca, amenidad, marca_amenidad, autobus, corrida, asiento, disponibilidad | 8 FK + CHECK/UNIQUE | TC-001, TC-002, TC-003, TC-004 | `evidencia/local/test_report.json` |
| 03 · Personal y conductores | empleado, conductor, corrida_conductor | 6 FK + CHECK/UNIQUE | TC-001, TC-002, TC-003, TC-004 | `evidencia/local/test_report.json` |
| 04 · Tarifas y descuentos | tipo_tarifa, categoria_pasajero, tarifa | 3 FK + CHECK/UNIQUE | TC-001, TC-002, TC-003, TC-004 | `evidencia/local/test_report.json` |
| 05 · Clientes y monedero | cliente, cuenta, saldo_max | 2 FK + CHECK/UNIQUE | TC-001, TC-002, TC-003, TC-004 | `evidencia/local/test_report.json` |
| 06 · Facturación | contribuyente, factura | 2 FK + CHECK/UNIQUE | TC-001, TC-002, TC-003, TC-004 | `evidencia/local/test_report.json` |
| 07 · Venta, boletos y ledger | carrito_reservacion, detalle_carrito, detalle_disponibilidad, pago, boleto, cancelacion, detalle_saldo_max | 15 FK + CHECK/UNIQUE | TC-001, TC-002, TC-003, TC-004 | `evidencia/local/test_report.json` |

## Reglas sin cobertura automatizada directa

| Regla | Motivo |
|---|---|
| Validación estructural de RFC | Cubierta por prueba SQL negativa y por el endpoint de facturación simulada. |
| Vigencias de tarifa sin traslape | Restricción EXCLUDE; su verificación se hace en `99_verificacion.sql` y en pruebas SQL. |
| Cupo por categoría (INAPAM/estudiante) | **No implementado** como restricción declarativa: requiere lógica transaccional por corrida. |
