-- =====================================================================
-- BD ADO | Datos de ejemplo: BOLETO
-- Módulo 6: Venta (5 de 6)
-- Depende de: detalle_carrito.sql, pago.sql, detalle_disponibilidad.sql (para saber cuándo sale la corrida)
--             y factura.sql (folio_factura).
--
-- Reglas usadas (determinísticas, sin random):
--   * Se emite un boleto por cada pasajero de los carritos 'pagado' (detalle 'pagado' o 'cambiado').
--   * boleto_id (folio): 'BOL-2026' + detalle_id con 7 dígitos (p. ej. BOL-20260000123).
--   * fecha_emision: fecha del último pago aprobado del carrito.
--   * estado:
--       - 'cambiado' si el detalle es el boleto original de un cambio;
--       - 'usado'    si la corrida ya salió antes del corte (2026-12-07 00:00);
--       - 'vigente'  en los demás casos.
--     (cancelacion.sql pasa a 'cancelado' los boletos que se cancelan.)
--   * boleto_reemplazado_id: en los carritos de cambio (105, 135, ... 495), el boleto del renglón
--     'pagado' reemplaza al boleto del renglón 'cambiado' (detalle_id anterior). Su fecha_emision es
--     3 horas posterior a la del boleto original.
--   * folio_factura: los carritos 1 a 100 se facturan completos con FAC-000001 a FAC-000100
--     (carrito n -> factura n). Los demás boletos quedan sin facturar (NULL).
--     Solo se liga si la factura existe (factura.sql ya cargado).
--   * Al final se recalculan los importes de esas facturas para que cuadren con lo pagado:
--     total = suma de precios de sus boletos (= total del carrito), subtotal = total / 1.16
--     (el precio del boleto ya incluye IVA) e impuestos = total - subtotal.
-- Si el script se ejecuta dos veces, falla por llave primaria (no duplica datos).
-- Para repetir la carga:  TRUNCATE boleto CASCADE;
-- =====================================================================

SET client_encoding = 'UTF8';

BEGIN;

INSERT INTO boleto (boleto_id, folio_factura, detalle_id, boleto_reemplazado_id, estado, fecha_emision)
SELECT  'BOL-2026' || LPAD(dc.detalle_id::text, 7, '0'),
        (SELECT f.folio_factura
         FROM factura f
         WHERE dc.reservacion_id <= 100
           AND f.folio_factura = 'FAC-' || LPAD(dc.reservacion_id::text, 6, '0')),
        dc.detalle_id,
        CASE WHEN rp.es_reemplazo
             THEN 'BOL-2026' || LPAD((dc.detalle_id - 1)::text, 7, '0')
        END,
        CASE
            WHEN dc.estado = 'cambiado' THEN 'cambiado'
            WHEN s.salida IS NOT NULL AND s.salida < TIMESTAMP '2026-12-07 00:00:00' THEN 'usado'
            ELSE 'vigente'
        END,
        pg.fecha_pago + CASE WHEN rp.es_reemplazo THEN INTERVAL '3 hours' ELSE INTERVAL '0 minutes' END
FROM detalle_carrito dc
JOIN carrito_reservacion cr ON cr.reservacion_id = dc.reservacion_id
CROSS JOIN LATERAL (
    SELECT MAX(p.fecha_hora) AS fecha_pago
    FROM pago p
    WHERE p.reservacion_id = dc.reservacion_id AND p.estado = 'aprobado'
) pg
CROSS JOIN LATERAL (
    SELECT (dc.estado = 'pagado'
            AND EXISTS (SELECT 1
                        FROM detalle_carrito a
                        WHERE a.reservacion_id = dc.reservacion_id
                          AND a.detalle_id = dc.detalle_id - 1
                          AND a.estado = 'cambiado')) AS es_reemplazo
) rp
LEFT JOIN LATERAL (
    -- Salida de la corrida en la que viaja el carrito (se ignora el renglón 'cambiado')
    SELECT MIN(co.fecha_hora_salida) AS salida
    FROM detalle_carrito h
    JOIN detalle_disponibilidad dd ON dd.detalle_id = h.detalle_id
    JOIN disponibilidad d          ON d.disponibilidad_id = dd.disponibilidad_id
    JOIN asiento a                 ON a.asiento_id = d.asiento_id
    JOIN corrida co                ON co.corrida_id = a.corrida_id
    WHERE h.reservacion_id = dc.reservacion_id
      AND h.estado <> 'cambiado'
) s ON TRUE
WHERE cr.estado = 'pagado'
  AND dc.estado IN ('pagado', 'cambiado')
  AND pg.fecha_pago IS NOT NULL
ORDER BY dc.detalle_id;

-- Importes de cada factura = lo que se pagó por los boletos que ampara (el precio ya incluye IVA):
-- total = suma de precios; subtotal = total / 1.16; impuestos = total - subtotal.
UPDATE factura f
SET total     = x.total,
    subtotal  = ROUND(x.total / 1.16, 2),
    impuestos = x.total - ROUND(x.total / 1.16, 2)
FROM (SELECT b.folio_factura, SUM(dc.precio) AS total
      FROM boleto b
      JOIN detalle_carrito dc ON dc.detalle_id = b.detalle_id
      WHERE b.folio_factura IS NOT NULL
        AND b.estado <> 'cambiado'
      GROUP BY b.folio_factura) x
WHERE f.folio_factura = x.folio_factura;

COMMIT;

-- Verificación
SELECT COUNT(*) AS total_boletos FROM boleto;
SELECT estado, COUNT(*) FROM boleto GROUP BY estado ORDER BY estado;
SELECT COUNT(*) AS boletos_facturados, COUNT(DISTINCT folio_factura) AS facturas_ligadas
FROM boleto WHERE folio_factura IS NOT NULL;                                  -- facturas_ligadas = 100
SELECT COUNT(*) AS boletos_que_reemplazan FROM boleto WHERE boleto_reemplazado_id IS NOT NULL;
-- Todo detalle pagado/cambiado de un carrito pagado debe tener boleto (debe dar 0)
SELECT COUNT(*) AS detalles_sin_boleto
FROM detalle_carrito dc
JOIN carrito_reservacion cr ON cr.reservacion_id = dc.reservacion_id
WHERE cr.estado = 'pagado' AND dc.estado IN ('pagado', 'cambiado')
  AND NOT EXISTS (SELECT 1 FROM boleto b WHERE b.detalle_id = dc.detalle_id);
-- Los datos de la factura deben cuadrar con el cliente del carrito (debe dar 0)
SELECT COUNT(*) AS facturas_de_otro_cliente
FROM boleto b
JOIN detalle_carrito dc     ON dc.detalle_id = b.detalle_id
JOIN carrito_reservacion cr ON cr.reservacion_id = dc.reservacion_id
JOIN factura f              ON f.folio_factura = b.folio_factura
JOIN contribuyente co       ON co.contribuyente_id = f.contribuyente_id
JOIN cuenta cu              ON cu.cuenta_id = co.cuenta_id
WHERE cu.cliente_id <> cr.cliente_id;
-- El total de cada factura debe ser el total de su carrito (debe dar 0)
SELECT COUNT(*) AS facturas_con_total_distinto
FROM factura f
JOIN carrito_reservacion cr ON f.folio_factura = 'FAC-' || LPAD(cr.reservacion_id::text, 6, '0')
WHERE cr.reservacion_id <= 100
  AND EXISTS (SELECT 1 FROM boleto b WHERE b.folio_factura = f.folio_factura)
  AND f.total <> cr.total;
SELECT * FROM boleto ORDER BY boleto_id LIMIT 10;
