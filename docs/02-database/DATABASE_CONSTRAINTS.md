# Catálogo de restricciones nativas — ADO-FINAL

> Extraído de `pg_constraint` / `pg_indexes`. **0 triggers** y **0 funciones PL/pgSQL**
> en el esquema `public`. Cada regla recibe un identificador trazable `RN-xxx`.


## 01 · Geografía, rutas y terminales

### `estado`

| ID | Mecanismo | Columnas | Restricción |
|---|---|---|---|
| RN-001 | PRIMARY KEY | estado_id | pk_estado |
| RN-002 | UNIQUE | codigo_estado | uq_estado_codigo |
| RN-003 | UNIQUE | nombre | uq_estado_nombre |

### `ciudad`

| ID | Mecanismo | Columnas | Restricción |
|---|---|---|---|
| RN-004 | PRIMARY KEY | ciudad_id | pk_ciudad |
| RN-005 | FOREIGN KEY | estado_id → estado.estado_id | fk_ciudad_estado (ON DELETE NO ACTION) |
| RN-006 | UNIQUE | nombre, estado_id | uq_ciudad_nombre_estado |

### `terminal`

| ID | Mecanismo | Columnas | Restricción |
|---|---|---|---|
| RN-007 | PRIMARY KEY | terminal_id | pk_terminal |
| RN-008 | FOREIGN KEY | ciudad_id → ciudad.ciudad_id | fk_terminal_ciudad (ON DELETE NO ACTION) |
| RN-009 | UNIQUE | nombre | uq_terminal_nombre |

### `ruta`

| ID | Mecanismo | Columnas | Restricción |
|---|---|---|---|
| RN-010 | PRIMARY KEY | ruta_id | pk_ruta |

### `tramo`

| ID | Mecanismo | Columnas | Restricción |
|---|---|---|---|
| RN-011 | PRIMARY KEY | tramo_id | pk_tramo |
| RN-012 | FOREIGN KEY | ruta_id → ruta.ruta_id | fk_tramo_ruta (ON DELETE NO ACTION) |
| RN-013 | FOREIGN KEY | terminal_origen_id → terminal.terminal_id | fk_tramo_terminal_origen (ON DELETE NO ACTION) |
| RN-014 | FOREIGN KEY | terminal_destino_id → terminal.terminal_id | fk_tramo_terminal_destino (ON DELETE NO ACTION) |
| RN-015 | UNIQUE | ruta_id, terminal_destino_id | uq_tramo_destino |
| RN-016 | UNIQUE | ruta_id, terminal_origen_id | uq_tramo_origen |
| RN-017 | UNIQUE | ruta_id, secuencia | uq_tramo_secuencia |
| RN-018 | CHECK | — | ck_tramo_minutos: CHECK (((min_salida >= 0) AND (min_llegada > min_salida))) |
| RN-019 | CHECK | — | ck_tramo_secuencia: CHECK ((secuencia > 0)) |
| RN-020 | CHECK | — | ck_tramo_terminales: CHECK ((terminal_origen_id <> terminal_destino_id)) |

## 02 · Flota, corridas y asientos

### `marca`

| ID | Mecanismo | Columnas | Restricción |
|---|---|---|---|
| RN-021 | PRIMARY KEY | marca_id | pk_marca |
| RN-022 | UNIQUE | nombre | uq_marca_nombre |
| RN-023 | CHECK | — | ck_marca_clase: CHECK (((clase_servicio)::text = ANY ((ARRAY['Lujo'::character varying, 'Ejecutivo'::character varying, 'Primera'::character varying, 'Económico'::character varying])::text[]))) |

### `amenidad`

| ID | Mecanismo | Columnas | Restricción |
|---|---|---|---|
| RN-024 | PRIMARY KEY | amenidad_id | pk_amenidad |
| RN-025 | UNIQUE | nombre | uq_amenidad_nombre |

### `marca_amenidad`

| ID | Mecanismo | Columnas | Restricción |
|---|---|---|---|
| RN-026 | PRIMARY KEY | marca_id, amenidad_id | pk_marca_amenidad |
| RN-027 | FOREIGN KEY | marca_id → marca.marca_id | fk_marca_amenidad_marca (ON DELETE CASCADE) |
| RN-028 | FOREIGN KEY | amenidad_id → amenidad.amenidad_id | fk_marca_amenidad_amenidad (ON DELETE CASCADE) |

### `autobus`

