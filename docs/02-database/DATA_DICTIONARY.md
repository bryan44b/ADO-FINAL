# Diccionario de datos — ADO-FINAL

> Generado automáticamente desde `pg_catalog` / `information_schema` de la base **ado_final**
> (PostgreSQL 18.7 (Debian 18.7-1.pgdg13+5)) el 2026-12-11.
> Si el esquema cambia, se regenera con `node database/scripts/generate_docs.mjs`.
> Los volúmenes son los medidos en el entorno local de desarrollo.

**Convenciones de sensibilidad:** `DATO PERSONAL` (información de personas),
`SECRETO` (nunca se documenta su valor), `DATO FISCAL`, `DATO OPERATIVO`.


## 01 · Geografía, rutas y terminales

### `estado`

Catálogo de entidades federativas donde la empresa opera terminales.

- **Módulo:** 01 · Geografía, rutas y terminales
- **Volumen medido:** 16 registros
- **Llave primaria:** `estado_id`
- **Llaves foráneas:** —
- **Índices:** 3 · **CHECK:** 0 · **UNIQUE:** 2

| Columna | Descripción | Tipo | Nulabilidad | Default | Relación | Ejemplo sintético | Sensibilidad |
|---|---|---|---|---|---|---|---|
| `estado_id` | Identificador del estado | `integer` | NOT NULL | — | PK | `1` | — |
| `nombre` | Nombre del registro | `character varying(32)` | NOT NULL | — | UNIQUE | `texto` | DATO PERSONAL |
| `codigo_estado` | Clave corta del estado | `character varying(4)` | NOT NULL | — | UNIQUE | `texto` | — |

### `ciudad`

Ciudades de cada estado; ubicación de las terminales.

- **Módulo:** 01 · Geografía, rutas y terminales
- **Volumen medido:** 310 registros
- **Llave primaria:** `ciudad_id`
- **Llaves foráneas:** `estado_id`→`estado.estado_id`
- **Índices:** 2 · **CHECK:** 0 · **UNIQUE:** 1

| Columna | Descripción | Tipo | Nulabilidad | Default | Relación | Ejemplo sintético | Sensibilidad |
|---|---|---|---|---|---|---|---|
| `ciudad_id` | Identificador de la ciudad | `integer` | NOT NULL | — | PK | `1` | — |
| `nombre` | Nombre del registro | `character varying(80)` | NOT NULL | — | UNIQUE | `texto` | DATO PERSONAL |
| `estado_id` | Identificador del estado | `integer` | NOT NULL | — | FK → estado.estado_id | `1` | — |

### `terminal`

Puntos de venta y abordaje con dirección y ciudad.

- **Módulo:** 01 · Geografía, rutas y terminales
- **Volumen medido:** 394 registros
- **Llave primaria:** `terminal_id`
- **Llaves foráneas:** `ciudad_id`→`ciudad.ciudad_id`
- **Índices:** 2 · **CHECK:** 0 · **UNIQUE:** 1

| Columna | Descripción | Tipo | Nulabilidad | Default | Relación | Ejemplo sintético | Sensibilidad |
|---|---|---|---|---|---|---|---|
| `terminal_id` | Identificador de la terminal | `integer` | NOT NULL | — | PK | `1` | — |
| `nombre` | Nombre del registro | `character varying(50)` | NOT NULL | — | UNIQUE | `texto` | DATO PERSONAL |
| `direccion` | Dirección física de la terminal | `text` | NOT NULL | — | — | `texto` | DATO OPERATIVO |
| `ciudad_id` | Identificador de la ciudad | `integer` | NOT NULL | — | FK → ciudad.ciudad_id | `1` | — |

### `ruta`

Nombre comercial de un recorrido (origen múltiple, con escalas).

- **Módulo:** 01 · Geografía, rutas y terminales
- **Volumen medido:** 5,516 registros
- **Llave primaria:** `ruta_id`
- **Llaves foráneas:** —
- **Índices:** 1 · **CHECK:** 0 · **UNIQUE:** 0

| Columna | Descripción | Tipo | Nulabilidad | Default | Relación | Ejemplo sintético | Sensibilidad |
|---|---|---|---|---|---|---|---|
| `ruta_id` | Identificador de la ruta | `integer` | NOT NULL | — | PK | `1` | — |
| `nombre` | Nombre del registro | `character varying(100)` | NOT NULL | — | — | `texto` | DATO PERSONAL |

### `tramo`

Segmento ordenado entre dos terminales consecutivas de una ruta; es la unidad de venta de asiento.

- **Módulo:** 01 · Geografía, rutas y terminales
- **Volumen medido:** 5,890 registros
- **Llave primaria:** `tramo_id`
- **Llaves foráneas:** `ruta_id`→`ruta.ruta_id`, `terminal_origen_id`→`terminal.terminal_id`, `terminal_destino_id`→`terminal.terminal_id`
- **Índices:** 4 · **CHECK:** 3 · **UNIQUE:** 3

