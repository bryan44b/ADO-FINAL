-- #####################################################################
-- SCRIPT MAESTRO DE CARGA - BASE DE DATOS ADO-FINAL (PostgreSQL 18)
-- Ejecuta 1 script de esquema, 30 scripts de datos y opcionalmente
-- 99_verificacion.sql en el orden exacto de dependencias (7 etapas),
-- resolviendo el orden de carga entre la tabla 22 (carrito_reservacion)
-- y la tabla 27 (factura).
--
-- Uso:
--   psql -v ON_ERROR_STOP=1 -h localhost -p 5432 -U postgres -d ado_final -f cargar_ado.sql
--   psql -v ON_ERROR_STOP=1 -v skip_verificacion=1 -h localhost -p 5432 -U postgres -d ado_final -f cargar_ado.sql
--   psql -v ON_ERROR_STOP=1 -v run_verificacion=0 -h localhost -p 5432 -U postgres -d ado_final -f cargar_ado.sql
-- #####################################################################

\set ON_ERROR_STOP on
\encoding UTF8
SET client_encoding = 'UTF8';

\echo '=== [1/7] Creando esquema (30 tablas, btree_gist, restricciones nativas, 0 triggers) ==='
\ir 00_ado_database.sql

\echo '=== [2/7] Cargando geografia y rutas ==='
\ir estado.sql
\ir ciudad.sql
\ir terminal.sql
\ir ruta.sql
\ir tramo.sql

\echo '=== [3/7] Cargando flota, corridas, asientos y disponibilidad ==='
\ir marca.sql
\ir amenidad.sql
\ir marca_amenidad.sql
\ir autobus.sql
\ir corrida.sql
\ir asiento.sql
\ir disponibilidad.sql

\echo '=== [4/7] Cargando personal y asignacion de conductores ==='
\ir empleado.sql
\ir conductor.sql
\ir corrida_conductor.sql

\echo '=== [5/7] Cargando tarifas, clientes, monedero y facturacion (antes de carritos) ==='
\ir tipo_tarifa.sql
\ir categoria_pasajero.sql
\ir tarifa.sql
\ir cliente.sql
\ir cuenta.sql
\ir saldo_max.sql
\ir contribuyente.sql
\ir factura.sql

\echo '=== [6/7] Cargando ventas, pagos, boletos, cancelaciones y movimientos Saldo Max ==='
\ir carrito_reservacion.sql
\ir detalle_carrito.sql
\ir detalle_disponibilidad.sql
\ir pago.sql
\ir boleto.sql
\ir cancelacion.sql
\ir detalle_saldo_max.sql

\if :{?skip_verificacion}
    \if :skip_verificacion
        \set run_verificacion 0
    \endif
\endif
\if :{?run_verificacion}
\else
    \set run_verificacion `if exist 99_verificacion.sql (echo 1) else (echo 0)`
\endif

\if :run_verificacion
    \echo '=== [7/7] Ejecutando verificacion integral entre tablas ==='
    \ir 99_verificacion.sql
    \echo '=== Carga y verificacion de ADO-FINAL completadas exitosamente ==='
\else
    \echo '=== [7/7] Omitiendo 99_verificacion.sql (no existe aun o verificacion omitida) ==='
    \echo '=== Carga de ADO-FINAL (etapas 1-6) completada exitosamente ==='
\endif