| ID | Mecanismo | Columnas | Restricción |
|---|---|---|---|
| RN-029 | PRIMARY KEY | autobus_id | pk_autobus |
| RN-030 | FOREIGN KEY | marca_id → marca.marca_id | fk_autobus_marca (ON DELETE NO ACTION) |
| RN-031 | UNIQUE | matricula | uq_autobus_matricula |
| RN-032 | CHECK | — | ck_autobus_asientos: CHECK (((numero_asientos >= 15) AND (numero_asientos <= 60))) |
| RN-033 | CHECK | — | ck_autobus_estado: CHECK (((estado_autobus)::text = ANY ((ARRAY['activo'::character varying, 'mantenimiento'::character varying, 'fuera_servicio'::character varying])::text[]))) |
| RN-034 | CHECK | — | ck_autobus_matricula: CHECK (((matricula)::text ~ '^[A-Z0-9-]{6,10}$'::text)) |

### `corrida`

| ID | Mecanismo | Columnas | Restricción |
|---|---|---|---|
| RN-035 | PRIMARY KEY | corrida_id | pk_corrida |
| RN-036 | FOREIGN KEY | autobus_id → autobus.autobus_id | fk_corrida_autobus (ON DELETE NO ACTION) |
| RN-037 | FOREIGN KEY | ruta_id → ruta.ruta_id | fk_corrida_ruta (ON DELETE NO ACTION) |
| RN-038 | CHECK | — | ck_corrida_anden: CHECK ((anden > 0)) |
| RN-039 | CHECK | — | ck_corrida_estado: CHECK (((estado)::text = ANY ((ARRAY['programada'::character varying, 'abordando'::character varying, 'en_ruta'::character varying, 'finalizada'::character varying, 'cancelada'::character varying])::text[]))) |
| RN-040 | CHECK | — | ck_corrida_puerta: CHECK ((puerta > 0)) |
| RN-041 | CHECK | — | ck_corrida_puerta_anden: CHECK ((puerta = ((anden + 3) / 4))) |
| RN-042 | CHECK | — | ck_corrida_tipo: CHECK (((tipo_corrida)::text = ANY ((ARRAY['directo'::character varying, 'de_paso'::character varying])::text[]))) |

### `asiento`

| ID | Mecanismo | Columnas | Restricción |
|---|---|---|---|
| RN-043 | PRIMARY KEY | asiento_id | pk_asiento |
| RN-044 | FOREIGN KEY | corrida_id → corrida.corrida_id | fk_asiento_corrida (ON DELETE CASCADE) |
| RN-045 | UNIQUE | corrida_id, numero_asiento | uq_asiento_corrida_numero |

### `disponibilidad`

| ID | Mecanismo | Columnas | Restricción |
|---|---|---|---|
| RN-046 | PRIMARY KEY | disponibilidad_id | pk_disponibilidad |
| RN-047 | FOREIGN KEY | asiento_id → asiento.asiento_id | fk_disponibilidad_asiento (ON DELETE CASCADE) |
| RN-048 | FOREIGN KEY | tramo_id → tramo.tramo_id | fk_disponibilidad_tramo (ON DELETE NO ACTION) |
| RN-049 | UNIQUE | asiento_id, tramo_id | uq_disponibilidad_asiento_tramo |
| RN-050 | CHECK | — | ck_disponibilidad_bloqueo: CHECK (((((estado)::text = 'bloqueado'::text) AND (bloqueo_expira IS NOT NULL)) OR (((estado)::text <> 'bloqueado'::text) AND (bloqueo_expira IS NULL)))) |
| RN-051 | CHECK | — | ck_disponibilidad_estado: CHECK (((estado)::text = ANY ((ARRAY['libre'::character varying, 'bloqueado'::character varying, 'vendido'::character varying])::text[]))) |

## 03 · Personal y conductores

### `empleado`

| ID | Mecanismo | Columnas | Restricción |
|---|---|---|---|
| RN-052 | PRIMARY KEY | empleado_id | pk_empleado |
| RN-053 | FOREIGN KEY | terminal_id → terminal.terminal_id | fk_empleado_terminal (ON DELETE NO ACTION) |
| RN-054 | UNIQUE | empleado_id, tipo_empleado | uq_empleado_id_tipo |
| RN-055 | CHECK | — | ck_empleado_tipo: CHECK (((tipo_empleado)::text = ANY ((ARRAY['conductor'::character varying, 'taquillero'::character varying, 'supervisor'::character varying, 'mecanico'::character varying, 'administrativo'::character varying])::text[]))) |