| Columna | Descripción | Tipo | Nulabilidad | Default | Relación | Ejemplo sintético | Sensibilidad |
|---|---|---|---|---|---|---|---|
| `tramo_id` | Identificador del tramo | `integer` | NOT NULL | — | PK | `1` | — |
| `ruta_id` | Identificador de la ruta | `integer` | NOT NULL | — | FK → ruta.ruta_id | `1` | — |
| `terminal_origen_id` | Terminal de salida del tramo | `integer` | NOT NULL | — | FK → terminal.terminal_id | `1` | — |
| `terminal_destino_id` | Terminal de llegada del tramo | `integer` | NOT NULL | — | FK → terminal.terminal_id | `1` | — |
| `secuencia` | Orden del tramo dentro de la ruta | `smallint` | NOT NULL | — | UNIQUE | `1` | — |
| `min_salida` | Minutos desde la salida de la corrida | `integer` | NOT NULL | — | — | `1` | — |
| `min_llegada` | Minutos desde la salida de la corrida hasta el destino | `integer` | NOT NULL | — | — | `1` | — |

## 02 · Flota, corridas y asientos

### `marca`

Línea comercial y clase de servicio (Lujo, Ejecutivo, Primera, Económico).

- **Módulo:** 02 · Flota, corridas y asientos
- **Volumen medido:** 4 registros
- **Llave primaria:** `marca_id`
- **Llaves foráneas:** —
- **Índices:** 2 · **CHECK:** 1 · **UNIQUE:** 1

| Columna | Descripción | Tipo | Nulabilidad | Default | Relación | Ejemplo sintético | Sensibilidad |
|---|---|---|---|---|---|---|---|
| `marca_id` | Identificador de la marca | `integer` | NOT NULL | — | PK | `1` | — |
| `nombre` | Nombre del registro | `character varying(50)` | NOT NULL | — | UNIQUE | `texto` | DATO PERSONAL |
| `clase_servicio` | Clase de servicio ofrecida | `character varying(30)` | NOT NULL | — | — | `texto` | — |

### `amenidad`

Catálogo de servicios a bordo.

- **Módulo:** 02 · Flota, corridas y asientos
- **Volumen medido:** 18 registros
- **Llave primaria:** `amenidad_id`
- **Llaves foráneas:** —
- **Índices:** 2 · **CHECK:** 0 · **UNIQUE:** 1

| Columna | Descripción | Tipo | Nulabilidad | Default | Relación | Ejemplo sintético | Sensibilidad |
|---|---|---|---|---|---|---|---|
| `amenidad_id` | Identificador de la amenidad | `integer` | NOT NULL | — | PK | `1` | — |
| `nombre` | Nombre del registro | `character varying(50)` | NOT NULL | — | UNIQUE | `texto` | DATO PERSONAL |

### `marca_amenidad`

Asociación muchos-a-muchos entre marcas y amenidades.

- **Módulo:** 02 · Flota, corridas y asientos
- **Volumen medido:** 33 registros
- **Llave primaria:** `marca_id, amenidad_id`
- **Llaves foráneas:** `marca_id`→`marca.marca_id`, `amenidad_id`→`amenidad.amenidad_id`
- **Índices:** 1 · **CHECK:** 0 · **UNIQUE:** 0

| Columna | Descripción | Tipo | Nulabilidad | Default | Relación | Ejemplo sintético | Sensibilidad |
|---|---|---|---|---|---|---|---|
| `marca_id` | Identificador de la marca | `integer` | NOT NULL | — | PK | `1` | — |
| `amenidad_id` | Identificador de la amenidad | `integer` | NOT NULL | — | PK | `1` | — |

### `autobus`

Unidad física de la flota, con matrícula, modelo y capacidad.

- **Módulo:** 02 · Flota, corridas y asientos
- **Volumen medido:** 8,500 registros
- **Llave primaria:** `autobus_id`
- **Llaves foráneas:** `marca_id`→`marca.marca_id`
- **Índices:** 2 · **CHECK:** 3 · **UNIQUE:** 1

| Columna | Descripción | Tipo | Nulabilidad | Default | Relación | Ejemplo sintético | Sensibilidad |
|---|---|---|---|---|---|---|---|
| `autobus_id` | Identificador de la unidad | `integer` | NOT NULL | — | PK | `1` | — |
| `marca_id` | Identificador de la marca | `integer` | NOT NULL | — | FK → marca.marca_id | `1` | — |
| `matricula` | Matrícula de la unidad | `character varying(10)` | NOT NULL | — | UNIQUE | `texto` | — |
| `modelo` | Modelo de la unidad | `character varying(50)` | NOT NULL | — | — | `texto` | — |
| `numero_asientos` | Capacidad de la unidad | `smallint` | NOT NULL | — | — | `1` | — |
| `estado_autobus` | Estado operativo de la unidad | `character varying(20)` | NOT NULL | `'activo'::character varying` | — | `texto` | — |

### `corrida`

Salida concreta de una unidad por una ruta, con fecha/hora, andén y puerta.

- **Módulo:** 02 · Flota, corridas y asientos
- **Volumen medido:** 93,947 registros
- **Llave primaria:** `corrida_id`
- **Llaves foráneas:** `autobus_id`→`autobus.autobus_id`, `ruta_id`→`ruta.ruta_id`
- **Índices:** 1 · **CHECK:** 5 · **UNIQUE:** 0

