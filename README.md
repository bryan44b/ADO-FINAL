# ADO-FINAL — Base de Datos PostgreSQL 18

Base de datos relacional para la operación integral de autotransporte de pasajeros (**ADO**), compuesta por **30 tablas**, **restricciones nativas en PostgreSQL 18 sin triggers** (`0` sentencias `CREATE TRIGGER`), datos operativos consistentes y scripts automatizados de carga y verificación.

---

## Requisitos Previos

- **PostgreSQL 18** (probado en `18.6`) con la extensión estándar **`btree_gist`** disponible (incluida en la distribución oficial de PostgreSQL; `00_ado_database.sql` ejecuta `CREATE EXTENSION IF NOT EXISTS btree_gist;`).
- Cliente **`psql`** en el `PATH` (o ruta explícita en `-PsqlPath`).
- Credenciales configuradas mediante la variable de entorno **`PGPASSWORD`** o archivo `.pgpass` (no se almacenan contraseñas fijas en los scripts).
- PowerShell 5.1 o PowerShell 7+ (opcional, para ejecutar `cargar_ado.ps1`).

---

## Arquitectura de las 30 Tablas (7 Módulos)

| # | Módulo | Tablas | Descripción |
|---|---|---|---|
| 1 | **Geografía y Rutas** | `estado`, `ciudad`, `terminal`, `ruta`, `tramo` | Catálogo de estados, ciudades, terminales, rutas y tramos ordenados por secuencia y tiempos. |
| 2 | **Flota y Corridas** | `marca`, `amenidad`, `marca_amenidad`, `autobus`, `corrida`, `asiento`, `disponibilidad` | Marcas comerciales, amenidades, flota de autobuses (`1..8500`), corridas programadas, asientos y disponibilidad por tramo. |
| 3 | **Personal y Conductores** | `empleado`, `conductor`, `corrida_conductor` | Personal operativo por terminal (`conductor`, `taquillero`, `supervisor`, `mecanico`, `administrativo`), subtipo conductor y asignación titular/relevo. |
| 4 | **Tarifas** | `tipo_tarifa`, `categoria_pasajero`, `tarifa` | Modalidades de tarifa, descuentos por categoría y matriz de precios base vigentes sin traslapes. |
| 5 | **Clientes y Monedero** | `cliente`, `cuenta`, `saldo_max` | Clientes compradores, cuentas registradas opcionales y monedero electrónico Saldo Max. |
| 6 | **Facturación (CFDI)** | `contribuyente`, `factura` | Perfiles fiscales de clientes y comprobantes CFDI con UUID del SAT. |
| 7 | **Venta, Boletos y Ledger** | `carrito_reservacion`, `detalle_carrito`, `detalle_disponibilidad`, `pago`, `boleto`, `cancelacion`, `detalle_saldo_max` | Flujo transaccional de carritos, ocupación de asientos, pagos, emisión de boletos, cancelaciones y movimientos (`abono`/`cargo`) del monedero. |

---

## Resolución del Orden de Carga (Tabla 22 vs Tabla 27)

En `00_ado_database.sql`, la numeración documental coloca a `carrito_reservacion` como **Tabla 22** y a `contribuyente` / `factura` como **Tablas 26 y 27**. Sin embargo, si se ejecutan los archivos `.sql` en orden estrictamente numérico, la carga falla por la siguiente dependencia cruzada en los scripts de población:

1. `contribuyente.sql` (26) y `factura.sql` (27) dependen únicamente de `cuenta` (20) — **no tienen ninguna llave foránea hacia las tablas 22–25**.
2. `carrito_reservacion.sql` (22) consulta `factura` + `contribuyente` + `cuenta` mediante `LEFT JOIN` para asignar `cliente_id` y `fecha_creacion` coherentes a los carritos que respaldan facturas.
3. `boleto.sql` (28) referencia `factura (folio_factura)` mediante llave foránea (`fk_boleto_factura`) y actualiza importes en `factura`.

Por lo tanto, el orden limpio de carga en **7 etapas** (implementado en `cargar_ado.sql`) carga `contribuyente.sql` y `factura.sql` **después de `saldo_max.sql` y antes de `carrito_reservacion.sql`**:

1. **Esquema**: `00_ado_database.sql`
2. **Geografía y Rutas**: `estado.sql` → `ciudad.sql` → `terminal.sql` → `ruta.sql` → `tramo.sql`
3. **Flota y Corridas**: `marca.sql` → `amenidad.sql` → `marca_amenidad.sql` → `autobus.sql` → `corrida.sql` → `asiento.sql` → `disponibilidad.sql`
4. **Personal**: `empleado.sql` → `conductor.sql` → `corrida_conductor.sql`
5. **Tarifas, Clientes, Monedero y Facturación**: `tipo_tarifa.sql` → `categoria_pasajero.sql` → `tarifa.sql` → `cliente.sql` → `cuenta.sql` → `saldo_max.sql` → `contribuyente.sql` → `factura.sql`
6. **Ventas, Boletos, Cancelaciones y Movimientos Saldo Max**: `carrito_reservacion.sql` → `detalle_carrito.sql` → `detalle_disponibilidad.sql` → `pago.sql` → `boleto.sql` → `cancelacion.sql` → `detalle_saldo_max.sql`
7. **Verificación** *(opcional/automática si existe)*: `99_verificacion.sql`

