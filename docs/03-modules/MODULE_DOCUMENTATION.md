# Documentación de los 7 módulos — ADO-FINAL

Cada módulo indica tablas reales, reglas declarativas y lo que **no** queda garantizado por el esquema.
Volúmenes medidos en la base local (2026-12-11).

---

## Módulo 01 — Geografía, rutas y terminales

| Tabla | Filas | Rol |
|---|---|---|
| `estado` | 16 | Entidades federativas |
| `ciudad` | 310 | Ciudades por estado |
| `terminal` | 394 | Puntos de venta y abordaje |
| `ruta` | 5,516 | Nombre comercial del recorrido |
| `tramo` | 5,890 | Segmento ordenado entre terminales |

**Reglas clave**

- `uq_ciudad_nombre_estado` evita ciudades duplicadas en un estado.
- `uq_tramo_secuencia`, `uq_tramo_origen`, `uq_tramo_destino`: dentro de una ruta, una secuencia y una
  terminal de origen/destino no se repiten → impide destinos duplicados y tramos ambiguos.
- `ck_tramo_terminales`: origen ≠ destino.
- `ck_tramo_minutos`: `min_llegada > min_salida >= 0`.

**No garantizado:** que los tramos de una ruta formen una cadena continua (tramo *n* termina donde
empieza *n+1*). Es una regla de negocio que `99_verificacion.sql` audita, no una FK.

**Consulta operativa**

```sql
SELECT r.nombre, t.secuencia, tor.nombre AS origen, tde.nombre AS destino,
       t.min_salida, t.min_llegada
FROM ruta r
JOIN tramo t ON t.ruta_id = r.ruta_id
JOIN terminal tor ON tor.terminal_id = t.terminal_origen_id
JOIN terminal tde ON tde.terminal_id = t.terminal_destino_id
WHERE r.ruta_id = 1 ORDER BY t.secuencia;
```

---

## Módulo 02 — Flota, corridas y asientos

| Tabla | Filas | Rol |
|---|---|---|
| `marca` | 4 | Línea comercial y clase de servicio |
| `amenidad` | 18 | Servicios a bordo |
| `marca_amenidad` | 33 | N:M marca ↔ amenidad |
| `autobus` | 8,500 | Unidades físicas |
| `corrida` | 93,947 | Salidas con fecha, andén y puerta |
| `asiento` | 3,618,441 | Asientos materializados por corrida |
| `disponibilidad` | 3,969,413 | Estado por asiento y tramo |

**Reglas clave**

- `ck_autobus_asientos` (15–60), `ck_autobus_matricula`, `ck_autobus_estado`.
- `ck_corrida_puerta_anden`: `puerta = (anden + 3) / 4` (consistencia física de la terminal).
- `uq_asiento_corrida_numero`: número único por corrida.
- `uq_disponibilidad_asiento_tramo`: una fila por asiento y tramo.
- `ck_disponibilidad_estado`: `libre | bloqueado | vendido`.
- `ck_disponibilidad_bloqueo`: si está `bloqueado`, `bloqueo_expira` es obligatorio; si no, debe ser NULL.

**Reutilización por tramos:** un asiento puede venderse en tramos que no se superponen porque la
ocupación se registra por `(asiento, tramo)`, no por corrida completa.

**Sobreventa:** el esquema **no** puede impedirla por sí solo. La garantía está en la transacción
del backend (`FOR UPDATE` sobre las filas de `disponibilidad`), verificada en `TC-023`.

**Bloqueo temporal:** `bloqueo_expira` se fija a 15 minutos (máximo 2 h por `ck_carrito_reservacion_expira`).

---

## Módulo 03 — Personal y conductores

| Tabla | Filas | Rol |
|---|---|---|
| `empleado` | 11,392 | Personal por terminal |
| `conductor` | 6,915 | Subtipo con licencia |
| `corrida_conductor` | 142,135 | Titulares y relevos |

**Cómo se impide que un no-conductor sea conductor**

```sql
-- empleado: UNIQUE (empleado_id, tipo_empleado)
CONSTRAINT uq_empleado_id_tipo UNIQUE (empleado_id, tipo_empleado)

-- conductor: columna generada siempre 'conductor'
tipo_empleado VARCHAR(30) GENERATED ALWAYS AS ('conductor') STORED

-- FK compuesta: solo existe un empleado con ese id Y tipo 'conductor'
CONSTRAINT fk_conductor_empleado_tipo
  FOREIGN KEY (empleado_id, tipo_empleado)
  REFERENCES empleado (empleado_id, tipo_empleado) ON DELETE CASCADE
```

**Un solo titular por corrida:** índice único parcial
`uq_corrida_conductor_titular ON corrida_conductor (corrida_id) WHERE rol = 'titular'`.
Los relevos no tienen límite declarativo.

**No garantizado:** que un conductor no esté en dos corridas simultáneas, ni la vigencia de la
licencia al momento de la corrida. Se audita en `99_verificacion.sql` y requiere lógica de negocio.

---

## Módulo 04 — Tarifas y descuentos

| Tabla | Filas | Rol |
|---|---|---|
| `tipo_tarifa` | 6 | Modalidad (regular, anticipada, promocional) |
| `categoria_pasajero` | 9 | Descuento, cupo y si ocupa asiento |
| `tarifa` | 25,200 | Precio base por par y marca con vigencia |

**Cómo se impide el traslape de precios**