| Columna | Descripción | Tipo | Nulabilidad | Default | Relación | Ejemplo sintético | Sensibilidad |
|---|---|---|---|---|---|---|---|
| `corrida_id` | Identificador de la corrida | `integer` | NOT NULL | — | PK | `1` | — |
| `autobus_id` | Identificador de la unidad | `integer` | NOT NULL | — | FK → autobus.autobus_id | `1` | — |
| `ruta_id` | Identificador de la ruta | `integer` | NOT NULL | — | FK → ruta.ruta_id | `1` | — |
| `fecha_hora_salida` | Fecha y hora de salida | `timestamp without time zone` | NOT NULL | — | — | `2026-12-14 08:30:00` | — |
| `tipo_corrida` | Directo o de paso | `character varying(20)` | NOT NULL | — | — | `texto` | — |
| `estado` | Estado del registro | `character varying(20)` | NOT NULL | `'programada'::character varying` | — | `texto` | — |
| `anden` | Andén de salida | `smallint` | NOT NULL | — | — | `1` | — |
| `puerta` | Puerta de abordaje | `smallint` | NOT NULL | — | — | `1` | — |

### `asiento`

Asientos materializados por corrida, numerados de forma única.

- **Módulo:** 02 · Flota, corridas y asientos
- **Volumen medido:** 3,618,441 registros
- **Llave primaria:** `asiento_id`
- **Llaves foráneas:** `corrida_id`→`corrida.corrida_id`
- **Índices:** 2 · **CHECK:** 0 · **UNIQUE:** 1

| Columna | Descripción | Tipo | Nulabilidad | Default | Relación | Ejemplo sintético | Sensibilidad |
|---|---|---|---|---|---|---|---|
| `asiento_id` | Identificador del asiento | `integer` | NOT NULL | — | PK | `1` | — |
| `corrida_id` | Identificador de la corrida | `integer` | NOT NULL | — | FK → corrida.corrida_id | `1` | — |
| `numero_asiento` | Número visible del asiento | `character varying(4)` | NOT NULL | — | UNIQUE | `texto` | — |

### `disponibilidad`

Estado (libre/bloqueado/vendido) de cada asiento en cada tramo, con expiración de bloqueo.

- **Módulo:** 02 · Flota, corridas y asientos
- **Volumen medido:** 3,969,413 registros
- **Llave primaria:** `disponibilidad_id`
- **Llaves foráneas:** `asiento_id`→`asiento.asiento_id`, `tramo_id`→`tramo.tramo_id`
- **Índices:** 2 · **CHECK:** 2 · **UNIQUE:** 1

| Columna | Descripción | Tipo | Nulabilidad | Default | Relación | Ejemplo sintético | Sensibilidad |
|---|---|---|---|---|---|---|---|
| `disponibilidad_id` | Identificador de la fila de disponibilidad | `integer` | NOT NULL | — | PK | `1` | — |
| `asiento_id` | Identificador del asiento | `integer` | NOT NULL | — | FK → asiento.asiento_id | `1` | — |
| `tramo_id` | Identificador del tramo | `integer` | NOT NULL | — | FK → tramo.tramo_id | `1` | — |
| `estado` | Estado del registro | `character varying(20)` | NOT NULL | `'libre'::character varying` | — | `texto` | — |
| `bloqueo_expira` | Momento en que expira el bloqueo temporal | `timestamp without time zone` | NULL | — | — | `2026-12-14 08:30:00` | — |

## 03 · Personal y conductores

### `empleado`

Personal de la empresa asignado a una terminal.

- **Módulo:** 03 · Personal y conductores
- **Volumen medido:** 11,392 registros
- **Llave primaria:** `empleado_id`
- **Llaves foráneas:** `terminal_id`→`terminal.terminal_id`
- **Índices:** 2 · **CHECK:** 1 · **UNIQUE:** 1

| Columna | Descripción | Tipo | Nulabilidad | Default | Relación | Ejemplo sintético | Sensibilidad |
|---|---|---|---|---|---|---|---|
| `empleado_id` | Identificador del empleado | `integer` | NOT NULL | — | PK | `1` | — |
| `nombre` | Nombre del registro | `character varying(60)` | NOT NULL | — | — | `texto` | DATO PERSONAL |
| `apellido_paterno` | Apellido paterno | `character varying(60)` | NOT NULL | — | — | `texto` | DATO PERSONAL |
| `apellido_materno` | Apellido materno | `character varying(60)` | NULL | — | — | `texto` | DATO PERSONAL |
| `tipo_empleado` | Puesto del empleado | `character varying(30)` | NOT NULL | — | UNIQUE | `texto` | — |
| `terminal_id` | Identificador de la terminal | `integer` | NOT NULL | — | FK → terminal.terminal_id | `1` | — |

### `conductor`

Subtipo de empleado con licencia y estado operativo; se apoya en llave compuesta para impedir que un no conductor se registre como conductor.