### `conductor`

| ID | Mecanismo | Columnas | Restricción |
|---|---|---|---|
| RN-056 | PRIMARY KEY | empleado_id | pk_conductor |
| RN-057 | FOREIGN KEY | empleado_id → empleado.empleado_id | fk_conductor_empleado (ON DELETE CASCADE) |
| RN-058 | FOREIGN KEY | empleado_id → empleado.empleado_id | fk_conductor_empleado_tipo (ON DELETE CASCADE) |
| RN-059 | FOREIGN KEY | tipo_empleado → empleado.tipo_empleado | fk_conductor_empleado_tipo (ON DELETE CASCADE) |
| RN-060 | UNIQUE | numero_licencia | uq_conductor_licencia |
| RN-061 | CHECK | — | ck_conductor_estado: CHECK (((estado_actual)::text = ANY ((ARRAY['disponible'::character varying, 'asignado'::character varying, 'en_ruta'::character varying, 'descanso'::character varying, 'inactivo'::character varying])::text[]))) |

### `corrida_conductor`

| ID | Mecanismo | Columnas | Restricción |
|---|---|---|---|
| RN-062 | PRIMARY KEY | corrida_id, empleado_id | pk_corrida_conductor |
| RN-063 | FOREIGN KEY | corrida_id → corrida.corrida_id | fk_corrida_conductor_corrida (ON DELETE CASCADE) |
| RN-064 | FOREIGN KEY | empleado_id → conductor.empleado_id | fk_corrida_conductor_conductor (ON DELETE NO ACTION) |
| RN-065 | CHECK | — | ck_corrida_conductor_rol: CHECK (((rol)::text = ANY ((ARRAY['titular'::character varying, 'relevo'::character varying])::text[]))) |

## 04 · Tarifas y descuentos

### `tipo_tarifa`

| ID | Mecanismo | Columnas | Restricción |
|---|---|---|---|
| RN-066 | PRIMARY KEY | tipo_tarifa_id | pk_tipo_tarifa |
| RN-067 | UNIQUE | nombre | uq_tipo_tarifa_nombre |
| RN-068 | CHECK | — | ck_tipo_tarifa_descuento: CHECK (((porcentaje_descuento >= (0)::numeric) AND (porcentaje_descuento <= (100)::numeric))) |
| RN-069 | CHECK | — | ck_tipo_tarifa_limite: CHECK ((min_limite_cambio >= 0)) |

### `categoria_pasajero`

| ID | Mecanismo | Columnas | Restricción |
|---|---|---|---|
| RN-070 | PRIMARY KEY | categoria_id | pk_categoria_pasajero |
| RN-071 | UNIQUE | nombre | uq_categoria_pasajero_nombre |
| RN-072 | CHECK | — | ck_categoria_pasajero_cupo: CHECK (((cupo_por_corrida IS NULL) OR (cupo_por_corrida > 0))) |
| RN-073 | CHECK | — | ck_categoria_pasajero_descuento: CHECK (((porcentaje_descuento >= (0)::numeric) AND (porcentaje_descuento <= (100)::numeric))) |

### `tarifa`

| ID | Mecanismo | Columnas | Restricción |
|---|---|---|---|
| RN-074 | PRIMARY KEY | tarifa_id | pk_tarifa |
| RN-075 | FOREIGN KEY | terminal_origen_id → terminal.terminal_id | fk_tarifa_origen (ON DELETE NO ACTION) |
| RN-076 | FOREIGN KEY | terminal_destino_id → terminal.terminal_id | fk_tarifa_destino (ON DELETE NO ACTION) |
| RN-077 | FOREIGN KEY | marca_id → marca.marca_id | fk_tarifa_marca (ON DELETE NO ACTION) |
| RN-078 | UNIQUE | terminal_origen_id, terminal_destino_id, marca_id, vigencia_inicio | uq_tarifa_tramo_vigencia |
| RN-079 | CHECK | — | ck_tarifa_precio: CHECK ((precio_base > (0)::numeric)) |
| RN-080 | CHECK | — | ck_tarifa_terminales: CHECK ((terminal_origen_id <> terminal_destino_id)) |
| RN-081 | CHECK | — | ck_tarifa_vigencia: CHECK ((vigencia_fin >= vigencia_inicio)) |
| RN-082 | EXCLUDE | — | ex_tarifa_sin_traslape: EXCLUDE USING gist (terminal_origen_id WITH =, terminal_destino_id WITH =, marca_id WITH =, daterange(vigencia_inicio, vigencia_fin, '[]'::text) WITH &&) |

