# Glosario — ADO-FINAL

| Término | Definición |
|---|---|
| **ADO** | Autobuses de Oriente; en este proyecto, dominio de autotransporte de pasajeros. |
| **Asiento** | Unidad vendible materializada por corrida (`asiento`), numerada de forma única. |
| **Bloqueo temporal** | Estado `bloqueado` de `disponibilidad` con fecha `bloqueo_expira` (15 min por defecto). |
| **Carrito / reservación** | `carrito_reservacion`: agrupa pasajeros, total y expiración. |
| **CFDI** | Comprobante Fiscal Digital por Internet. En este proyecto es **simulado**. |
| **Corrida** | Salida concreta de una unidad por una ruta en fecha y hora (`corrida`). |
| **Detalle de carrito** | Pasajero con tarifa, categoría y precio congelado (`detalle_carrito`). |
| **Disponibilidad** | Estado de un asiento en un tramo concreto (`disponibilidad`). |
| **EXCLUDE** | Restricción de exclusión de PostgreSQL; aquí impide traslapes de vigencia de tarifas. |
| **Idempotencia** | Repetir una operación no cambia el resultado; se logra con `(reservacion_id, referencia)`. |
| **Ledger** | Registro de movimientos del monedero (`detalle_saldo_max`), con abonos y cargos. |
| **Monedero / Saldo Max** | Saldo prepagado asociado a una cuenta (`saldo_max`). |
| **Origen / destino** | Terminales de salida y llegada de un trayecto. |
| **PAC** | Proveedor Autorizado de Certificación; necesario para timbrar CFDI reales. |
| **PK / FK** | Llave primaria / llave foránea. |
| **RN-xxx** | Identificador de regla de negocio en `DATABASE_CONSTRAINTS.md`. |
| **Sobreventa** | Vender el mismo asiento en el mismo tramo a dos pasajeros. |
| **SQLSTATE** | Código de error estandarizado de PostgreSQL (`23505`, `23514`, `23P01`…). |
| **Tramo** | Segmento entre dos terminales consecutivas de una ruta (`tramo`). |
| **Trigger** | Función que se ejecuta automáticamente ante un evento. **No se usan** (ADR-001). |
| **Vigencia** | Intervalo `[inicio, fin]` en el que una tarifa es aplicable. |
| **Vista** | Consulta almacenada (`vw_oferta`, `vw_ocupacion`, `vw_ingresos_diarios`, `vw_monedero`, `vw_conciliacion`). |
