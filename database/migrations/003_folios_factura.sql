-- =====================================================================
-- Migración 003 — Folios de factura (simulada) y vista de auditoría
-- =====================================================================
BEGIN;

CREATE SEQUENCE IF NOT EXISTS ado_factura_seq;
SELECT setval('ado_factura_seq',
              COALESCE((SELECT max(right(folio_factura, 6)::bigint)
                          FROM factura WHERE folio_factura ~ '^FAC-[0-9]{6}$'), 0) + 1,
              false);

-- Vista de conciliación: pagos vs boletos vs reembolsos por reservación.
CREATE OR REPLACE VIEW vw_conciliacion AS
SELECT r.reservacion_id, r.clave_reservacion, r.estado AS estado_reserva, r.total,
       COALESCE(sum(p.monto) FILTER (WHERE p.estado = 'aprobado'), 0)   AS pagado,
       count(DISTINCT b.boleto_id)                                      AS boletos,
       COALESCE(sum(c.monto_reembolso) FILTER (WHERE c.estado_reembolso <> 'rechazado'), 0) AS reembolsado
FROM carrito_reservacion r
LEFT JOIN pago p ON p.reservacion_id = r.reservacion_id
LEFT JOIN detalle_carrito dc ON dc.reservacion_id = r.reservacion_id
LEFT JOIN boleto b ON b.detalle_id = dc.detalle_id
LEFT JOIN cancelacion c ON c.boleto_id = b.boleto_id
GROUP BY r.reservacion_id, r.clave_reservacion, r.estado, r.total;

COMMIT;
