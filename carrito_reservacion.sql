-- =====================================================================
-- BD ADO | Datos de ejemplo: CARRITO_RESERVACION (500 registros)
-- Módulo 6: Venta (1 de 6)
-- Depende de: cliente.sql (clientes 1 a 2000) y, de forma opcional pero recomendada,
--             factura.sql + contribuyente + cuenta (para ligar los carritos 1-100 con FAC-000001 a FAC-000100).
-- Orden de carga del módulo: carrito_reservacion -> detalle_carrito -> detalle_disponibilidad
--                            -> pago -> boleto -> cancelacion
--
-- Reglas usadas (determinísticas, sin random):
--   * Fecha de corte de los datos: 2026-12-07 00:00 (los carritos "pendiente" están vigentes a esa hora).
--   * Carritos 1 a 100: son los que se facturan. El cliente es el dueño del contribuyente de la
--     factura FAC-0000nn y la fecha de creación es 1 día (más unas horas) antes de la fecha de esa factura.
--     Si no existen factura/contribuyente/cuenta, usan un cliente de relleno y una fecha calculada.
--   * Carritos 101 a 496: se reparten del 11 de noviembre al 6 de diciembre de 2026, para que
--     todos compren dentro de los 90 días previos a las corridas (14 dic 2026 - 28 feb 2027).
--     Las facturas FAC-000001 a FAC-000100 (y con ellas los carritos 1 a 100) van del 12 de
--     noviembre al 6 de diciembre por la misma razón. (La combinación origen-destino-marca con la
--     primera corrida más tardía sale el 2027-02-08; 90 días antes es el 10 de noviembre.)
--       - expirado (no se pagó a tiempo): los múltiplos de 12.
--       - pagado: el resto.
--   * Carritos 497 a 500: pendiente (se crearon minutos antes del corte y aún no expiran).
--   * expira_en = fecha_creacion + 30 minutos (ventana para pagar).
--   * canal_venta: 35 % taquilla, 35 % web, 30 % app.
--   * total queda en 0; lo calcula detalle_carrito.sql al sumar los precios de cada pasajero.
--   * El estado 'cancelado' NO se carga aquí: lo asigna cancelacion.sql cuando se cancelan todos
--     los boletos de un carrito.
-- Si el script se ejecuta dos veces, falla por llave primaria (no duplica datos).
-- Para repetir la carga del módulo completo (borra todo lo que dependa del carrito):
--     TRUNCATE carrito_reservacion RESTART IDENTITY CASCADE;
--     UPDATE disponibilidad SET estado = 'libre', bloqueo_expira = NULL WHERE estado <> 'libre';
-- =====================================================================

SET client_encoding = 'UTF8';

BEGIN;

INSERT INTO carrito_reservacion
    (reservacion_id, cliente_id, clave_reservacion, fecha_creacion, expira_en, total, estado, canal_venta)
SELECT  b.n,
        b.cliente_id,
        b.clave,
        b.creacion,
        b.creacion + INTERVAL '30 minutes',
        0,
        b.estado,
        b.canal
FROM (
    SELECT  g.n,
            COALESCE(fx.cliente_id, ((g.n * 37) % 2000) + 1)                       AS cliente_id,
            UPPER(SUBSTR(MD5('ADO-RES-' || g.n), 1, 6)) || LPAD(g.n::text, 4, '0') AS clave,
            CASE
                WHEN g.n >= 497
                    THEN TIMESTAMP '2026-12-07 00:00:00' - ((501 - g.n) * INTERVAL '4 minutes')
                WHEN fx.fecha IS NOT NULL
                    THEN fx.fecha - INTERVAL '1 day' - ((g.n % 6) * INTERVAL '1 hour')
                ELSE TIMESTAMP '2026-11-11 12:00:00'
                     + ((g.n - 101) * INTERVAL '90 minutes')
                     + (((g.n * 37) % 47) * INTERVAL '1 minute')
            END                                                                    AS creacion,
            CASE
                WHEN g.n >= 497     THEN 'pendiente'
                WHEN g.n <= 100     THEN 'pagado'
                WHEN g.n % 12 = 0   THEN 'expirado'
                ELSE 'pagado'
            END                                                                    AS estado,
            CASE
                WHEN g.n % 20 < 7   THEN 'taquilla'
                WHEN g.n % 20 < 14  THEN 'web'
                ELSE 'app'
            END                                                                    AS canal
    FROM generate_series(1, 500) AS g(n)
    LEFT JOIN (
        SELECT f.folio_factura, f.fecha, cu.cliente_id
        FROM factura f
        JOIN contribuyente co ON co.contribuyente_id = f.contribuyente_id
        JOIN cuenta cu        ON cu.cuenta_id        = co.cuenta_id
    ) fx ON fx.folio_factura = 'FAC-' || LPAD(g.n::text, 6, '0')
        AND g.n <= 100
) b
ORDER BY b.n;

-- Ajusta el contador de IDENTITY para los siguientes registros
SELECT setval(pg_get_serial_sequence('carrito_reservacion', 'reservacion_id'),
              (SELECT MAX(reservacion_id) FROM carrito_reservacion));

COMMIT;

-- Verificación
SELECT COUNT(*) AS total_carritos FROM carrito_reservacion;                              -- 500
SELECT estado, COUNT(*) FROM carrito_reservacion GROUP BY estado ORDER BY estado;        -- expirado ~33, pagado ~463, pendiente 4
SELECT canal_venta, COUNT(*) FROM carrito_reservacion GROUP BY canal_venta ORDER BY 1;
-- Los carritos 1-100 deben tener como cliente al dueño de la factura (debe dar 0 si existen factura/contribuyente/cuenta)
SELECT COUNT(*) AS carritos_sin_factura_ligada
FROM carrito_reservacion cr
WHERE cr.reservacion_id <= 100
  AND NOT EXISTS (SELECT 1
                  FROM factura f
                  JOIN contribuyente co ON co.contribuyente_id = f.contribuyente_id
                  JOIN cuenta cu        ON cu.cuenta_id = co.cuenta_id
                  WHERE f.folio_factura = 'FAC-' || LPAD(cr.reservacion_id::text, 6, '0')
                    AND cu.cliente_id = cr.cliente_id);
SELECT * FROM carrito_reservacion ORDER BY reservacion_id LIMIT 10;