- **Módulo:** 03 · Personal y conductores
- **Volumen medido:** 6,915 registros
- **Llave primaria:** `empleado_id`
- **Llaves foráneas:** `empleado_id`→`empleado.empleado_id`, `empleado_id`→`empleado.empleado_id`, `tipo_empleado`→`empleado.tipo_empleado`
- **Índices:** 2 · **CHECK:** 1 · **UNIQUE:** 1

| Columna | Descripción | Tipo | Nulabilidad | Default | Relación | Ejemplo sintético | Sensibilidad |
|---|---|---|---|---|---|---|---|
| `empleado_id` | Identificador del empleado | `integer` | NOT NULL | — | PK | `1` | — |
| `tipo_empleado` | Puesto del empleado | `character varying(30)` | NULL | `'conductor'::character varying` | FK → empleado.tipo_empleado | `texto` | — |
| `numero_licencia` | Número de licencia del conductor | `character varying(50)` | NOT NULL | — | UNIQUE | `texto` | DATO PERSONAL |
| `vencimiento_licencia` | Vigencia de la licencia | `date` | NOT NULL | — | — | `2026-12-14 08:30:00` | — |
| `estado_actual` | Estado operativo del conductor | `character varying(30)` | NOT NULL | `'disponible'::character varying` | — | `texto` | — |

### `corrida_conductor`

Asignación de conductores titulares y de relevo a cada corrida.

- **Módulo:** 03 · Personal y conductores
- **Volumen medido:** 142,135 registros
- **Llave primaria:** `corrida_id, empleado_id`
- **Llaves foráneas:** `corrida_id`→`corrida.corrida_id`, `empleado_id`→`conductor.empleado_id`
- **Índices:** 2 · **CHECK:** 1 · **UNIQUE:** 0

| Columna | Descripción | Tipo | Nulabilidad | Default | Relación | Ejemplo sintético | Sensibilidad |
|---|---|---|---|---|---|---|---|
| `corrida_id` | Identificador de la corrida | `integer` | NOT NULL | — | PK | `1` | — |
| `empleado_id` | Identificador del empleado | `integer` | NOT NULL | — | PK | `1` | — |
| `rol` | Titular o relevo en la corrida | `character varying(20)` | NOT NULL | `'titular'::character varying` | — | `texto` | — |

## 04 · Tarifas y descuentos

### `tipo_tarifa`

Modalidad de compra: descuento, cancelabilidad y límite de cambio.

- **Módulo:** 04 · Tarifas y descuentos
- **Volumen medido:** 6 registros
- **Llave primaria:** `tipo_tarifa_id`
- **Llaves foráneas:** —
- **Índices:** 2 · **CHECK:** 2 · **UNIQUE:** 1

| Columna | Descripción | Tipo | Nulabilidad | Default | Relación | Ejemplo sintético | Sensibilidad |
|---|---|---|---|---|---|---|---|
| `tipo_tarifa_id` | Identificador del tipo de tarifa | `integer` | NOT NULL | — | PK | `1` | — |
| `nombre` | Nombre del registro | `character varying(50)` | NOT NULL | — | UNIQUE | `texto` | DATO PERSONAL |
| `porcentaje_descuento` | Descuento aplicable (0-100) | `numeric(5,2)` | NOT NULL | `0` | — | `1250.00` | — |
| `cancelable` | Indica si la tarifa permite cancelación | `boolean` | NOT NULL | `true` | — | `true` | — |
| `min_limite_cambio` | Minutos mínimos antes de la salida para cancelar/cambiar | `integer` | NOT NULL | `0` | — | `1` | — |

### `categoria_pasajero`

Tipo de pasajero, descuento aplicable, cupo por corrida y si ocupa asiento.

- **Módulo:** 04 · Tarifas y descuentos
- **Volumen medido:** 9 registros
- **Llave primaria:** `categoria_id`
- **Llaves foráneas:** —
- **Índices:** 2 · **CHECK:** 2 · **UNIQUE:** 1

| Columna | Descripción | Tipo | Nulabilidad | Default | Relación | Ejemplo sintético | Sensibilidad |
|---|---|---|---|---|---|---|---|
| `categoria_id` | Identificador de la categoría de pasajero | `integer` | NOT NULL | — | PK | `1` | — |
| `nombre` | Nombre del registro | `character varying(50)` | NOT NULL | — | UNIQUE | `texto` | DATO PERSONAL |
| `porcentaje_descuento` | Descuento aplicable (0-100) | `numeric(5,2)` | NOT NULL | `0` | — | `1250.00` | — |
| `cupo_por_corrida` | Cupo por corrida (NULL = sin límite) | `smallint` | NULL | — | — | `1` | — |
| `ocupa_asiento` | Indica si la categoría consume asiento | `boolean` | NOT NULL | `true` | — | `true` | — |

### `tarifa`

Precio base por par origen/destino y marca, con vigencia y prohibición de traslapes.

- **Módulo:** 04 · Tarifas y descuentos
- **Volumen medido:** 25,200 registros
- **Llave primaria:** `tarifa_id`
- **Llaves foráneas:** `terminal_origen_id`→`terminal.terminal_id`, `terminal_destino_id`→`terminal.terminal_id`, `marca_id`→`marca.marca_id`
- **Índices:** 3 · **CHECK:** 3 · **UNIQUE:** 1

