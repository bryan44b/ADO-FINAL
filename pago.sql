-- =====================================================================
-- BD ADO | Datos de ejemplo: PAGO
-- Módulo 6: Venta (4 de 6)
-- Depende de: carrito_reservacion.sql y detalle_carrito.sql (para que total ya esté calculado).
--
-- Reglas usadas (determinísticas, sin random):
--   * Carritos 'pagado': un pago 'aprobado' por el total del carrito.
--       - Método principal según canal:
--           taquilla  -> efectivo 50 %, tarjeta_debito 30 %, tarjeta_credito 20 %
--           web / app -> tarjeta_credito 50 %, tarjeta_debito 35 %, transferencia 15 %
--       - Pago dividido: en taquilla, carritos con id%11 = 0 y total >= 400 se pagan con dos pagos
--         aprobados (50 % en efectivo y el resto con tarjeta_debito).
--       - Reintento: carritos con id%17 = 5 pagados con tarjeta tuvieron antes un pago 'rechazado'
--         por el mismo monto (la tarjeta se rechazó y el pago se completó minutos después).
--   * Carritos 'expirado': la mitad (id par) tiene un pago 'rechazado' (nunca se completó la compra).
--   * Carritos 'pendiente' de web/app: un pago 'pendiente' por transferencia (aún sin confirmar).
--   * Todos los pagos caen dentro de los 30 minutos de vigencia del carrito.
--   * No se usa el método 'saldo_max': esos pagos requieren su cargo en detalle_saldo_max
--     (monedero), que pertenece a otro módulo.
--   * referencia: efectivo 'TAQ-nnnnnn', tarjeta 'AUT-nnnnnn', transferencia 'SPEI-nnnnnnnnnn';
--     los pagos rechazados no llevan referencia.
--   * cancelacion.sql pasa a 'reembolsado' los pagos de los carritos cuyos boletos se cancelan todos.
-- Si el script se ejecuta dos veces, falla por llave primaria (no duplica datos).
-- Para repetir la carga:  TRUNCATE pago RESTART IDENTITY CASCADE;
-- =====================================================================

SET client_encoding = 'UTF8';

BEGIN;

INSERT INTO pago (pago_id, reservacion_id, metodo_pago, monto, referencia, fecha_hora, estado)
SELECT  y.pago_id,
        y.reservacion_id,
        y.metodo_pago,
        y.monto,
        CASE
            WHEN y.estado = 'rechazado'            THEN NULL
            WHEN y.metodo_pago = 'efectivo'        THEN 'TAQ-'  || LPAD(((y.pago_id * 7919) % 1000000)::text, 6, '0')
            WHEN y.metodo_pago = 'transferencia'   THEN 'SPEI-' || LPAD(((y.pago_id * 104729) % 10000000000)::text, 10, '0')
            ELSE                                        'AUT-'  || LPAD(((y.pago_id * 7919) % 1000000)::text, 6, '0')
        END,
        y.fecha_hora,
        y.estado