```sql
CONSTRAINT ex_tarifa_sin_traslape EXCLUDE USING gist (
  terminal_origen_id WITH =,
  terminal_destino_id WITH =,
  marca_id WITH =,
  daterange(vigencia_inicio, vigencia_fin, '[]') WITH &&
);
```

`daterange(…, '[]')` incluye ambos extremos: dos tarifas que comparten un día **se rechazan**
(SQLSTATE `23P01`). Requiere `btree_gist` para combinar igualdad escalar y solapamiento de rango.

**Precio final aplicado por la API**

```
precio = precio_base × (1 − descuento_tipo/100) × (1 − descuento_categoría/100)
```

Se redondea a 2 decimales y se guarda en `detalle_carrito.precio`. No se recalcula nunca.

**Ejemplos**

| Caso | Resultado |
|---|---|
| Tarifa 2026-01-01…2026-12-31 y otra 2027-01-01…2027-12-31 | Válidas (consecutivas) |
| Tarifa 2026-01-01…2026-12-31 y otra 2026-12-31…2027-06-30 | **Rechazada** (comparten el 31/12) |
| Tarifa con `precio_base = 0` | **Rechazada** (`ck_tarifa_precio > 0`) |
| Tarifa con `vigencia_fin < vigencia_inicio` | **Rechazada** (`ck_tarifa_vigencia`) |

---

## Módulo 05 — Clientes y monedero

| Tabla | Filas | Rol |
|---|---|---|
| `cliente` | 2,000 | Comprador (correo + celular) |
| `cuenta` | 1,400 | Cuenta registrada opcional |
| `saldo_max` | 840 | Monedero electrónico |

**Reglas**

- `ck_cliente_correo`: expresión regular de correo; `uq_cliente_correo` lo hace único.
- `ck_cliente_celular`: 10–15 dígitos.
- `uq_cuenta_cliente`: máximo una cuenta por cliente (compra como invitado permitida).
- `ck_saldo_max_saldo CHECK (saldo >= 0)`: el monedero no puede quedar negativo.
- `ck_saldo_max_vigencia`: vigencia no anterior a la creación.

**Seguridad:** `password_hash` y `nip_hash` existen en el esquema, pero **no hay flujo de
autenticación implementado**. La API no expone hashes ni permite fijarlos.

---

## Módulo 06 — Facturación

| Tabla | Filas | Rol |
|---|---|---|
| `contribuyente` | 50 | Perfil fiscal por cuenta |
| `factura` | 2,000 | Comprobante con folio y UUID |

**Reglas**

- `ck_contribuyente_rfc` / `ck_factura_rfc`: `^[A-ZÑ&]{3,4}[0-9]{6}[A-Z0-9]{3}$`.
- `ck_factura_importes`: `total = subtotal + impuestos`, todos ≥ 0.
- `ck_factura_uuid_vigente`: una factura vigente **debe** tener `uuid_sat`.
- `uq_factura_uuid`: UUID único.
- `fk_boleto_factura`: un boleto puede asociarse a una factura; `boleto` tiene `uq_boleto_detalle`.

**Advertencia fiscal:** el proyecto **no** timbra ante el SAT. `POST /api/facturas` genera un
comprobante **simulado**, devuelve `timbrado: false` y un `uuid_simulado` marcado como no fiscal.
La emisión real exige un PAC autorizado.

---

## Módulo 07 — Venta, boletos y ledger

| Tabla | Filas | Rol |
|---|---|---|
| `carrito_reservacion` | 2,501 | Carrito con expiración |
| `detalle_carrito` | 4,317 | Pasajero, tarifa y precio congelado |
| `detalle_disponibilidad` | 5,272 | Asiento(s) por pasajero |
| `pago` | 2,622 | Intentos de pago |
| `boleto` | 4,181 | Boleto emitido |
| `cancelacion` | 413 | Cancelación y reembolso |
| `detalle_saldo_max` | 429 | Ledger de abonos y cargos |

**Reglas clave**

- `ck_carrito_reservacion_expira`: `expira_en > fecha_creacion` y ≤ 2 horas.
- `ck_pago_referencia_estado`: un pago rechazado no tiene referencia; uno aprobado sí.
- `ck_detalle_saldo_max_tipo`: `abono` exige `cancelacion_id` y prohíbe `pago_id`;
  `cargo` exige `pago_id` y prohíbe `cancelacion_id`.
- `uq_detalle_saldo_max_cancelacion` y `uq_detalle_saldo_max_pago`: un movimiento por cancelación
  y uno por pago (índices únicos parciales).
- `uq_boleto_detalle`: un boleto por detalle de carrito.

**Ciclo completo** (implementado en `backend/src/services/booking.ts`):

1. Buscar corrida → 2. consultar disponibilidad → 3. elegir asiento → 4. bloquear (`FOR UPDATE`) →
5. crear carrito → 6. asociar pasajero/categoría → 7. calcular tarifa → 8. registrar pago →
9. confirmar/rechazar → 10. emitir boleto → 11. marcar `vendido` → 12. consultar boleto →
13. cancelar → 14. liberar asiento → 15. abonar monedero → 16. conciliar (`vw_conciliacion`).

**No garantizado por el esquema:** que un asiento liberado no esté ocupado por otro pasajero en el
mismo tramo. El backend solo lo libera si ningún otro detalle `pagado` lo usa.
