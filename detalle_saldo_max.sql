-- =====================================================================
-- BD ADO | Datos de ejemplo / libro mayor: DETALLE_SALDO_MAX (Tabla 30 de 30)
-- Depende de: saldo_max.sql, carrito_reservacion.sql, detalle_carrito.sql,
--             pago.sql, boleto.sql, cancelacion.sql.
-- Orden de carga: Paso 6 (inmediatamente después de cancelacion.sql).
--
-- Contrato de conciliación (M3 <-> M4 / 99_verificacion.sql):
--   1. Abonos ('abono', cancelacion_id NOT NULL, pago_id IS NULL):
--      Un movimiento por cada cancelacion con estado_reembolso = 'abonado'
--      y monto_reembolso > 0.
--   2. Cargos ('cargo', pago_id NOT NULL, cancelacion_id IS NULL):
--      Un movimiento por cada pago con metodo_pago = 'saldo_max' y
--      estado IN ('aprobado', 'reembolsado') y monto > 0.
--      Nota: se incluye 'reembolsado' porque cancelacion.sql cambia el estado
--      del pago original a 'reembolsado' al cancelar sus boletos; el cargo
--      inicial ocurrió al pagar y el reembolso al monedero aparece como 'abono'.
--   3. Saldo conciliado:
--      saldo_max.saldo = saldo_inicial + SUM(abono) - SUM(cargo) (>= 0).
--   4. Precondiciones M3 <-> M4 (obligatorias al ampliar pago.sql / cancelacion.sql):
--      - En saldo_max.sql existen 69 monederos con fecha_creacion > '2026-09-15 18:00:00'
--        (hasta '2026-12-01 08:15:10'), y el saldo inicial máximo es 1995.39 MXN.
--      - Para todo pago con metodo_pago = 'saldo_max', M4 debe garantizar:
--          * sm.fecha_creacion <= cr.fecha_creacion
--          * sm.fecha_vigencia >= p.fecha_hora::date
--          * p.estado IN ('aprobado', 'reembolsado') (nunca 'pendiente') y p.monto > 0
--          * saldo acumulado neto del monedero >= 0 en todo momento
--            (saldo_inicial + abonos_acumulados - cargos_acumulados >= 0).
--      - Para toda cancelacion con estado_reembolso = 'abonado', M4 debe garantizar
--        que el cliente posea cuenta y monedero saldo_max activo y monto_reembolso > 0.
--   5. Idempotencia y recarga limpia:
--      - Si se ejecuta nuevamente sin TRUNCATE, el CTE con NOT EXISTS no
--        inserta duplicados ni vuelve a sumar deltas ya aplicados.
--      - Para una recarga completa limpia: ejecutar
--          TRUNCATE detalle_saldo_max RESTART IDENTITY;
--        y recargar saldo_max.sql antes de volver a ejecutar este script.
-- =====================================================================

SET client_encoding = 'UTF8';

BEGIN;

WITH ins_abono AS (
    INSERT INTO detalle_saldo_max
        (cancelacion_id, saldo_max_id, pago_id, tipo_movimiento, monto, fecha_hora, descripcion)
    SELECT  cn.cancelacion_id,
            sm.saldo_max_id,
            NULL,
            'abono',
            cn.monto_reembolso,
            cn.fecha_cancelacion,
            'Abono por cancelación de boleto ' || cn.boleto_id
    FROM cancelacion cn
    JOIN boleto b               ON b.boleto_id = cn.boleto_id
    JOIN detalle_carrito dc     ON dc.detalle_id = b.detalle_id
    JOIN carrito_reservacion cr ON cr.reservacion_id = dc.reservacion_id
    JOIN cuenta cu              ON cu.cliente_id = cr.cliente_id
    JOIN saldo_max sm           ON sm.cuenta_id = cu.cuenta_id
    WHERE cn.estado_reembolso = 'abonado'
      AND cn.monto_reembolso > 0
      AND NOT EXISTS (
          SELECT 1
          FROM detalle_saldo_max d
          WHERE d.cancelacion_id = cn.cancelacion_id
      )
    ORDER BY cn.fecha_cancelacion, cn.cancelacion_id
    RETURNING saldo_max_id, tipo_movimiento, monto
),
ins_cargo AS (
    INSERT INTO detalle_saldo_max
        (cancelacion_id, saldo_max_id, pago_id, tipo_movimiento, monto, fecha_hora, descripcion)
    SELECT  NULL,
            sm.saldo_max_id,
            p.pago_id,
            'cargo',
            p.monto,
            p.fecha_hora,
            'Pago de reservación ' || cr.clave_reservacion
    FROM pago p
    JOIN carrito_reservacion cr ON cr.reservacion_id = p.reservacion_id
    JOIN cuenta cu              ON cu.cliente_id = cr.cliente_id
    JOIN saldo_max sm           ON sm.cuenta_id = cu.cuenta_id
    WHERE p.metodo_pago = 'saldo_max'
      AND p.estado IN ('aprobado', 'reembolsado')
      AND p.monto > 0
      AND NOT EXISTS (
          SELECT 1
          FROM detalle_saldo_max d
          WHERE d.pago_id = p.pago_id
      )
    ORDER BY p.fecha_hora, p.pago_id
    RETURNING saldo_max_id, tipo_movimiento, monto
),
movs AS (
    SELECT saldo_max_id, tipo_movimiento, monto FROM ins_abono
    UNION ALL
    SELECT saldo_max_id, tipo_movimiento, monto FROM ins_cargo
),
deltas AS (
    SELECT saldo_max_id,
           SUM(CASE WHEN tipo_movimiento = 'abono' THEN monto ELSE -monto END) AS delta
    FROM movs
    GROUP BY saldo_max_id
)
UPDATE saldo_max sm
SET saldo = sm.saldo + d.delta
FROM deltas d
WHERE sm.saldo_max_id = d.saldo_max_id;