FROM (
    SELECT  ROW_NUMBER() OVER (ORDER BY x.reservacion_id, x.orden) AS pago_id,
            x.reservacion_id, x.metodo_pago, x.monto, x.fecha_hora, x.estado
    FROM (
        WITH c0 AS (
            SELECT cr.reservacion_id AS rid,
                   cr.canal_venta    AS canal,
                   cr.estado         AS estado_carrito,
                   cr.total,
                   cr.fecha_creacion AS creacion,
                   ((cr.reservacion_id * 17 + 3) % 100) AS m
            FROM carrito_reservacion cr
            WHERE cr.total > 0
        ),
        c1 AS (
            SELECT c0.*,
                   CASE
                       WHEN c0.canal = 'taquilla' THEN
                            CASE WHEN c0.m < 50 THEN 'efectivo' WHEN c0.m < 80 THEN 'tarjeta_debito' ELSE 'tarjeta_credito' END
                       ELSE
                            CASE WHEN c0.m < 50 THEN 'tarjeta_credito' WHEN c0.m < 85 THEN 'tarjeta_debito' ELSE 'transferencia' END
                   END AS metodo
            FROM c0
        ),
        c2 AS (
            SELECT c1.*,
                   (c1.metodo LIKE 'tarjeta%') AS es_tarjeta,
                   (c1.canal = 'taquilla' AND c1.rid % 11 = 0 AND c1.total >= 400) AS es_split
            FROM c1
        )
        -- Pago aprobado (un solo pago)
        SELECT c2.rid AS reservacion_id, 2 AS orden, c2.metodo AS metodo_pago, c2.total AS monto,
               c2.creacion + ((8 + c2.rid % 12) * INTERVAL '1 minute') AS fecha_hora, 'aprobado' AS estado
        FROM c2 WHERE c2.estado_carrito = 'pagado' AND NOT c2.es_split
        UNION ALL
        -- Pago dividido: parte 1 en efectivo
        SELECT c2.rid, 2, 'efectivo', ROUND(c2.total * 0.5, 2),
               c2.creacion + ((8 + c2.rid % 12) * INTERVAL '1 minute'), 'aprobado'
        FROM c2 WHERE c2.estado_carrito = 'pagado' AND c2.es_split
        UNION ALL
        -- Pago dividido: parte 2 con tarjeta de débito
        SELECT c2.rid, 3, 'tarjeta_debito', c2.total - ROUND(c2.total * 0.5, 2),
               c2.creacion + ((9 + c2.rid % 12) * INTERVAL '1 minute'), 'aprobado'
        FROM c2 WHERE c2.estado_carrito = 'pagado' AND c2.es_split
        UNION ALL
        -- Intento rechazado antes del pago aprobado
        SELECT c2.rid, 1, c2.metodo, c2.total,
               c2.creacion + ((2 + c2.rid % 5) * INTERVAL '1 minute'), 'rechazado'
        FROM c2 WHERE c2.estado_carrito = 'pagado' AND NOT c2.es_split AND c2.es_tarjeta AND c2.rid % 17 = 5
        UNION ALL
        -- Carritos expirados: la mitad tiene un pago rechazado
        SELECT c2.rid, 1, CASE WHEN c2.es_tarjeta THEN c2.metodo ELSE 'tarjeta_credito' END, c2.total,
               c2.creacion + INTERVAL '6 minutes', 'rechazado'
        FROM c2 WHERE c2.estado_carrito = 'expirado' AND c2.rid % 2 = 0
        UNION ALL
        -- Carritos pendientes de web/app: transferencia sin confirmar
        SELECT c2.rid, 1, 'transferencia', c2.total,
               c2.creacion + INTERVAL '3 minutes', 'pendiente'
        FROM c2 WHERE c2.estado_carrito = 'pendiente' AND c2.canal <> 'taquilla'
    ) x
) y
ORDER BY y.pago_id;

-- Ajusta el contador de IDENTITY para los siguientes registros
SELECT setval(pg_get_serial_sequence('pago', 'pago_id'), (SELECT MAX(pago_id) FROM pago));

COMMIT;

-- Verificación
SELECT COUNT(*) AS total_pagos FROM pago;
SELECT estado, COUNT(*) FROM pago GROUP BY estado ORDER BY estado;
SELECT metodo_pago, COUNT(*) FROM pago GROUP BY metodo_pago ORDER BY 1;
-- Los pagos aprobados de cada carrito 'pagado' deben sumar su total (debe dar 0)
SELECT COUNT(*) AS carritos_que_no_cuadran
FROM carrito_reservacion cr
WHERE cr.estado = 'pagado'
  AND cr.total <> COALESCE((SELECT SUM(p.monto) FROM pago p
                            WHERE p.reservacion_id = cr.reservacion_id AND p.estado = 'aprobado'), 0);
-- Carritos pagados sin pago aprobado (debe dar 0)
SELECT COUNT(*) AS pagados_sin_pago
FROM carrito_reservacion cr
WHERE cr.estado = 'pagado'
  AND NOT EXISTS (SELECT 1 FROM pago p WHERE p.reservacion_id = cr.reservacion_id AND p.estado = 'aprobado');
SELECT * FROM pago ORDER BY pago_id LIMIT 10;