| Columna | Descripción | Tipo | Nulabilidad | Default | Relación | Ejemplo sintético | Sensibilidad |
|---|---|---|---|---|---|---|---|
| `tarifa_id` | Identificador de la tarifa aplicada | `integer` | NOT NULL | — | PK | `1` | — |
| `terminal_origen_id` | Terminal de salida del tramo | `integer` | NOT NULL | — | FK → terminal.terminal_id | `1` | — |
| `terminal_destino_id` | Terminal de llegada del tramo | `integer` | NOT NULL | — | FK → terminal.terminal_id | `1` | — |
| `marca_id` | Identificador de la marca | `integer` | NOT NULL | — | FK → marca.marca_id | `1` | — |
| `precio_base` | Precio base sin descuentos | `numeric(10,2)` | NOT NULL | — | — | `1250.00` | — |
| `vigencia_inicio` | Inicio de vigencia de la tarifa | `date` | NOT NULL | — | UNIQUE | `2026-12-14 08:30:00` | — |
| `vigencia_fin` | Fin de vigencia de la tarifa | `date` | NOT NULL | — | — | `2026-12-14 08:30:00` | — |

## 05 · Clientes y monedero

### `cliente`

Persona que compra boletos, identificada por correo y celular.

- **Módulo:** 05 · Clientes y monedero
- **Volumen medido:** 2,000 registros
- **Llave primaria:** `cliente_id`
- **Llaves foráneas:** —
- **Índices:** 2 · **CHECK:** 2 · **UNIQUE:** 1

| Columna | Descripción | Tipo | Nulabilidad | Default | Relación | Ejemplo sintético | Sensibilidad |
|---|---|---|---|---|---|---|---|
| `cliente_id` | Identificador del cliente | `integer` | NOT NULL | — | PK | `1` | — |
| `correo` | Correo electrónico de contacto | `character varying(100)` | NOT NULL | — | UNIQUE | `cliente0001@example.com` | DATO PERSONAL |
| `numero_celular` | Celular de contacto | `character varying(15)` | NOT NULL | — | — | `5512345678` | DATO PERSONAL |

### `cuenta`

Cuenta registrada opcional, con datos de perfil y hash de contraseña.

- **Módulo:** 05 · Clientes y monedero
- **Volumen medido:** 1,400 registros
- **Llave primaria:** `cuenta_id`
- **Llaves foráneas:** `cliente_id`→`cliente.cliente_id`
- **Índices:** 2 · **CHECK:** 3 · **UNIQUE:** 1

| Columna | Descripción | Tipo | Nulabilidad | Default | Relación | Ejemplo sintético | Sensibilidad |
|---|---|---|---|---|---|---|---|
| `cuenta_id` | Identificador de la cuenta | `integer` | NOT NULL | — | PK | `1` | — |
| `cliente_id` | Identificador del cliente | `integer` | NOT NULL | — | FK → cliente.cliente_id | `1` | — |
| `nombre` | Nombre del registro | `character varying(60)` | NOT NULL | — | — | `texto` | DATO PERSONAL |
| `apellidos` | Apellidos del titular | `character varying(100)` | NOT NULL | — | — | `texto` | — |
| `fecha_nacimiento` | Fecha de nacimiento | `date` | NULL | — | — | `2026-12-14 08:30:00` | DATO PERSONAL |
| `genero` | Género declarado | `character varying(20)` | NULL | — | — | `texto` | — |
| `codigo_postal` | Código postal | `character varying(10)` | NULL | — | — | `01000` | — |
| `password_hash` | Hash de contraseña (Argon2id/bcrypt) | `text` | NOT NULL | — | — | `$argon2id$v=19$m=…` | SECRETO |

### `saldo_max`

Monedero electrónico de una cuenta con saldo y vigencia.

- **Módulo:** 05 · Clientes y monedero
- **Volumen medido:** 840 registros
- **Llave primaria:** `saldo_max_id`
- **Llaves foráneas:** `cuenta_id`→`cuenta.cuenta_id`
- **Índices:** 2 · **CHECK:** 2 · **UNIQUE:** 1

| Columna | Descripción | Tipo | Nulabilidad | Default | Relación | Ejemplo sintético | Sensibilidad |
|---|---|---|---|---|---|---|---|
| `saldo_max_id` | Identificador del monedero | `integer` | NOT NULL | — | PK | `1` | — |
| `cuenta_id` | Identificador de la cuenta | `integer` | NOT NULL | — | FK → cuenta.cuenta_id | `1` | — |
| `saldo` | Saldo disponible | `numeric(10,2)` | NOT NULL | `0` | — | `1250.00` | — |
| `nip_hash` | Hash del NIP del monedero | `text` | NOT NULL | — | — | `$argon2id$v=19$m=…` | SECRETO |
| `fecha_creacion` | Fecha de creación del registro | `timestamp without time zone` | NOT NULL | `CURRENT_TIMESTAMP` | — | `2026-12-14 08:30:00` | — |
| `fecha_vigencia` | Vigencia del monedero | `date` | NOT NULL | — | — | `2026-12-14 08:30:00` | — |