-- Sincronización segura de secuencia (compatible con tabla vacía o poblada)
SELECT setval(
    pg_get_serial_sequence('detalle_saldo_max', 'detalle_saldo_id'),
    COALESCE((SELECT MAX(detalle_saldo_id) FROM detalle_saldo_max), 1),
    EXISTS (SELECT 1 FROM detalle_saldo_max)
);

-- Verificación de integridad contable y referencial
DO $$
DECLARE
    v_abonos_invalidos  INTEGER;
    v_pagos_invalidos   INTEGER;
    v_faltantes_abono   INTEGER;
    v_faltantes_cargo   INTEGER;
    v_descuadres_monto  INTEGER;
    v_descuadres_wallet INTEGER;
    v_saldos_negativos  INTEGER;
BEGIN
    SELECT COUNT(*) INTO v_abonos_invalidos
    FROM cancelacion cn
    WHERE cn.estado_reembolso = 'abonado'
      AND cn.monto_reembolso <= 0;

    SELECT COUNT(*) INTO v_pagos_invalidos
    FROM pago p
    WHERE p.metodo_pago = 'saldo_max'
      AND (
          (p.estado IN ('aprobado', 'reembolsado') AND p.monto <= 0)
          OR p.estado = 'pendiente'
      );

    SELECT COUNT(*) INTO v_faltantes_abono
    FROM cancelacion cn
    WHERE cn.estado_reembolso = 'abonado'
      AND cn.monto_reembolso > 0
      AND NOT EXISTS (
          SELECT 1 FROM detalle_saldo_max d WHERE d.cancelacion_id = cn.cancelacion_id
      );

    SELECT COUNT(*) INTO v_faltantes_cargo
    FROM pago p
    WHERE p.metodo_pago = 'saldo_max'
      AND p.estado IN ('aprobado', 'reembolsado')
      AND p.monto > 0
      AND NOT EXISTS (
          SELECT 1 FROM detalle_saldo_max d WHERE d.pago_id = p.pago_id
      );

    SELECT (
        SELECT COUNT(*)
        FROM detalle_saldo_max d
        JOIN cancelacion cn ON cn.cancelacion_id = d.cancelacion_id
        WHERE d.tipo_movimiento <> 'abono' OR d.monto <> cn.monto_reembolso
    ) + (
        SELECT COUNT(*)
        FROM detalle_saldo_max d
        JOIN pago p ON p.pago_id = d.pago_id
        WHERE d.tipo_movimiento <> 'cargo' OR d.monto <> p.monto
    ) INTO v_descuadres_monto;

    SELECT (
        SELECT COUNT(*)
        FROM detalle_saldo_max d
        JOIN cancelacion cn         ON cn.cancelacion_id = d.cancelacion_id
        JOIN boleto b               ON b.boleto_id = cn.boleto_id
        JOIN detalle_carrito dc     ON dc.detalle_id = b.detalle_id
        JOIN carrito_reservacion cr ON cr.reservacion_id = dc.reservacion_id
        LEFT JOIN cuenta cu         ON cu.cliente_id = cr.cliente_id
        LEFT JOIN saldo_max sm      ON sm.cuenta_id = cu.cuenta_id
        WHERE d.saldo_max_id IS DISTINCT FROM sm.saldo_max_id
    ) + (
        SELECT COUNT(*)
        FROM detalle_saldo_max d
        JOIN pago p                 ON p.pago_id = d.pago_id
        JOIN carrito_reservacion cr ON cr.reservacion_id = p.reservacion_id
        LEFT JOIN cuenta cu         ON cu.cliente_id = cr.cliente_id
        LEFT JOIN saldo_max sm      ON sm.cuenta_id = cu.cuenta_id
        WHERE d.saldo_max_id IS DISTINCT FROM sm.saldo_max_id
    ) INTO v_descuadres_wallet;

    SELECT COUNT(*) INTO v_saldos_negativos
    FROM saldo_max
    WHERE saldo < 0;

    IF v_abonos_invalidos > 0
       OR v_pagos_invalidos > 0
       OR v_faltantes_abono > 0
       OR v_faltantes_cargo > 0
       OR v_descuadres_monto > 0
       OR v_descuadres_wallet > 0
       OR v_saldos_negativos > 0 THEN
        RAISE EXCEPTION 'Error de conciliación detalle_saldo_max: abonos_invalidos=%, pagos_invalidos=%, faltantes_abono=%, faltantes_cargo=%, descuadres_monto=%, descuadres_wallet=%, saldos_negativos=%',
            v_abonos_invalidos, v_pagos_invalidos, v_faltantes_abono, v_faltantes_cargo, v_descuadres_monto, v_descuadres_wallet, v_saldos_negativos;
    END IF;
END $$;

COMMIT;

-- Resumen de movimientos y monederos
SELECT tipo_movimiento, COUNT(*) AS movimientos, COALESCE(SUM(monto), 0) AS total_monto
FROM detalle_saldo_max
GROUP BY tipo_movimiento
ORDER BY tipo_movimiento;

SELECT COUNT(*) AS monederos,
       COALESCE(SUM(saldo), 0) AS saldo_total,
       COUNT(*) FILTER (WHERE saldo < 0) AS saldos_negativos
FROM saldo_max;