## 05 · Clientes y monedero

### `cliente`

| ID | Mecanismo | Columnas | Restricción |
|---|---|---|---|
| RN-083 | PRIMARY KEY | cliente_id | pk_cliente |
| RN-084 | UNIQUE | correo | uq_cliente_correo |
| RN-085 | CHECK | — | ck_cliente_celular: CHECK (((numero_celular)::text ~ '^[0-9]{10,15}$'::text)) |
| RN-086 | CHECK | — | ck_cliente_correo: CHECK (((correo)::text ~* '^[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}$'::text)) |

### `cuenta`

| ID | Mecanismo | Columnas | Restricción |
|---|---|---|---|
| RN-087 | PRIMARY KEY | cuenta_id | pk_cuenta |
| RN-088 | FOREIGN KEY | cliente_id → cliente.cliente_id | fk_cuenta_cliente (ON DELETE NO ACTION) |
| RN-089 | UNIQUE | cliente_id | uq_cuenta_cliente |
| RN-090 | CHECK | — | ck_cuenta_codigo_postal: CHECK (((codigo_postal IS NULL) OR ((codigo_postal)::text ~ '^[0-9]{5}$'::text))) |
| RN-091 | CHECK | — | ck_cuenta_fecha_nacimiento: CHECK (((fecha_nacimiento IS NULL) OR (fecha_nacimiento >= '1900-01-01'::date))) |
| RN-092 | CHECK | — | ck_cuenta_genero: CHECK (((genero IS NULL) OR ((genero)::text = ANY ((ARRAY['femenino'::character varying, 'masculino'::character varying, 'no_binario'::character varying, 'prefiero_no_decir'::character varying])::text[])))) |

### `saldo_max`

| ID | Mecanismo | Columnas | Restricción |
|---|---|---|---|
| RN-093 | PRIMARY KEY | saldo_max_id | pk_saldo_max |
| RN-094 | FOREIGN KEY | cuenta_id → cuenta.cuenta_id | fk_saldo_max_cuenta (ON DELETE NO ACTION) |
| RN-095 | UNIQUE | cuenta_id | uq_saldo_max_cuenta |
| RN-096 | CHECK | — | ck_saldo_max_saldo: CHECK ((saldo >= (0)::numeric)) |
| RN-097 | CHECK | — | ck_saldo_max_vigencia: CHECK ((fecha_vigencia >= (fecha_creacion)::date)) |

## 06 · Facturación

### `contribuyente`

| ID | Mecanismo | Columnas | Restricción |
|---|---|---|---|
| RN-098 | PRIMARY KEY | contribuyente_id | pk_contribuyente |
| RN-099 | FOREIGN KEY | cuenta_id → cuenta.cuenta_id | fk_contribuyente_cuenta (ON DELETE NO ACTION) |
| RN-100 | UNIQUE | cuenta_id, rfc | uq_contribuyente_cuenta_rfc |
| RN-101 | CHECK | — | ck_contribuyente_cp: CHECK (((codigo_postal)::text ~ '^[0-9]{5}$'::text)) |
| RN-102 | CHECK | — | ck_contribuyente_regimen: CHECK (((regimen_fiscal)::text ~ '^[0-9]{3}$'::text)) |
| RN-103 | CHECK | — | ck_contribuyente_rfc: CHECK (((rfc)::text ~ '^[A-ZÑ&]{3,4}[0-9]{6}[A-Z0-9]{3}$'::text)) |

### `factura`

