# Orden de carga y dependencias — ADO-FINAL

## 1. Por qué el orden no es el numérico

La numeración documental del proyecto coloca `carrito_reservacion` como tabla 22 y
`factura` como tabla 27. Ejecutar en ese orden falla porque:

1. `contribuyente.sql` y `factura.sql` dependen solo de `cuenta` (20).
2. `carrito_reservacion.sql` hace `LEFT JOIN` con `factura` y `contribuyente` para asignar
   `cliente_id` y `fecha_creacion` coherentes a los carritos que respaldan facturas.
3. `boleto.sql` referencia `factura(folio_factura)` mediante `fk_boleto_factura`.

Por eso `cargar_ado.sql` carga **facturación antes de los carritos**, en 7 etapas.

## 2. Etapas (implementadas en `cargar_ado.sql`)

| Etapa | Archivos |
|---|---|
| 1 · Esquema | `00_ado_database.sql` |
| 2 · Geografía | `estado` → `ciudad` → `terminal` → `ruta` → `tramo` |
| 3 · Flota | `marca` → `amenidad` → `marca_amenidad` → `autobus` → `corrida` → `asiento` → `disponibilidad` |
| 4 · Personal | `empleado` → `conductor` → `corrida_conductor` |
| 5 · Tarifas/clientes/facturación | `tipo_tarifa` → `categoria_pasajero` → `tarifa` → `cliente` → `cuenta` → `saldo_max` → `contribuyente` → `factura` |
| 6 · Ventas | `carrito_reservacion` → `detalle_carrito` → `detalle_disponibilidad` → `pago` → `boleto` → `cancelacion` → `detalle_saldo_max` |
| 7 · Verificación | `99_verificacion.sql` |

## 3. Grafo de dependencias

```mermaid
flowchart LR
  estado --> ciudad --> terminal
  terminal --> tramo
  ruta --> tramo
  marca --> autobus --> corrida
  ruta --> corrida
  corrida --> asiento --> disponibilidad
  tramo --> disponibilidad
  terminal --> empleado --> conductor
  corrida --> corrida_conductor
  conductor --> corrida_conductor
  terminal --> tarifa
  marca --> tarifa
  cliente --> cuenta --> saldo_max
  cuenta --> contribuyente --> factura
  cliente --> carrito_reservacion
  tarifa --> detalle_carrito
  carrito_reservacion --> detalle_carrito --> detalle_disponibilidad
  disponibilidad --> detalle_disponibilidad
  carrito_reservacion --> pago
  detalle_carrito --> boleto
  factura --> boleto
  boleto --> cancelacion
  cancelacion --> detalle_saldo_max
  pago --> detalle_saldo_max
  saldo_max --> detalle_saldo_max
```

## 4. Qué pasa si se altera el orden

| Alteración | Efecto |
|---|---|
| Cargar `carrito_reservacion.sql` antes de `factura.sql` | `LEFT JOIN factura` no encuentra la tabla; los carritos quedan sin `cliente_id` coherente o la carga falla |
| Cargar `boleto.sql` antes de `factura.sql` | Viola `fk_boleto_factura` (SQLSTATE `23503`) |
| Cargar `detalle_carrito.sql` antes de `tarifa.sql` | Viola `fk_detalle_carrito_tarifa` |
| Cargar `disponibilidad.sql` antes de `asiento.sql` / `tramo.sql` | Viola FKs `fk_disponibilidad_asiento` / `fk_disponibilidad_tramo` |
| Cargar `detalle_saldo_max.sql` antes de `pago.sql` / `cancelacion.sql` | Viola `fk_detalle_saldo_max_pago` / `_cancelacion` |

Todas las cargas corren con `ON_ERROR_STOP=1`: ante el primer error, `psql` aborta y no deja
la base en un estado intermedio (los scripts de datos usan transacción propia).

## 5. Recuperación ante fallo de carga

```bash
# 1. Diagnóstico: ¿qué tablas tienen datos?
psql -d ado_final -c "SELECT relname, n_live_tup FROM pg_stat_user_tables ORDER BY n_live_tup DESC;"

# 2. Recarga completa (el esquema se recrea; los datos se reinsertan)
./scripts/load_database.sh ado_final

# 3. Alternativa: restaurar el último respaldo verificado
./scripts/restore-database.sh backups/ado_final_<fecha>.dump ado_final_recovery
```

> `00_ado_database.sql` ejecuta `DROP TABLE … CASCADE`. Es **destructivo por diseño** del script
> original: nunca debe ejecutarse sobre una base con datos que no estén respaldados.

## 6. Tiempos medidos

| Operación | Tiempo |
|---|---|
| Carga completa (esquema + 30 scripts + verificación) | **2 min 03 s** |
| `ANALYZE` completo | ~40 s |
| Respaldo `pg_dump -Fc -Z9` | 36 MB, ~50 s |
| Restauración en base independiente | ~2 min |