---

## IDs Explícitos y Sincronización de Secuencias (`setval`)

Para garantizar determinismo referencial con `tarifa.sql`, `corrida.sql` y `marca_amenidad.sql` ante recargas o inserciones posteriores:

- `marca.sql` define explícitamente `marca_id` (`1..4`).
- `amenidad.sql` define explícitamente `amenidad_id` (`1..18`) usando `ON CONFLICT DO NOTHING` sin objetivo fijo para evitar colisiones tanto por llave primaria como por `uq_amenidad_nombre`.
- `autobus.sql` define explícitamente `autobus_id` (`1..8500`).
- Los tres scripts sincronizan su secuencia `IDENTITY` antes de `COMMIT;` mediante:
  ```sql
  SELECT setval(pg_get_serial_sequence('<tabla>', '<pk>'), COALESCE((SELECT MAX(<pk>) FROM <tabla>), 1));
  ```

---

## Restricciones Nativas en PostgreSQL (Sin Triggers)

El repositorio mantiene **0 triggers** y **0 funciones PL/pgSQL**. Todas las reglas de integridad estructural se aplican nativamente en `00_ado_database.sql`:

| # | Tabla(s) | Restricción Nativa | Regla Garantizada |
|---|---|---|---|
| 1 | `tramo` | `uq_tramo_destino UNIQUE (ruta_id, terminal_destino_id)` | Sin destinos repetidos dentro de una misma ruta. |
| 2 | `marca` | `ck_marca_clase CHECK (clase_servicio IN ('Lujo', 'Ejecutivo', 'Primera', 'Económico'))` | Clases de servicio válidas. |
| 3 | `autobus` | `ck_autobus_asientos CHECK (numero_asientos BETWEEN 15 AND 60)`, `ck_autobus_matricula CHECK (matricula ~ '^[A-Z0-9-]{6,10}$')` | Capacidad física realista y formato de matrícula. |
| 4 | `corrida` | `ck_corrida_puerta_anden CHECK (puerta = (anden + 3) / 4)` | Correspondencia entera exacta entre andén y puerta de abordar. |
| 5 | `disponibilidad` | `ck_disponibilidad_bloqueo CHECK ((estado = 'bloqueado' AND bloqueo_expira IS NOT NULL) OR (estado <> 'bloqueado' AND bloqueo_expira IS NULL))` | Expiración de bloqueo obligatoria solo cuando `estado = 'bloqueado'`. |
| 6 | `corrida_conductor` | Índice único parcial `uq_corrida_conductor_titular ON corrida_conductor (corrida_id) WHERE (rol = 'titular')` | Máximo un conductor titular por corrida. |
| 7 | `tarifa` | `ck_tarifa_precio CHECK (precio_base > 0)` + `ex_tarifa_sin_traslape EXCLUDE USING gist (terminal_origen_id WITH =, terminal_destino_id WITH =, marca_id WITH =, daterange(vigencia_inicio, vigencia_fin, '[]') WITH &&)` | Precio positivo y cero traslapes de vigencia por origen/destino/marca (requiere `btree_gist`). |
| 8 | `cliente`, `cuenta` | `ck_cliente_correo`, `ck_cliente_celular` (`10–15` dígitos), `ck_cuenta_fecha_nacimiento` (`>= 1900-01-01`), `ck_cuenta_codigo_postal` (`5` dígitos) | Integridad de contacto y datos demográficos. |
| 9 | `saldo_max` | `ck_saldo_max_vigencia CHECK (fecha_vigencia >= fecha_creacion::date)` | Vigencia igual o posterior a la fecha de creación. |
| 10 | `carrito_reservacion` | `ck_carrito_reservacion_expira CHECK (expira_en > fecha_creacion AND expira_en <= fecha_creacion + INTERVAL '2 hours')` | Ventana de expiración positiva y acotada a 2 horas. |
| 11 | `pago` | `ck_pago_referencia_estado CHECK ((estado = 'rechazado' AND referencia IS NULL) OR (estado <> 'rechazado' AND referencia IS NOT NULL))` | Referencia obligatoria salvo en pagos rechazados. |
| 12 | `contribuyente`, `factura` | Regex RFC SAT (`^[A-ZÑ&]{3,4}[0-9]{6}[A-Z0-9]{3}$`), `regimen_fiscal` (3 dígitos), `codigo_postal` (5 dígitos); en `factura`: `total > 0` y `ck_factura_uuid_vigente CHECK (estatus = 'cancelada' OR uuid_sat IS NOT NULL)` | Datos fiscales válidos y `uuid_sat` obligatorio en facturas `'vigente'` (nota: se usa `estatus = 'cancelada' OR uuid_sat IS NOT NULL` porque en lógica SQL es el equivalente correcto a `estatus <> 'cancelada' => uuid_sat IS NOT NULL`). |
| 13 | `detalle_saldo_max` | `ck_detalle_saldo_max_tipo` mutuamente excluyente (`abono` ↔ `cancelacion_id`, `cargo` ↔ `pago_id`) + índices únicos parciales `uq_detalle_saldo_max_cancelacion` y `uq_detalle_saldo_max_pago` | Imposibilidad de duplicar abonos o cargos por la misma operación. |
| 14 | `empleado`, `conductor` | `uq_empleado_id_tipo UNIQUE (empleado_id, tipo_empleado)` en `empleado`; columna generada `tipo_empleado VARCHAR(30) GENERATED ALWAYS AS ('conductor') STORED` + `fk_conductor_empleado_tipo FOREIGN KEY (empleado_id, tipo_empleado) REFERENCES empleado (empleado_id, tipo_empleado) ON DELETE CASCADE` | Garantía nativa de subtipo: solo empleados con `tipo_empleado = 'conductor'` pueden existir en `conductor`. |