| ID | Mecanismo | Columnas | Restricción |
|---|---|---|---|
| RN-104 | PRIMARY KEY | folio_factura | pk_factura |
| RN-105 | FOREIGN KEY | contribuyente_id → contribuyente.contribuyente_id | fk_factura_contribuyente (ON DELETE NO ACTION) |
| RN-106 | UNIQUE | uuid_sat | uq_factura_uuid |
| RN-107 | CHECK | — | ck_factura_cp: CHECK (((codigo_postal)::text ~ '^[0-9]{5}$'::text)) |
| RN-108 | CHECK | — | ck_factura_estatus: CHECK (((estatus)::text = ANY ((ARRAY['vigente'::character varying, 'cancelada'::character varying])::text[]))) |
| RN-109 | CHECK | — | ck_factura_importes: CHECK (((subtotal >= (0)::numeric) AND (impuestos >= (0)::numeric) AND (total = (subtotal + impuestos)))) |
| RN-110 | CHECK | — | ck_factura_regimen: CHECK (((regimen_fiscal)::text ~ '^[0-9]{3}$'::text)) |
| RN-111 | CHECK | — | ck_factura_rfc: CHECK (((rfc)::text ~ '^[A-ZÑ&]{3,4}[0-9]{6}[A-Z0-9]{3}$'::text)) |
| RN-112 | CHECK | — | ck_factura_total_positivo: CHECK ((total > (0)::numeric)) |
| RN-113 | CHECK | — | ck_factura_uuid_vigente: CHECK ((((estatus)::text = 'cancelada'::text) OR (uuid_sat IS NOT NULL))) |

## 07 · Venta, boletos y ledger

### `carrito_reservacion`

| ID | Mecanismo | Columnas | Restricción |
|---|---|---|---|
| RN-114 | PRIMARY KEY | reservacion_id | pk_carrito_reservacion |
| RN-115 | FOREIGN KEY | cliente_id → cliente.cliente_id | fk_carrito_reservacion_cliente (ON DELETE NO ACTION) |
| RN-116 | UNIQUE | clave_reservacion | uq_carrito_reservacion_clave |
| RN-117 | CHECK | — | ck_carrito_reservacion_canal: CHECK (((canal_venta)::text = ANY ((ARRAY['taquilla'::character varying, 'web'::character varying, 'app'::character varying])::text[]))) |
| RN-118 | CHECK | — | ck_carrito_reservacion_estado: CHECK (((estado)::text = ANY ((ARRAY['pendiente'::character varying, 'pagado'::character varying, 'expirado'::character varying, 'cancelado'::character varying])::text[]))) |
| RN-119 | CHECK | — | ck_carrito_reservacion_expira: CHECK (((expira_en > fecha_creacion) AND (expira_en <= (fecha_creacion + '02:00:00'::interval)))) |
| RN-120 | CHECK | — | ck_carrito_reservacion_total: CHECK ((total >= (0)::numeric)) |

### `detalle_carrito`

| ID | Mecanismo | Columnas | Restricción |
|---|---|---|---|
| RN-121 | PRIMARY KEY | detalle_id | pk_detalle_carrito |
| RN-122 | FOREIGN KEY | reservacion_id → carrito_reservacion.reservacion_id | fk_detalle_carrito_reservacion (ON DELETE NO ACTION) |
| RN-123 | FOREIGN KEY | tarifa_id → tarifa.tarifa_id | fk_detalle_carrito_tarifa (ON DELETE NO ACTION) |
| RN-124 | FOREIGN KEY | tipo_tarifa_id → tipo_tarifa.tipo_tarifa_id | fk_detalle_carrito_tipo_tarifa (ON DELETE NO ACTION) |
| RN-125 | FOREIGN KEY | categoria_id → categoria_pasajero.categoria_id | fk_detalle_carrito_categoria (ON DELETE NO ACTION) |
| RN-126 | CHECK | — | ck_detalle_carrito_estado: CHECK (((estado)::text = ANY ((ARRAY['pendiente'::character varying, 'pagado'::character varying, 'cancelado'::character varying, 'cambiado'::character varying])::text[]))) |
| RN-127 | CHECK | — | ck_detalle_carrito_precio: CHECK ((precio >= (0)::numeric)) |

### `detalle_disponibilidad`

| ID | Mecanismo | Columnas | Restricción |
|---|---|---|---|
| RN-128 | PRIMARY KEY | detalle_id, disponibilidad_id | pk_detalle_disponibilidad |
| RN-129 | FOREIGN KEY | detalle_id → detalle_carrito.detalle_id | fk_detalle_disponibilidad_detalle (ON DELETE CASCADE) |
| RN-130 | FOREIGN KEY | disponibilidad_id → disponibilidad.disponibilidad_id | fk_detalle_disponibilidad_disponibilidad (ON DELETE NO ACTION) |

### `pago`