## 06 · Facturación

### `contribuyente`

Perfil fiscal de una cuenta para facturación.

- **Módulo:** 06 · Facturación
- **Volumen medido:** 50 registros
- **Llave primaria:** `contribuyente_id`
- **Llaves foráneas:** `cuenta_id`→`cuenta.cuenta_id`
- **Índices:** 2 · **CHECK:** 3 · **UNIQUE:** 1

| Columna | Descripción | Tipo | Nulabilidad | Default | Relación | Ejemplo sintético | Sensibilidad |
|---|---|---|---|---|---|---|---|
| `contribuyente_id` | Identificador del contribuyente | `integer` | NOT NULL | — | PK | `1` | — |
| `cuenta_id` | Identificador de la cuenta | `integer` | NOT NULL | — | FK → cuenta.cuenta_id | `1` | — |
| `rfc` | RFC validado estructuralmente | `character varying(13)` | NOT NULL | — | UNIQUE | `XAXX010101000` | DATO FISCAL |
| `razon_social` | Razón social o nombre fiscal | `character varying(150)` | NOT NULL | — | — | `texto` | DATO FISCAL |
| `regimen_fiscal` | Clave de régimen fiscal (3 dígitos) | `character varying(5)` | NOT NULL | — | — | `texto` | — |
| `uso_cfdi` | Uso del CFDI | `character varying(5)` | NOT NULL | — | — | `texto` | — |
| `codigo_postal` | Código postal | `character varying(10)` | NOT NULL | — | — | `01000` | — |
| `correo` | Correo electrónico de contacto | `character varying(100)` | NOT NULL | — | — | `cliente0001@example.com` | DATO PERSONAL |

### `factura`

Comprobante CFDI simulado con folio, UUID y montos.

- **Módulo:** 06 · Facturación
- **Volumen medido:** 2,000 registros
- **Llave primaria:** `folio_factura`
- **Llaves foráneas:** `contribuyente_id`→`contribuyente.contribuyente_id`
- **Índices:** 2 · **CHECK:** 7 · **UNIQUE:** 1

| Columna | Descripción | Tipo | Nulabilidad | Default | Relación | Ejemplo sintético | Sensibilidad |
|---|---|---|---|---|---|---|---|
| `folio_factura` | Folio del comprobante | `character varying(20)` | NOT NULL | — | PK | `FAC-002001` | — |
| `uuid_sat` | UUID del comprobante (simulado, no timbrado) | `uuid` | NULL | — | UNIQUE | `00000000-0000-4000-8000-000000000000` | — |
| `contribuyente_id` | Identificador del contribuyente | `integer` | NOT NULL | — | FK → contribuyente.contribuyente_id | `1` | — |
| `rfc` | RFC validado estructuralmente | `character varying(13)` | NOT NULL | — | — | `XAXX010101000` | DATO FISCAL |
| `razon_social` | Razón social o nombre fiscal | `character varying(150)` | NOT NULL | — | — | `texto` | DATO FISCAL |
| `regimen_fiscal` | Clave de régimen fiscal (3 dígitos) | `character varying(5)` | NOT NULL | — | — | `texto` | — |
| `uso_cfdi` | Uso del CFDI | `character varying(5)` | NOT NULL | — | — | `texto` | — |
| `codigo_postal` | Código postal | `character varying(10)` | NOT NULL | — | — | `01000` | — |
| `subtotal` | Subtotal antes de impuestos | `numeric(10,2)` | NOT NULL | — | — | `1250.00` | — |
| `impuestos` | Impuestos trasladados | `numeric(10,2)` | NOT NULL | — | — | `1250.00` | — |
| `total` | Importe total | `numeric(10,2)` | NOT NULL | — | — | `1250.00` | — |
| `fecha` | Fecha de emisión | `timestamp without time zone` | NOT NULL | `CURRENT_TIMESTAMP` | — | `2026-12-14 08:30:00` | — |
| `estatus` | Estatus de la factura | `character varying(30)` | NOT NULL | `'vigente'::character varying` | — | `texto` | — |

## 07 · Venta, boletos y ledger

### `carrito_reservacion`

Carrito de compra con clave, expiración y total.

- **Módulo:** 07 · Venta, boletos y ledger
- **Volumen medido:** 2,500 registros
- **Llave primaria:** `reservacion_id`
- **Llaves foráneas:** `cliente_id`→`cliente.cliente_id`
- **Índices:** 2 · **CHECK:** 4 · **UNIQUE:** 1

