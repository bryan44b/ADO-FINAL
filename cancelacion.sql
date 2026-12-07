-- =====================================================================
-- BD ADO | Datos de ejemplo: CANCELACION
-- Módulo 6: Venta (6 de 6)
-- Depende de: boleto.sql, detalle_carrito.sql, tipo_tarifa.sql, pago.sql, detalle_disponibilidad.sql.
--
-- Reglas usadas (determinísticas, sin random):
--   * Solo se cancelan boletos de tarifas cancelables (tipo_tarifa.cancelable = TRUE, es decir,
--     Tarifa Regular), sin factura, con precio > 0 y detalle 'pagado'.
--   * Selección: se cancelan TODOS los boletos de los carritos con id%15 = 3, y además los boletos
--     con detalle_id%8 = 5 de cualquier otro carrito.
--   * fecha_cancelacion: entre 6 y 62 horas antes de la salida de la corrida (nunca antes de
--     10 minutos después de emitido el boleto y nunca después del corte 2026-12-07).
--     Si el pasajero no ocupa asiento (sin corrida ligada), 2 horas después de emitido.
--   * monto_reembolso (política supuesta, ajustable en la columna "pct"):
--       >= 24 h antes de la salida -> 100 % del precio
--       >=  6 h antes de la salida ->  80 %
--       menos de 6 h               ->  50 %
--   * estado_reembolso: 'pendiente' si la cancelación fue en los 3 días previos al corte;
--     'reembolsado' en los demás casos. (No se usa 'abonado' porque requiere movimientos en
--     saldo_max / detalle_saldo_max, que son de otro módulo.)
--   * motivo: se reparte en ciclo entre 7 motivos.
--   Además de insertar en cancelacion, el script deja consistente el resto de las tablas:
--     - boleto.estado -> 'cancelado' y detalle_carrito.estado -> 'cancelado';
--     - los tramos de disponibilidad de esos boletos vuelven a 'libre';
--     - carrito_reservacion.estado -> 'cancelado' cuando ya no queda ningún boleto activo;
--     - pago.estado -> 'reembolsado' en esos carritos (si ya no hay reembolsos pendientes).
-- Si el script se ejecuta dos veces, falla por llave primaria (no duplica datos).
-- Para repetir la carga:  TRUNCATE cancelacion RESTART IDENTITY CASCADE;
--     (y volver a correr boleto.sql / pago.sql, porque este script modifica sus estados)
-- =====================================================================

SET client_encoding = 'UTF8';

BEGIN;

-- 1) Boletos candidatos a cancelación
CREATE TEMP TABLE tmp_cancelar ON COMMIT DROP AS
SELECT  b.boleto_id,
        b.fecha_emision,
        dc.detalle_id,
        dc.reservacion_id,
        dc.precio,
        s.salida
FROM boleto b
JOIN detalle_carrito dc ON dc.detalle_id = b.detalle_id
JOIN tipo_tarifa tt     ON tt.tipo_tarifa_id = dc.tipo_tarifa_id
LEFT JOIN LATERAL (
    SELECT MIN(co.fecha_hora_salida) AS salida
    FROM detalle_disponibilidad dd
    JOIN disponibilidad d ON d.disponibilidad_id = dd.disponibilidad_id
    JOIN asiento a        ON a.asiento_id = d.asiento_id
    JOIN corrida co       ON co.corrida_id = a.corrida_id
    WHERE dd.detalle_id = dc.detalle_id
) s ON TRUE
WHERE tt.cancelable
  AND b.folio_factura IS NULL
  AND b.estado IN ('vigente', 'usado')
  AND dc.estado = 'pagado'
  AND dc.precio > 0
  AND (dc.reservacion_id % 15 = 3 OR dc.detalle_id % 8 = 5);

-- 2) Fecha y porcentaje de reembolso
CREATE TEMP TABLE tmp_cancelar2 ON COMMIT DROP AS
SELECT  t.*,
        f.fecha_cancelacion,
        CASE
            WHEN t.salida IS NULL THEN 1.00
            WHEN EXTRACT(EPOCH FROM (t.salida - f.fecha_cancelacion)) / 3600 >= 24 THEN 1.00
            WHEN EXTRACT(EPOCH FROM (t.salida - f.fecha_cancelacion)) / 3600 >= 6  THEN 0.80
            ELSE 0.50
        END AS pct
FROM tmp_cancelar t
CROSS JOIN LATERAL (
    SELECT CASE
               WHEN t.salida IS NULL
                   THEN t.fecha_emision + INTERVAL '2 hours'
               ELSE LEAST(
                        GREATEST(t.fecha_emision + INTERVAL '10 minutes',
                                 t.salida - ((6 + (t.detalle_id % 5) * 14) * INTERVAL '1 hour')),
                        TIMESTAMP '2026-12-07 00:00:00' - INTERVAL '1 hour')
           END AS fecha_cancelacion
) f;

