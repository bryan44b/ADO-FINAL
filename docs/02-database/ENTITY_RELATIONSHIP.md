# Modelo entidad-relación — ADO-FINAL

> Relaciones derivadas de las 41 llaves foráneas declaradas en PostgreSQL.
> Cardinalidad: la FK vive en el lado **muchos** (`0..N` o `1..N` si la columna es NOT NULL);
> el lado referenciado es **1**. Las tablas puente tienen PK compuesta.

## Vista por módulo


### 01 · Geografía, rutas y terminales

| Entidad | Referencia | Cardinalidad |
|---|---|---|
| `estado` | — | Entidad raíz o catálogo |
| `ciudad` | `estado_id` → `estado.estado_id` | N:1 obligatoria |
| `terminal` | `ciudad_id` → `ciudad.ciudad_id` | N:1 obligatoria |
| `ruta` | — | Entidad raíz o catálogo |
| `tramo` | `ruta_id` → `ruta.ruta_id` | N:1 obligatoria |
| `tramo` | `terminal_origen_id` → `terminal.terminal_id` | N:1 obligatoria |
| `tramo` | `terminal_destino_id` → `terminal.terminal_id` | N:1 obligatoria |

### 02 · Flota, corridas y asientos

| Entidad | Referencia | Cardinalidad |
|---|---|---|
| `marca` | — | Entidad raíz o catálogo |
| `amenidad` | — | Entidad raíz o catálogo |
| `marca_amenidad` | `marca_id` → `marca.marca_id` | N:1 obligatoria |
| `marca_amenidad` | `amenidad_id` → `amenidad.amenidad_id` | N:1 obligatoria |
| `autobus` | `marca_id` → `marca.marca_id` | N:1 obligatoria |
| `corrida` | `autobus_id` → `autobus.autobus_id` | N:1 obligatoria |
| `corrida` | `ruta_id` → `ruta.ruta_id` | N:1 obligatoria |
| `asiento` | `corrida_id` → `corrida.corrida_id` | N:1 obligatoria |
| `disponibilidad` | `asiento_id` → `asiento.asiento_id` | N:1 obligatoria |
| `disponibilidad` | `tramo_id` → `tramo.tramo_id` | N:1 obligatoria |

### 03 · Personal y conductores

| Entidad | Referencia | Cardinalidad |
|---|---|---|
| `empleado` | `terminal_id` → `terminal.terminal_id` | N:1 obligatoria |
| `conductor` | `empleado_id` → `empleado.empleado_id` | N:1 obligatoria |
| `conductor` | `empleado_id` → `empleado.empleado_id` | N:1 obligatoria |
| `conductor` | `tipo_empleado` → `empleado.tipo_empleado` | 0..N:1 opcional |
| `corrida_conductor` | `corrida_id` → `corrida.corrida_id` | N:1 obligatoria |
| `corrida_conductor` | `empleado_id` → `conductor.empleado_id` | N:1 obligatoria |

### 04 · Tarifas y descuentos

| Entidad | Referencia | Cardinalidad |
|---|---|---|
| `tipo_tarifa` | — | Entidad raíz o catálogo |
| `categoria_pasajero` | — | Entidad raíz o catálogo |
| `tarifa` | `terminal_origen_id` → `terminal.terminal_id` | N:1 obligatoria |
| `tarifa` | `terminal_destino_id` → `terminal.terminal_id` | N:1 obligatoria |
| `tarifa` | `marca_id` → `marca.marca_id` | N:1 obligatoria |

### 05 · Clientes y monedero

| Entidad | Referencia | Cardinalidad |
|---|---|---|
| `cliente` | — | Entidad raíz o catálogo |
| `cuenta` | `cliente_id` → `cliente.cliente_id` | N:1 obligatoria |
| `saldo_max` | `cuenta_id` → `cuenta.cuenta_id` | N:1 obligatoria |

### 06 · Facturación

| Entidad | Referencia | Cardinalidad |
|---|---|---|
| `contribuyente` | `cuenta_id` → `cuenta.cuenta_id` | N:1 obligatoria |
| `factura` | `contribuyente_id` → `contribuyente.contribuyente_id` | N:1 obligatoria |

### 07 · Venta, boletos y ledger

| Entidad | Referencia | Cardinalidad |
|---|---|---|
| `carrito_reservacion` | `cliente_id` → `cliente.cliente_id` | N:1 obligatoria |
| `detalle_carrito` | `reservacion_id` → `carrito_reservacion.reservacion_id` | N:1 obligatoria |
| `detalle_carrito` | `tarifa_id` → `tarifa.tarifa_id` | N:1 obligatoria |
| `detalle_carrito` | `tipo_tarifa_id` → `tipo_tarifa.tipo_tarifa_id` | N:1 obligatoria |
| `detalle_carrito` | `categoria_id` → `categoria_pasajero.categoria_id` | N:1 obligatoria |
| `detalle_disponibilidad` | `detalle_id` → `detalle_carrito.detalle_id` | N:1 obligatoria |
| `detalle_disponibilidad` | `disponibilidad_id` → `disponibilidad.disponibilidad_id` | N:1 obligatoria |
| `pago` | `reservacion_id` → `carrito_reservacion.reservacion_id` | N:1 obligatoria |
| `boleto` | `folio_factura` → `factura.folio_factura` | 0..N:1 opcional |
| `boleto` | `detalle_id` → `detalle_carrito.detalle_id` | N:1 obligatoria |
| `boleto` | `boleto_reemplazado_id` → `boleto.boleto_id` | 0..N:1 opcional |
| `cancelacion` | `boleto_id` → `boleto.boleto_id` | N:1 obligatoria |
| `detalle_saldo_max` | `cancelacion_id` → `cancelacion.cancelacion_id` | 0..N:1 opcional |
| `detalle_saldo_max` | `saldo_max_id` → `saldo_max.saldo_max_id` | N:1 obligatoria |
| `detalle_saldo_max` | `pago_id` → `pago.pago_id` | 0..N:1 opcional |

## Diagramas

- Global: [`docs/erd/ado_full.svg`](../erd/ado_full.svg) · [PNG](../erd/ado_full.png) · [PDF](../erd/ado_full.pdf)
- Mermaid: [`ado_full.mermaid`](../erd/ado_full.mermaid) · DBML: [`ado_full.dbml`](../erd/ado_full.dbml)
- Por módulo: `docs/erd/modules/m1..m7.mermaid|svg`
- Interactivo: pestaña **Diagrama ER** de la consola web (React Flow), alimentada por `backend/public/erd.json`.