| Columna | Descripción | Tipo | Nulabilidad | Default | Relación | Ejemplo sintético | Sensibilidad |
|---|---|---|---|---|---|---|---|
| `reservacion_id` | Identificador de la reservación | `integer` | NOT NULL | — | PK | `1` | — |
| `cliente_id` | Identificador del cliente | `integer` | NOT NULL | — | FK → cliente.cliente_id | `1` | — |
| `clave_reservacion` | Clave pública de la reservación | `character varying(10)` | NOT NULL | — | UNIQUE | `A1B2C3D4E5` | — |
| `fecha_creacion` | Fecha de creación del registro | `timestamp without time zone` | NOT NULL | `CURRENT_TIMESTAMP` | — | `2026-12-14 08:30:00` | — |
| `expira_en` | Expiración del bloqueo/carrito | `timestamp without time zone` | NOT NULL | — | — | `2026-12-14 08:30:00` | — |
| `total` | Importe total | `numeric(10,2)` | NOT NULL | `0` | — | `1250.00` | — |
| `estado` | Estado del registro | `character varying(20)` | NOT NULL | `'pendiente'::character varying` | — | `texto` | — |
| `canal_venta` | Canal de venta (taquilla, web, app) | `character varying(20)` | NOT NULL | — | — | `texto` | — |

### `detalle_carrito`

Pasajero dentro de un carrito con tarifa, categoría y precio congelado.

- **Módulo:** 07 · Venta, boletos y ledger
- **Volumen medido:** 4,316 registros
- **Llave primaria:** `detalle_id`
- **Llaves foráneas:** `reservacion_id`→`carrito_reservacion.reservacion_id`, `tarifa_id`→`tarifa.tarifa_id`, `tipo_tarifa_id`→`tipo_tarifa.tipo_tarifa_id`, `categoria_id`→`categoria_pasajero.categoria_id`
- **Índices:** 1 · **CHECK:** 2 · **UNIQUE:** 0

| Columna | Descripción | Tipo | Nulabilidad | Default | Relación | Ejemplo sintético | Sensibilidad |
|---|---|---|---|---|---|---|---|
| `detalle_id` | Identificador del detalle | `integer` | NOT NULL | — | PK | `1` | — |
| `reservacion_id` | Identificador de la reservación | `integer` | NOT NULL | — | FK → carrito_reservacion.reservacion_id | `1` | — |
| `tarifa_id` | Identificador de la tarifa aplicada | `integer` | NOT NULL | — | FK → tarifa.tarifa_id | `1` | — |
| `tipo_tarifa_id` | Identificador del tipo de tarifa | `integer` | NOT NULL | — | FK → tipo_tarifa.tipo_tarifa_id | `1` | — |
| `categoria_id` | Identificador de la categoría de pasajero | `integer` | NOT NULL | — | FK → categoria_pasajero.categoria_id | `1` | — |
| `nombre_pasajero` | Nombre del pasajero | `character varying(60)` | NOT NULL | — | — | `texto` | DATO PERSONAL |
| `apellidos_pasajero` | Apellidos del pasajero | `character varying(100)` | NOT NULL | — | — | `texto` | DATO PERSONAL |
| `precio` | Precio congelado al momento de la compra | `numeric(10,2)` | NOT NULL | — | — | `1250.00` | — |
| `seguro` | Indica si incluye seguro | `boolean` | NOT NULL | `false` | — | `true` | — |
| `estado` | Estado del registro | `character varying(20)` | NOT NULL | `'pendiente'::character varying` | — | `texto` | — |

### `detalle_disponibilidad`

Asiento(s) y tramo(s) que ocupa cada pasajero.

- **Módulo:** 07 · Venta, boletos y ledger
- **Volumen medido:** 5,271 registros
- **Llave primaria:** `detalle_id, disponibilidad_id`
- **Llaves foráneas:** `detalle_id`→`detalle_carrito.detalle_id`, `disponibilidad_id`→`disponibilidad.disponibilidad_id`
- **Índices:** 1 · **CHECK:** 0 · **UNIQUE:** 0

| Columna | Descripción | Tipo | Nulabilidad | Default | Relación | Ejemplo sintético | Sensibilidad |
|---|---|---|---|---|---|---|---|
| `detalle_id` | Identificador del detalle | `integer` | NOT NULL | — | PK | `1` | — |
| `disponibilidad_id` | Identificador de la fila de disponibilidad | `integer` | NOT NULL | — | PK | `1` | — |

### `pago`

Intento de pago de una reservación con método, referencia y estado.

- **Módulo:** 07 · Venta, boletos y ledger
- **Volumen medido:** 2,621 registros
- **Llave primaria:** `pago_id`
- **Llaves foráneas:** `reservacion_id`→`carrito_reservacion.reservacion_id`
- **Índices:** 1 · **CHECK:** 4 · **UNIQUE:** 0

| Columna | Descripción | Tipo | Nulabilidad | Default | Relación | Ejemplo sintético | Sensibilidad |
|---|---|---|---|---|---|---|---|
| `pago_id` | Identificador del pago | `integer` | NOT NULL | — | PK | `1` | — |
| `reservacion_id` | Identificador de la reservación | `integer` | NOT NULL | — | FK → carrito_reservacion.reservacion_id | `1` | — |
| `metodo_pago` | Método utilizado | `character varying(30)` | NOT NULL | — | — | `texto` | — |
| `monto` | Importe del movimiento | `numeric(10,2)` | NOT NULL | — | — | `1250.00` | — |
| `referencia` | Referencia externa o clave de idempotencia | `character varying(50)` | NULL | — | — | `WEB-2501` | — |
| `fecha_hora` | Marca temporal del evento | `timestamp without time zone` | NOT NULL | `CURRENT_TIMESTAMP` | — | `2026-12-14 08:30:00` | — |
| `estado` | Estado del registro | `character varying(20)` | NOT NULL | `'pendiente'::character varying` | — | `texto` | — |

