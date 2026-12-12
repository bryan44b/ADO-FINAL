-- =====================================================================
-- Migración 001 — Soporte transaccional y de rendimiento
-- Cambios ADITIVOS: no altera tablas ni datos existentes.
--   * Secuencia de folios de boleto.
--   * Índices sobre llaves foráneas y rutas de acceso críticas.
--   * Índice único parcial de idempotencia de pagos.
-- =====================================================================
BEGIN;

-- Folios BOL-AAAANNNNNNN: continúa después del máximo existente.
CREATE SEQUENCE IF NOT EXISTS ado_boleto_seq;
SELECT setval(
         'ado_boleto_seq',
         COALESCE((SELECT max(right(boleto_id, 7)::bigint)
                     FROM boleto WHERE boleto_id ~ '^BOL-[0-9]{11}$'), 0) + 1,
         false);

-- Idempotencia de pagos: una referencia no puede aprobarse dos veces por reservación.
CREATE UNIQUE INDEX IF NOT EXISTS uq_pago_idempotencia
    ON pago (reservacion_id, referencia)
    WHERE referencia IS NOT NULL AND estado <> 'rechazado';

-- Llaves foráneas sin índice (evitan seq scans en JOIN y bloqueos amplios).
CREATE INDEX IF NOT EXISTS ix_tramo_ruta              ON tramo (ruta_id);
CREATE INDEX IF NOT EXISTS ix_corrida_ruta            ON corrida (ruta_id);
CREATE INDEX IF NOT EXISTS ix_asiento_corrida         ON asiento (corrida_id);
CREATE INDEX IF NOT EXISTS ix_disponibilidad_tramo    ON disponibilidad (tramo_id);
CREATE INDEX IF NOT EXISTS ix_detalle_carrito_reserva ON detalle_carrito (reservacion_id);
CREATE INDEX IF NOT EXISTS ix_detalle_carrito_tarifa  ON detalle_carrito (tarifa_id);
CREATE INDEX IF NOT EXISTS ix_detalle_disp_disp       ON detalle_disponibilidad (disponibilidad_id);
CREATE INDEX IF NOT EXISTS ix_pago_reservacion        ON pago (reservacion_id);
CREATE INDEX IF NOT EXISTS ix_boleto_factura          ON boleto (folio_factura);
CREATE INDEX IF NOT EXISTS ix_detalle_saldo_saldo     ON detalle_saldo_max (saldo_max_id);
CREATE INDEX IF NOT EXISTS ix_empleado_terminal       ON empleado (terminal_id);
CREATE INDEX IF NOT EXISTS ix_corrida_conductor_emp   ON corrida_conductor (empleado_id);
CREATE INDEX IF NOT EXISTS ix_carrito_cliente         ON carrito_reservacion (cliente_id);
CREATE INDEX IF NOT EXISTS ix_contribuyente_cuenta    ON contribuyente (cuenta_id);
CREATE INDEX IF NOT EXISTS ix_cuenta_cliente          ON cuenta (cliente_id);

-- Rutas de acceso más frecuentes de la API.
CREATE INDEX IF NOT EXISTS ix_corrida_salida_venta
    ON corrida (fecha_hora_salida)
    WHERE estado IN ('programada', 'abordando');
CREATE INDEX IF NOT EXISTS ix_carrito_pendiente_expira
    ON carrito_reservacion (expira_en)
    WHERE estado = 'pendiente';
CREATE INDEX IF NOT EXISTS ix_disponibilidad_libre
    ON disponibilidad (asiento_id)
    WHERE estado = 'libre';
CREATE INDEX IF NOT EXISTS ix_cliente_correo_lower
    ON cliente (lower(correo));

ANALYZE;
COMMIT;