-- 3) Cancelaciones
INSERT INTO cancelacion (cancelacion_id, boleto_id, fecha_cancelacion, motivo, monto_reembolso, estado_reembolso)
SELECT  ROW_NUMBER() OVER (ORDER BY c2.fecha_cancelacion, c2.boleto_id),
        c2.boleto_id,
        c2.fecha_cancelacion,
        (ARRAY['Cambio de planes del pasajero',
               'Error en la fecha de viaje',
               'Enfermedad del pasajero',
               'Compra duplicada',
               'Cambio de destino',
               'Imprevisto laboral',
               'Viaje pospuesto'])[(c2.detalle_id % 7) + 1],
        ROUND(c2.precio * c2.pct, 2),
        CASE WHEN c2.fecha_cancelacion > TIMESTAMP '2026-12-07 00:00:00' - INTERVAL '3 days'
             THEN 'pendiente' ELSE 'reembolsado' END
FROM tmp_cancelar2 c2
ORDER BY c2.fecha_cancelacion, c2.boleto_id;

-- Ajusta el contador de IDENTITY para los siguientes registros
SELECT setval(pg_get_serial_sequence('cancelacion', 'cancelacion_id'),
              (SELECT MAX(cancelacion_id) FROM cancelacion));

-- 4) Estados que cambian por la cancelación
UPDATE boleto
SET estado = 'cancelado'
WHERE boleto_id IN (SELECT boleto_id FROM tmp_cancelar2);

UPDATE detalle_carrito
SET estado = 'cancelado'
WHERE detalle_id IN (SELECT detalle_id FROM tmp_cancelar2);

-- Los asientos cancelados vuelven a estar libres
UPDATE disponibilidad
SET estado = 'libre', bloqueo_expira = NULL
WHERE estado = 'vendido'
  AND disponibilidad_id IN (SELECT dd.disponibilidad_id
                            FROM detalle_disponibilidad dd
                            WHERE dd.detalle_id IN (SELECT detalle_id FROM tmp_cancelar2));

-- Carrito cancelado: ya no queda ningún boleto activo (ignora el boleto 'cambiado')
UPDATE carrito_reservacion cr
SET estado = 'cancelado'
WHERE cr.estado = 'pagado'
  AND EXISTS (SELECT 1 FROM detalle_carrito d
              WHERE d.reservacion_id = cr.reservacion_id AND d.estado = 'cancelado')
  AND NOT EXISTS (SELECT 1 FROM detalle_carrito d
                  WHERE d.reservacion_id = cr.reservacion_id
                    AND d.estado NOT IN ('cancelado', 'cambiado'));

-- Pagos reembolsados de los carritos cancelados (si ya no hay reembolsos pendientes)
UPDATE pago p
SET estado = 'reembolsado'
WHERE p.estado = 'aprobado'
  AND p.reservacion_id IN (SELECT reservacion_id FROM carrito_reservacion WHERE estado = 'cancelado')
  AND NOT EXISTS (SELECT 1
                  FROM cancelacion cn
                  JOIN boleto b         ON b.boleto_id = cn.boleto_id
                  JOIN detalle_carrito d ON d.detalle_id = b.detalle_id
                  WHERE d.reservacion_id = p.reservacion_id
                    AND cn.estado_reembolso = 'pendiente');

COMMIT;

-- Verificación
SELECT COUNT(*) AS total_cancelaciones FROM cancelacion;
SELECT estado_reembolso, COUNT(*), SUM(monto_reembolso) AS total_reembolsos FROM cancelacion GROUP BY 1 ORDER BY 1;
SELECT estado, COUNT(*) FROM carrito_reservacion GROUP BY estado ORDER BY estado;
SELECT estado, COUNT(*) FROM boleto GROUP BY estado ORDER BY estado;
-- Solo se cancelan tarifas cancelables (debe dar 0)
SELECT COUNT(*) AS cancelaciones_de_tarifa_no_cancelable
FROM cancelacion cn
JOIN boleto b           ON b.boleto_id = cn.boleto_id
JOIN detalle_carrito dc ON dc.detalle_id = b.detalle_id
JOIN tipo_tarifa tt     ON tt.tipo_tarifa_id = dc.tipo_tarifa_id
WHERE NOT tt.cancelable;
-- El reembolso nunca debe superar el precio pagado (debe dar 0)
SELECT COUNT(*) AS reembolsos_mayores_al_precio
FROM cancelacion cn
JOIN boleto b           ON b.boleto_id = cn.boleto_id
JOIN detalle_carrito dc ON dc.detalle_id = b.detalle_id
WHERE cn.monto_reembolso > dc.precio;
-- Boletos cancelados sin registro de cancelación (debe dar 0)
SELECT COUNT(*) AS cancelados_sin_registro
FROM boleto b
WHERE b.estado = 'cancelado' AND NOT EXISTS (SELECT 1 FROM cancelacion cn WHERE cn.boleto_id = b.boleto_id);
SELECT * FROM cancelacion ORDER BY cancelacion_id LIMIT 10;