| ID | Mecanismo | Columnas | Restricción |
|---|---|---|---|
| RN-131 | PRIMARY KEY | pago_id | pk_pago |
| RN-132 | FOREIGN KEY | reservacion_id → carrito_reservacion.reservacion_id | fk_pago_reservacion (ON DELETE NO ACTION) |
| RN-133 | CHECK | — | ck_pago_estado: CHECK (((estado)::text = ANY ((ARRAY['pendiente'::character varying, 'aprobado'::character varying, 'rechazado'::character varying, 'reembolsado'::character varying])::text[]))) |
| RN-134 | CHECK | — | ck_pago_metodo: CHECK (((metodo_pago)::text = ANY ((ARRAY['efectivo'::character varying, 'tarjeta_credito'::character varying, 'tarjeta_debito'::character varying, 'saldo_max'::character varying, 'transferencia'::character varying])::text[]))) |
| RN-135 | CHECK | — | ck_pago_monto: CHECK ((monto > (0)::numeric)) |
| RN-136 | CHECK | — | ck_pago_referencia_estado: CHECK (((((estado)::text = 'rechazado'::text) AND (referencia IS NULL)) OR (((estado)::text <> 'rechazado'::text) AND (referencia IS NOT NULL)))) |

### `boleto`

| ID | Mecanismo | Columnas | Restricción |
|---|---|---|---|
| RN-137 | PRIMARY KEY | boleto_id | pk_boleto |
| RN-138 | FOREIGN KEY | folio_factura → factura.folio_factura | fk_boleto_factura (ON DELETE NO ACTION) |
| RN-139 | FOREIGN KEY | detalle_id → detalle_carrito.detalle_id | fk_boleto_detalle (ON DELETE NO ACTION) |
| RN-140 | FOREIGN KEY | boleto_reemplazado_id → boleto.boleto_id | fk_boleto_reemplazado (ON DELETE NO ACTION) |
| RN-141 | UNIQUE | detalle_id | uq_boleto_detalle |
| RN-142 | UNIQUE | boleto_reemplazado_id | uq_boleto_reemplazado |
| RN-143 | CHECK | — | ck_boleto_estado: CHECK (((estado)::text = ANY ((ARRAY['vigente'::character varying, 'usado'::character varying, 'cancelado'::character varying, 'cambiado'::character varying])::text[]))) |
| RN-144 | CHECK | — | ck_boleto_reemplazo: CHECK (((boleto_reemplazado_id IS NULL) OR ((boleto_reemplazado_id)::text <> (boleto_id)::text))) |

### `cancelacion`

| ID | Mecanismo | Columnas | Restricción |
|---|---|---|---|
| RN-145 | PRIMARY KEY | cancelacion_id | pk_cancelacion |
| RN-146 | FOREIGN KEY | boleto_id → boleto.boleto_id | fk_cancelacion_boleto (ON DELETE NO ACTION) |
| RN-147 | UNIQUE | boleto_id | uq_cancelacion_boleto |
| RN-148 | CHECK | — | ck_cancelacion_estado: CHECK (((estado_reembolso)::text = ANY ((ARRAY['pendiente'::character varying, 'abonado'::character varying, 'reembolsado'::character varying, 'rechazado'::character varying])::text[]))) |
| RN-149 | CHECK | — | ck_cancelacion_monto: CHECK ((monto_reembolso >= (0)::numeric)) |

### `detalle_saldo_max`

| ID | Mecanismo | Columnas | Restricción |
|---|---|---|---|
| RN-150 | PRIMARY KEY | detalle_saldo_id | pk_detalle_saldo_max |
| RN-151 | FOREIGN KEY | cancelacion_id → cancelacion.cancelacion_id | fk_detalle_saldo_max_cancelacion (ON DELETE NO ACTION) |
| RN-152 | FOREIGN KEY | saldo_max_id → saldo_max.saldo_max_id | fk_detalle_saldo_max_saldo (ON DELETE NO ACTION) |
| RN-153 | FOREIGN KEY | pago_id → pago.pago_id | fk_detalle_saldo_max_pago (ON DELETE NO ACTION) |
| RN-154 | CHECK | — | ck_detalle_saldo_max_monto: CHECK ((monto > (0)::numeric)) |
| RN-155 | CHECK | — | ck_detalle_saldo_max_tipo: CHECK (((((tipo_movimiento)::text = 'abono'::text) AND (cancelacion_id IS NOT NULL) AND (pago_id IS NULL)) OR (((tipo_movimiento)::text = 'cargo'::text) AND (pago_id IS NOT NULL) AND (cancelacion_id IS NULL)))) |