### `boleto`

Boleto emitido para un pasajero; su detalle es único y puede facturarse.

- **Módulo:** 07 · Venta, boletos y ledger
- **Volumen medido:** 4,180 registros
- **Llave primaria:** `boleto_id`
- **Llaves foráneas:** `folio_factura`→`factura.folio_factura`, `detalle_id`→`detalle_carrito.detalle_id`, `boleto_reemplazado_id`→`boleto.boleto_id`
- **Índices:** 3 · **CHECK:** 2 · **UNIQUE:** 2

| Columna | Descripción | Tipo | Nulabilidad | Default | Relación | Ejemplo sintético | Sensibilidad |
|---|---|---|---|---|---|---|---|
| `boleto_id` | Folio del boleto | `character varying(20)` | NOT NULL | — | PK | `BOL-20260004181` | — |
| `folio_factura` | Folio del comprobante | `character varying(20)` | NULL | — | FK → factura.folio_factura | `FAC-002001` | — |
| `detalle_id` | Identificador del detalle | `integer` | NOT NULL | — | FK → detalle_carrito.detalle_id | `1` | — |
| `boleto_reemplazado_id` | Boleto que reemplaza, si hubo cambio | `character varying(20)` | NULL | — | FK → boleto.boleto_id | `texto` | — |
| `estado` | Estado del registro | `character varying(20)` | NOT NULL | `'vigente'::character varying` | — | `texto` | — |
| `fecha_emision` | Fecha de emisión del boleto | `timestamp without time zone` | NOT NULL | `CURRENT_TIMESTAMP` | — | `2026-12-14 08:30:00` | — |

### `cancelacion`

Cancelación de un boleto con monto y estado del reembolso.

- **Módulo:** 07 · Venta, boletos y ledger
- **Volumen medido:** 412 registros
- **Llave primaria:** `cancelacion_id`
- **Llaves foráneas:** `boleto_id`→`boleto.boleto_id`
- **Índices:** 2 · **CHECK:** 2 · **UNIQUE:** 1

| Columna | Descripción | Tipo | Nulabilidad | Default | Relación | Ejemplo sintético | Sensibilidad |
|---|---|---|---|---|---|---|---|
| `cancelacion_id` | Identificador de la cancelación | `integer` | NOT NULL | — | PK | `1` | — |
| `boleto_id` | Folio del boleto | `character varying(20)` | NOT NULL | — | FK → boleto.boleto_id | `BOL-20260004181` | — |
| `fecha_cancelacion` | Fecha de la cancelación | `timestamp without time zone` | NOT NULL | `CURRENT_TIMESTAMP` | — | `2026-12-14 08:30:00` | — |
| `motivo` | Motivo declarado | `text` | NULL | — | — | `texto` | — |
| `monto_reembolso` | Monto reembolsado | `numeric(10,2)` | NOT NULL | `0` | — | `1250.00` | — |
| `estado_reembolso` | Estado del reembolso | `character varying(20)` | NOT NULL | `'pendiente'::character varying` | — | `texto` | — |

### `detalle_saldo_max`

Ledger de movimientos del monedero: abonos por cancelación y cargos por pago.

- **Módulo:** 07 · Venta, boletos y ledger
- **Volumen medido:** 428 registros
- **Llave primaria:** `detalle_saldo_id`
- **Llaves foráneas:** `cancelacion_id`→`cancelacion.cancelacion_id`, `saldo_max_id`→`saldo_max.saldo_max_id`, `pago_id`→`pago.pago_id`
- **Índices:** 3 · **CHECK:** 2 · **UNIQUE:** 0

| Columna | Descripción | Tipo | Nulabilidad | Default | Relación | Ejemplo sintético | Sensibilidad |
|---|---|---|---|---|---|---|---|
| `detalle_saldo_id` | Identificador del movimiento | `integer` | NOT NULL | — | PK | `1` | — |
| `cancelacion_id` | Identificador de la cancelación | `integer` | NULL | — | FK → cancelacion.cancelacion_id | `1` | — |
| `saldo_max_id` | Identificador del monedero | `integer` | NOT NULL | — | FK → saldo_max.saldo_max_id | `1` | — |
| `pago_id` | Identificador del pago | `integer` | NULL | — | FK → pago.pago_id | `1` | — |
| `tipo_movimiento` | abono o cargo | `character varying(20)` | NOT NULL | — | — | `texto` | — |
| `monto` | Importe del movimiento | `numeric(10,2)` | NOT NULL | — | — | `1250.00` | — |
| `fecha_hora` | Marca temporal del evento | `timestamp without time zone` | NOT NULL | `CURRENT_TIMESTAMP` | — | `2026-12-14 08:30:00` | — |
| `descripcion` | Descripción libre del movimiento | `text` | NULL | — | — | `texto` | — |