---

## Cómo Ejecutar la Carga y Verificación

### Opción 1: Script PowerShell (`cargar_ado.ps1`)

Defina su contraseña en `PGPASSWORD` (sin escribirla en archivos del repositorio) y ejecute:

```powershell
$env:PGPASSWORD = '<su_contrasena_postgres>'
.\cargar_ado.ps1 -DbHost localhost -Port 5432 -Database ado_final -User postgres -CreateDatabase
```

Si PowerShell bloquea la ejecución de scripts locales por política de ejecución (`Restricted`), ejecútelo con `-ExecutionPolicy Bypass`:

```powershell
powershell -ExecutionPolicy Bypass -File .\cargar_ado.ps1 -DbHost localhost -Port 5432 -Database ado_final -User postgres -CreateDatabase
```

`cargar_ado.ps1` detecta automáticamente si `99_verificacion.sql` existe para ejecutar la etapa `[7/7]`; si aún no está presente (o si se pasa `-SkipVerification`), omite `[7/7]` limpiamente tras completar las etapas 1–6:

```powershell
.\cargar_ado.ps1 -DbHost localhost -Port 5432 -Database ado_final -User postgres -SkipVerification
```

### Opción 2: Directamente con `psql`

```powershell
$env:PGPASSWORD = '<su_contrasena_postgres>'
psql -h localhost -p 5432 -U postgres -d postgres -v ON_ERROR_STOP=1 -c "CREATE DATABASE ado_final WITH ENCODING 'UTF8' TEMPLATE template0;"
psql -h localhost -p 5432 -U postgres -d ado_final -v ON_ERROR_STOP=1 -f cargar_ado.sql
```

Al ejecutarse desde la carpeta del repositorio, `cargar_ado.sql` detecta automáticamente si `99_verificacion.sql` existe. Para omitir explícitamente la etapa `[7/7]` desde `psql`, pase `-v skip_verificacion=1` o `-v run_verificacion=0`:

```powershell
psql -h localhost -p 5432 -U postgres -d ado_final -v ON_ERROR_STOP=1 -v skip_verificacion=1 -f cargar_ado.sql
# o bien:
psql -h localhost -p 5432 -U postgres -d ado_final -v ON_ERROR_STOP=1 -v run_verificacion=0 -f cargar_ado.sql
```

### Verificación Posterior

Para re-ejecutar únicamente la verificación integral entre tablas:

```powershell
psql -h localhost -p 5432 -U postgres -d ado_final -v ON_ERROR_STOP=1 -f 99_verificacion.sql
```

---

## Pruebas y Reportes

- `99_verificacion.sql`: Consultas de auditoría entre tablas (0 violaciones en reglas de negocio).
- `tests/`: Pruebas independientes de flujo operativo, transacciones (`ROLLBACK`) y pruebas negativas contra las restricciones nativas.
- `REPORTE_CORROBORACION_WEB.md`: Resultados de corroboración pública contra `ado.com.mx`.
- `REPORTE_PRUEBAS.md`: Evidencia de carga limpia, ejecución de `99_verificacion.sql`, pruebas E2E y pruebas negativas en PostgreSQL 18.

### Ejecutar la suite de pruebas

```powershell
$env:PGPASSWORD = '<su_contrasena_postgres>'
powershell -ExecutionPolicy Bypass -File .\tests\run_tests.ps1 -Database ado_final -Mode Full
```

Todas las pruebas se ejecutan dentro de transacciones con `ROLLBACK`; el runner verifica que 14 tablas clave queden sin cambios.
