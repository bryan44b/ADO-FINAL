-- =====================================================================
-- ADO-FINAL | M_E2E Test 01: Opaque-Box Operational & Cross-Table E2E
-- =====================================================================
-- Wrapped in BEGIN; ... ROLLBACK; so zero persistent changes occur.
-- Accepts optional psql variable :e2e_mode ('auto' | 'full' | 'pre_m4').
--   - 'full'   : Requires Stage 6 & factura to be populated; inserts ZERO
--                synthetic rows and validates the full production DB.
--   - 'pre_m4' / 'auto' (when Stage 6 & factura are empty): Seeds minimal
--                ROLLBACK-scoped synthetic Stage 6 + cutoff + clean-window
--                tariff fixtures so operational queries execute genuinely.
-- =====================================================================

\set ON_ERROR_STOP on
SET client_encoding = 'UTF8';

\if :{?e2e_mode}
\else
    \set e2e_mode 'auto'
\endif

BEGIN;

SELECT set_config('ado.e2e_mode', lower(:'e2e_mode'), true);

CREATE TEMP TABLE _e2e_ctx (
    is_pre_m4          BOOLEAN NOT NULL,
    win_ini            DATE,
    win_fin            DATE,
    sample_ruta_id     INTEGER,
    sample_marca_id    INTEGER
) ON COMMIT DROP;

CREATE TEMP TABLE _e2e_fx_corrida (
    corrida_id INTEGER PRIMARY KEY,
    expected_estado VARCHAR(20) NOT NULL
) ON COMMIT DROP;

-- ---------------------------------------------------------------------
-- [0] Mode Guard & Pre-M4 ROLLBACK-Scoped Synthetic Fixture Setup
-- ---------------------------------------------------------------------
DO $$
DECLARE
    v_mode          TEXT := COALESCE(NULLIF(current_setting('ado.e2e_mode', true), ''), 'auto');
    v_stage6_empty  BOOLEAN;
    v_win_ini       DATE;
    v_win_fin       DATE;
    v_ruta_2t       INTEGER;
    v_ruta_long     INTEGER;
    v_t1_orig       INTEGER;
    v_t1_dest       INTEGER;
    v_t2_dest       INTEGER;
    v_bus1          INTEGER;
    v_bus2          INTEGER;
    v_marca_id      INTEGER;
    v_cond1         INTEGER;
    v_cond2         INTEGER;
    v_c_fin         INTEGER;
    v_c_ruta        INTEGER;
    v_c_abrd        INTEGER;
    v_c_prog        INTEGER;
    v_c_canc        INTEGER;
    v_tarifa_full   INTEGER;
    v_precio_full   NUMERIC(10,2);
    v_tt_reg        INTEGER;
    v_cat_ad        INTEGER;
    v_cat_in        INTEGER;
    v_cli_id        INTEGER;
    v_cta_id        INTEGER;
    v_sm_id         INTEGER;
    v_cb_id         INTEGER;
    v_rfc           VARCHAR(13);
    v_rs            VARCHAR(150);
    v_reg           VARCHAR(5);
    v_uso           VARCHAR(5);
    v_cp            VARCHAR(10);
    v_res_pag       INTEGER;
    v_res_exp       INTEGER;
    v_res_cam       INTEGER;
    v_det1          INTEGER;
    v_det2          INTEGER;
    v_det3          INTEGER;
    v_det4          INTEGER;
    v_det_exp       INTEGER;
    v_det_cam_old   INTEGER;
    v_det_cam_new   INTEGER;
    v_pago_sm       INTEGER;
    v_canc1         INTEGER;
    v_canc2         INTEGER;
    v_canc3         INTEGER;
    v_disp1         INTEGER;
    v_disp2         INTEGER;
    v_disp3         INTEGER;
    v_disp4         INTEGER;
    v_disp_exp      INTEGER;
    v_disp_cam_old  INTEGER;
    v_disp_cam_new  INTEGER;
    v_sub1          NUMERIC(10,2);
    v_imp1          NUMERIC(10,2);
    v_tot1          NUMERIC(10,2);
    v_p_base        NUMERIC(10,2);
    v_p_seg         NUMERIC(10,2);
BEGIN
    IF v_mode NOT IN ('auto', 'full', 'pre_m4') THEN
        RAISE EXCEPTION 'Invalid :e2e_mode value "%". Expected auto, full, or pre_m4.', v_mode;
    END IF;

    v_stage6_empty := (
        NOT EXISTS (SELECT 1 FROM factura)
        AND NOT EXISTS (SELECT 1 FROM carrito_reservacion)
        AND NOT EXISTS (SELECT 1 FROM detalle_carrito)
        AND NOT EXISTS (SELECT 1 FROM pago)
        AND NOT EXISTS (SELECT 1 FROM boleto)
        AND NOT EXISTS (SELECT 1 FROM cancelacion)
        AND NOT EXISTS (SELECT 1 FROM detalle_saldo_max)
    );

    IF v_mode = 'full' AND v_stage6_empty THEN
        RAISE EXCEPTION 'FULL mode requested, but factura and Stage 6 tables are empty!';
    END IF;

    IF v_stage6_empty THEN
        RAISE NOTICE 'E2E_MODE=PRE_M4: Stage 6 & factura empty; seeding ROLLBACK-scoped synthetic fixtures (0 persistent changes).';

        v_win_ini := GREATEST(COALESCE((SELECT MAX(vigencia_fin) FROM tarifa), DATE '2027-02-28') + 1, DATE '2027-03-01');
        v_win_fin := v_win_ini + 30;

        -- Pick a 2-tramo route (A -> B -> C) with distinct terminals
        SELECT t1.ruta_id, t1.terminal_origen_id, t1.terminal_destino_id, t2.terminal_destino_id
        INTO v_ruta_2t, v_t1_orig, v_t1_dest, v_t2_dest
        FROM tramo t1
        JOIN tramo t2 ON t2.ruta_id = t1.ruta_id AND t2.secuencia = 2
        WHERE t1.secuencia = 1
          AND t1.terminal_origen_id <> t2.terminal_destino_id
        ORDER BY t1.ruta_id
        LIMIT 1;

        -- Pick a >300 min route for NOM-087 en_ruta test
        SELECT ruta_id
        INTO v_ruta_long
        FROM tramo
        GROUP BY ruta_id
        HAVING MAX(min_llegada) - MIN(min_salida) > 300
        ORDER BY ruta_id
        LIMIT 1;

        IF v_ruta_2t IS NULL OR v_ruta_long IS NULL THEN
            RAISE EXCEPTION 'Missing prerequisite routes (2-tramo or >300 min) in Stage 2!';
        END IF;

        -- Clean-window tariffs for A->C, A->B, B->C, and C->A across all 4 brands (Platino=1 > GL=3 > ADO=4 > AU=2)
        INSERT INTO tarifa (terminal_origen_id, terminal_destino_id, marca_id, precio_base, vigencia_inicio, vigencia_fin)
        VALUES
            (v_t1_orig, v_t2_dest, 1, 1200.00, v_win_ini, v_win_fin),
            (v_t1_orig, v_t2_dest, 3,  980.00, v_win_ini, v_win_fin),
            (v_t1_orig, v_t2_dest, 4,  780.00, v_win_ini, v_win_fin),
            (v_t1_orig, v_t2_dest, 2,  620.00, v_win_ini, v_win_fin),
            (v_t1_orig, v_t1_dest, 1,  650.00, v_win_ini, v_win_fin),
            (v_t1_orig, v_t1_dest, 3,  530.00, v_win_ini, v_win_fin),
            (v_t1_orig, v_t1_dest, 4,  420.00, v_win_ini, v_win_fin),
            (v_t1_orig, v_t1_dest, 2,  340.00, v_win_ini, v_win_fin),
            (v_t1_dest, v_t2_dest, 1,  640.00, v_win_ini, v_win_fin),
            (v_t1_dest, v_t2_dest, 3,  520.00, v_win_ini, v_win_fin),
            (v_t1_dest, v_t2_dest, 4,  410.00, v_win_ini, v_win_fin),
            (v_t1_dest, v_t2_dest, 2,  330.00, v_win_ini, v_win_fin),
            (v_t2_dest, v_t1_orig, 1, 1180.00, v_win_ini, v_win_fin),
            (v_t2_dest, v_t1_orig, 3,  960.00, v_win_ini, v_win_fin),
            (v_t2_dest, v_t1_orig, 4,  760.00, v_win_ini, v_win_fin),
            (v_t2_dest, v_t1_orig, 2,  600.00, v_win_ini, v_win_fin);

        SELECT tarifa_id, precio_base, marca_id
        INTO v_tarifa_full, v_precio_full, v_marca_id
        FROM tarifa
        WHERE terminal_origen_id = v_t1_orig
          AND terminal_destino_id = v_t2_dest
          AND marca_id = 4
          AND vigencia_inicio = v_win_ini;

        INSERT INTO _e2e_ctx VALUES (TRUE, v_win_ini, v_win_fin, v_ruta_2t, v_marca_id);

        -- Select 2 buses of marca_id = 4 and 2 active conductors
        SELECT autobus_id INTO v_bus1 FROM autobus WHERE marca_id = 4 AND estado_autobus = 'activo' ORDER BY autobus_id LIMIT 1;
        SELECT autobus_id INTO v_bus2 FROM autobus WHERE marca_id = 4 AND estado_autobus = 'activo' AND autobus_id <> v_bus1 ORDER BY autobus_id LIMIT 1;

        SELECT empleado_id INTO v_cond1
        FROM conductor
        WHERE estado_actual IN ('disponible', 'asignado') AND vencimiento_licencia >= DATE '2027-03-01'
        ORDER BY empleado_id LIMIT 1;

        SELECT empleado_id INTO v_cond2
        FROM conductor
        WHERE estado_actual IN ('disponible', 'asignado') AND vencimiento_licencia >= DATE '2027-03-01' AND empleado_id <> v_cond1
        ORDER BY empleado_id LIMIT 1;

        -- 5 synthetic runs spanning all 5 states around cutoff 2026-12-14 18:00:00
        INSERT INTO corrida (autobus_id, ruta_id, fecha_hora_salida, tipo_corrida, estado, anden, puerta)
        VALUES (v_bus1, v_ruta_2t, TIMESTAMP '2026-12-14 08:00:00', 'de_paso', 'finalizada', 99, 25)
        RETURNING corrida_id INTO v_c_fin;

        INSERT INTO corrida (autobus_id, ruta_id, fecha_hora_salida, tipo_corrida, estado, anden, puerta)
        VALUES (v_bus2, v_ruta_long, TIMESTAMP '2026-12-14 17:30:00', 'directo', 'en_ruta', 100, 25)
        RETURNING corrida_id INTO v_c_ruta;

        INSERT INTO corrida (autobus_id, ruta_id, fecha_hora_salida, tipo_corrida, estado, anden, puerta)
        VALUES (v_bus1, v_ruta_2t, TIMESTAMP '2026-12-14 18:20:00', 'de_paso', 'abordando', 101, 26)
        RETURNING corrida_id INTO v_c_abrd;

        INSERT INTO corrida (autobus_id, ruta_id, fecha_hora_salida, tipo_corrida, estado, anden, puerta)
        VALUES (v_bus1, v_ruta_2t, TIMESTAMP '2026-12-18 10:00:00', 'de_paso', 'programada', 102, 26)
        RETURNING corrida_id INTO v_c_prog;

        INSERT INTO corrida (autobus_id, ruta_id, fecha_hora_salida, tipo_corrida, estado, anden, puerta)
        VALUES (v_bus1, v_ruta_2t, TIMESTAMP '2026-12-19 10:00:00', 'de_paso', 'cancelada', 103, 26)
        RETURNING corrida_id INTO v_c_canc;

        INSERT INTO _e2e_fx_corrida VALUES
            (v_c_fin, 'finalizada'),
            (v_c_ruta, 'en_ruta'),
            (v_c_abrd, 'abordando'),
            (v_c_prog, 'programada'),
            (v_c_canc, 'cancelada');

        INSERT INTO corrida_conductor (corrida_id, empleado_id, rol) VALUES
            (v_c_fin,  v_cond1, 'titular'),
            (v_c_ruta, v_cond1, 'titular'),
            (v_c_ruta, v_cond2, 'relevo'),
            (v_c_abrd, v_cond1, 'titular'),
            (v_c_prog, v_cond1, 'titular');

        -- Generate seats and disponibilidad for synthetic runs
        INSERT INTO asiento (corrida_id, numero_asiento)
        SELECT fx.corrida_id, gs::varchar(4)
        FROM _e2e_fx_corrida fx
        CROSS JOIN generate_series(1, 10) gs;

        INSERT INTO disponibilidad (asiento_id, tramo_id, estado, bloqueo_expira)
        SELECT a.asiento_id, tr.tramo_id, 'libre', NULL
        FROM _e2e_fx_corrida fx
        JOIN corrida co ON co.corrida_id = fx.corrida_id
        JOIN asiento a ON a.corrida_id = co.corrida_id
        JOIN tramo tr ON tr.ruta_id = co.ruta_id;

        -- Pick active wallet + contribuyente + tarifa types + categories
        SELECT cl.cliente_id, cu.cuenta_id, sm.saldo_max_id, cb.contribuyente_id,
               cb.rfc, cb.razon_social, cb.regimen_fiscal, cb.uso_cfdi, cb.codigo_postal
        INTO v_cli_id, v_cta_id, v_sm_id, v_cb_id, v_rfc, v_rs, v_reg, v_uso, v_cp
        FROM contribuyente cb
        JOIN cuenta cu ON cu.cuenta_id = cb.cuenta_id
        JOIN cliente cl ON cl.cliente_id = cu.cliente_id
        JOIN saldo_max sm ON sm.cuenta_id = cu.cuenta_id
        WHERE sm.saldo >= 500.00
          AND sm.fecha_vigencia >= DATE '2026-12-15'
          AND sm.fecha_creacion <= TIMESTAMP '2026-11-01 00:00:00'
        ORDER BY cb.contribuyente_id
        LIMIT 1;

        SELECT tipo_tarifa_id INTO v_tt_reg FROM tipo_tarifa WHERE nombre = 'Tarifa Regular';
        SELECT categoria_id INTO v_cat_ad FROM categoria_pasajero WHERE nombre = 'Adulto';
        SELECT categoria_id INTO v_cat_in FROM categoria_pasajero WHERE ocupa_asiento = FALSE LIMIT 1;

        v_p_base := v_precio_full;
        v_p_seg  := v_precio_full + 40.00;
        v_tot1   := v_p_seg + v_p_base + v_p_base + v_p_base + 40.00; -- 4 adult-like tickets + 1 infante w/ seguro
        v_sub1   := ROUND(v_tot1 / 1.16, 2);
        v_imp1   := v_tot1 - v_sub1;

        INSERT INTO factura (folio_factura, uuid_sat, contribuyente_id, rfc, razon_social, regimen_fiscal, uso_cfdi, codigo_postal, subtotal, impuestos, total, fecha, estatus)
        VALUES
            ('FAC-E2E-0001', gen_random_uuid(), v_cb_id, v_rfc, v_rs, v_reg, v_uso, v_cp, v_sub1, v_imp1, v_tot1, TIMESTAMP '2026-12-10 12:00:00', 'vigente'),
            ('FAC-E2E-0002', gen_random_uuid(), v_cb_id, v_rfc, v_rs, v_reg, v_uso, v_cp, ROUND(v_p_base/1.16,2), v_p_base - ROUND(v_p_base/1.16,2), v_p_base, TIMESTAMP '2026-12-01 10:00:00', 'cancelada');

        INSERT INTO carrito_reservacion (cliente_id, clave_reservacion, fecha_creacion, expira_en, total, estado, canal_venta)
        VALUES (v_cli_id, 'E2E-PAG01', TIMESTAMP '2026-12-10 11:30:00', TIMESTAMP '2026-12-10 13:00:00', v_tot1, 'pagado', 'web')
        RETURNING reservacion_id INTO v_res_pag;

        INSERT INTO carrito_reservacion (cliente_id, clave_reservacion, fecha_creacion, expira_en, total, estado, canal_venta)
        VALUES (v_cli_id, 'E2E-EXP01', TIMESTAMP '2026-12-05 10:00:00', TIMESTAMP '2026-12-05 12:00:00', v_p_base, 'expirado', 'web')
        RETURNING reservacion_id INTO v_res_exp;

        INSERT INTO carrito_reservacion (cliente_id, clave_reservacion, fecha_creacion, expira_en, total, estado, canal_venta)
        VALUES (v_cli_id, 'E2E-CAM01', TIMESTAMP '2026-12-11 10:00:00', TIMESTAMP '2026-12-11 11:30:00', v_p_base, 'pagado', 'taquilla')
        RETURNING reservacion_id INTO v_res_cam;

        -- Details in paid cart (including 1 seguro=TRUE, 3 cancelable, 1 Infante w/ seguro)
        INSERT INTO detalle_carrito (reservacion_id, tarifa_id, tipo_tarifa_id, categoria_id, nombre_pasajero, apellidos_pasajero, precio, seguro, estado)
        VALUES (v_res_pag, v_tarifa_full, v_tt_reg, v_cat_ad, 'Ana', 'Lopez', v_p_seg, TRUE, 'pagado')
        RETURNING detalle_id INTO v_det1;

        INSERT INTO detalle_carrito (reservacion_id, tarifa_id, tipo_tarifa_id, categoria_id, nombre_pasajero, apellidos_pasajero, precio, seguro, estado)
        VALUES (v_res_pag, v_tarifa_full, v_tt_reg, v_cat_ad, 'Luis', 'Lopez', v_p_base, FALSE, 'cancelado')
        RETURNING detalle_id INTO v_det2;

        INSERT INTO detalle_carrito (reservacion_id, tarifa_id, tipo_tarifa_id, categoria_id, nombre_pasajero, apellidos_pasajero, precio, seguro, estado)
        VALUES (v_res_pag, v_tarifa_full, v_tt_reg, v_cat_ad, 'Carlos', 'Lopez', v_p_base, FALSE, 'cancelado')
        RETURNING detalle_id INTO v_det3;

        INSERT INTO detalle_carrito (reservacion_id, tarifa_id, tipo_tarifa_id, categoria_id, nombre_pasajero, apellidos_pasajero, precio, seguro, estado)
        VALUES (v_res_pag, v_tarifa_full, v_tt_reg, v_cat_ad, 'Elena', 'Lopez', v_p_base, FALSE, 'cancelado')
        RETURNING detalle_id INTO v_det4;

        -- Infante with seguro=TRUE (occupies 0 seats)
        INSERT INTO detalle_carrito (reservacion_id, tarifa_id, tipo_tarifa_id, categoria_id, nombre_pasajero, apellidos_pasajero, precio, seguro, estado)
        VALUES (v_res_pag, v_tarifa_full, v_tt_reg, v_cat_in, 'Bebe', 'Lopez', 40.00, TRUE, 'pagado');

        -- Expired cart detail (must be 'cancelado')
        INSERT INTO detalle_carrito (reservacion_id, tarifa_id, tipo_tarifa_id, categoria_id, nombre_pasajero, apellidos_pasajero, precio, seguro, estado)
        VALUES (v_res_exp, v_tarifa_full, v_tt_reg, v_cat_ad, 'Expirado', 'User', v_p_base, FALSE, 'cancelado')
        RETURNING detalle_id INTO v_det_exp;

        -- Exchange cart details ('cambiado' + replacement 'pagado')
        INSERT INTO detalle_carrito (reservacion_id, tarifa_id, tipo_tarifa_id, categoria_id, nombre_pasajero, apellidos_pasajero, precio, seguro, estado)
        VALUES (v_res_cam, v_tarifa_full, v_tt_reg, v_cat_ad, 'Cambio', 'User', v_p_base, FALSE, 'cambiado')
        RETURNING detalle_id INTO v_det_cam_old;

        INSERT INTO detalle_carrito (reservacion_id, tarifa_id, tipo_tarifa_id, categoria_id, nombre_pasajero, apellidos_pasajero, precio, seguro, estado)
        VALUES (v_res_cam, v_tarifa_full, v_tt_reg, v_cat_ad, 'Cambio', 'User', v_p_base, FALSE, 'pagado')
        RETURNING detalle_id INTO v_det_cam_new;

        -- Link seats on v_c_fin (usado), v_c_prog (vendido/libre), v_c_abrd (libre expired)
        SELECT d.disponibilidad_id INTO v_disp1
        FROM disponibilidad d JOIN asiento a ON a.asiento_id = d.asiento_id
        WHERE a.corrida_id = v_c_fin AND a.numero_asiento = '1' LIMIT 1;

        SELECT d.disponibilidad_id INTO v_disp2
        FROM disponibilidad d JOIN asiento a ON a.asiento_id = d.asiento_id
        WHERE a.corrida_id = v_c_prog AND a.numero_asiento = '2' LIMIT 1;

        SELECT d.disponibilidad_id INTO v_disp3
        FROM disponibilidad d JOIN asiento a ON a.asiento_id = d.asiento_id
        WHERE a.corrida_id = v_c_prog AND a.numero_asiento = '3' LIMIT 1;

        SELECT d.disponibilidad_id INTO v_disp4
        FROM disponibilidad d JOIN asiento a ON a.asiento_id = d.asiento_id
        WHERE a.corrida_id = v_c_prog AND a.numero_asiento = '4' LIMIT 1;

        SELECT d.disponibilidad_id INTO v_disp_exp
        FROM disponibilidad d JOIN asiento a ON a.asiento_id = d.asiento_id
        WHERE a.corrida_id = v_c_abrd AND a.numero_asiento = '5' LIMIT 1;

        SELECT d.disponibilidad_id INTO v_disp_cam_old
        FROM disponibilidad d JOIN asiento a ON a.asiento_id = d.asiento_id
        WHERE a.corrida_id = v_c_abrd AND a.numero_asiento = '6' LIMIT 1;

        SELECT d.disponibilidad_id INTO v_disp_cam_new
        FROM disponibilidad d JOIN asiento a ON a.asiento_id = d.asiento_id
        WHERE a.corrida_id = v_c_prog AND a.numero_asiento = '7' LIMIT 1;

        UPDATE disponibilidad SET estado = 'vendido' WHERE disponibilidad_id IN (v_disp1, v_disp_cam_new);

        INSERT INTO detalle_disponibilidad (detalle_id, disponibilidad_id) VALUES
            (v_det1, v_disp1),
            (v_det2, v_disp2),
            (v_det3, v_disp3),
            (v_det4, v_disp4),
            (v_det_exp, v_disp_exp),
            (v_det_cam_old, v_disp_cam_old),
            (v_det_cam_new, v_disp_cam_new);

        -- Payments covering all 5 methods + rechazado
        INSERT INTO pago (reservacion_id, metodo_pago, monto, referencia, fecha_hora, estado)
        VALUES (v_res_pag, 'saldo_max', 200.00, 'SMX-E2E-001', TIMESTAMP '2026-12-10 11:35:00', 'aprobado')
        RETURNING pago_id INTO v_pago_sm;

        INSERT INTO pago (reservacion_id, metodo_pago, monto, referencia, fecha_hora, estado) VALUES
            (v_res_pag, 'tarjeta_credito', 100.00, NULL, TIMESTAMP '2026-12-10 11:32:00', 'rechazado'),
            (v_res_pag, 'tarjeta_debito', v_tot1 - 200.00, 'AUT-E2E-001', TIMESTAMP '2026-12-10 11:36:00', 'aprobado'),
            (v_res_cam, 'efectivo', v_p_base, 'TAQ-E2E-001', TIMESTAMP '2026-12-11 10:05:00', 'aprobado'),
            (v_res_cam, 'transferencia', 1.00, 'TRF-E2E-001', TIMESTAMP '2026-12-11 10:06:00', 'reembolsado');

        -- Tickets covering all 4 states (usado, cancelado, cambiado, vigente)
        INSERT INTO boleto (boleto_id, folio_factura, detalle_id, boleto_reemplazado_id, estado, fecha_emision) VALUES
            ('BOL-E2E-0001', 'FAC-E2E-0001', v_det1, NULL, 'usado', TIMESTAMP '2026-12-10 11:37:00'),
            ('BOL-E2E-0002', NULL, v_det2, NULL, 'cancelado', TIMESTAMP '2026-12-10 11:37:00'),
            ('BOL-E2E-0003', NULL, v_det3, NULL, 'cancelado', TIMESTAMP '2026-12-10 11:37:00'),
            ('BOL-E2E-0004', 'FAC-E2E-0002', v_det4, NULL, 'cancelado', TIMESTAMP '2026-12-10 11:37:00'),
            ('BOL-E2E-0005', NULL, v_det_cam_old, NULL, 'cambiado', TIMESTAMP '2026-12-11 10:07:00'),
            ('BOL-E2E-0006', NULL, v_det_cam_new, 'BOL-E2E-0005', 'vigente', TIMESTAMP '2026-12-11 10:08:00');

        -- Cancellations covering 100%, 80%, 50% tiers and abonado/reembolsado/pendiente
        INSERT INTO cancelacion (boleto_id, fecha_cancelacion, motivo, monto_reembolso, estado_reembolso)
        VALUES ('BOL-E2E-0002', TIMESTAMP '2026-12-12 09:00:00', 'Cambio de planes (>24h)', ROUND(v_p_base * 1.00, 2), 'abonado')
        RETURNING cancelacion_id INTO v_canc1;

        INSERT INTO cancelacion (boleto_id, fecha_cancelacion, motivo, monto_reembolso, estado_reembolso)
        VALUES ('BOL-E2E-0003', TIMESTAMP '2026-12-18 00:00:00' - INTERVAL '10 hours', 'Cambio de planes (6-24h)', ROUND(v_p_base * 0.80, 2), 'reembolsado')
        RETURNING cancelacion_id INTO v_canc2;

        INSERT INTO cancelacion (boleto_id, fecha_cancelacion, motivo, monto_reembolso, estado_reembolso)
        VALUES ('BOL-E2E-0004', TIMESTAMP '2026-12-18 08:00:00', 'Urgencia (<6h)', ROUND(v_p_base * 0.50, 2), 'pendiente')
        RETURNING cancelacion_id INTO v_canc3;

        -- Saldo Max ledger reconciliation
        INSERT INTO detalle_saldo_max (cancelacion_id, saldo_max_id, pago_id, tipo_movimiento, monto, fecha_hora, descripcion) VALUES
            (NULL, v_sm_id, v_pago_sm, 'cargo', 200.00, TIMESTAMP '2026-12-10 11:35:00', 'Pago E2E'),
            (v_canc1, v_sm_id, NULL, 'abono', ROUND(v_p_base * 1.00, 2), TIMESTAMP '2026-12-12 09:00:00', 'Abono E2E');

        UPDATE saldo_max
        SET saldo = saldo - 200.00 + ROUND(v_p_base * 1.00, 2)
        WHERE saldo_max_id = v_sm_id;
    ELSE
        RAISE NOTICE 'E2E_MODE=FULL: Stage 6 & factura populated; executing read-only operational verification (0 synthetic rows).';
        INSERT INTO _e2e_ctx VALUES (FALSE, NULL, NULL, NULL, NULL);
    END IF;
END $$;

-- ---------------------------------------------------------------------
-- [1] F1 (R5-Web) & F2 (R4-DDL) & F3 (R2-IDs): Catalogs, Schema & IDs
-- ---------------------------------------------------------------------
DO $$
DECLARE
    v_cnt INTEGER;
    v_bad INTEGER;
BEGIN
    -- F2: Zero triggers & zero user trigger functions & btree_gist present
    SELECT COUNT(*) INTO v_cnt
    FROM pg_trigger t
    JOIN pg_class c ON c.oid = t.tgrelid
    JOIN pg_namespace n ON n.oid = c.relnamespace
    WHERE n.nspname = 'public' AND NOT t.tgisinternal;
    IF v_cnt <> 0 THEN
        RAISE EXCEPTION 'F2 FAIL: Found % non-internal trigger(s) in public schema!', v_cnt;
    END IF;

    SELECT COUNT(*) INTO v_cnt
    FROM pg_proc p
    JOIN pg_namespace n ON n.oid = p.pronamespace
    WHERE n.nspname = 'public' AND p.prorettype = 'trigger'::regtype;
    IF v_cnt <> 0 THEN
        RAISE EXCEPTION 'F2 FAIL: Found % user trigger function(s) in public schema!', v_cnt;
    END IF;

    IF NOT EXISTS (SELECT 1 FROM pg_extension WHERE extname = 'btree_gist') THEN
        RAISE EXCEPTION 'F2 FAIL: btree_gist extension is not installed!';
    END IF;

    -- F2: All 30 tables present
    SELECT COUNT(*) INTO v_cnt
    FROM pg_tables
    WHERE schemaname = 'public'
      AND tablename IN (
        'estado','ciudad','terminal','ruta','tramo','marca','amenidad','marca_amenidad',
        'autobus','corrida','asiento','disponibilidad','empleado','conductor','corrida_conductor',
        'tipo_tarifa','categoria_pasajero','tarifa','cliente','cuenta','saldo_max',
        'carrito_reservacion','detalle_carrito','detalle_disponibilidad','pago',
        'contribuyente','factura','boleto','cancelacion','detalle_saldo_max'
      );
    IF v_cnt <> 30 THEN
        RAISE EXCEPTION 'F2 FAIL: Expected 30 domain tables in public, found %!', v_cnt;
    END IF;

    -- F2: All named R4 constraints & partial unique indexes exist
    SELECT COUNT(*) INTO v_cnt
    FROM pg_constraint
    WHERE conname IN (
        'uq_tramo_destino','ck_marca_clase','ck_autobus_asientos','ck_autobus_matricula',
        'ck_corrida_puerta_anden','ck_disponibilidad_bloqueo','ck_tarifa_precio',
        'ex_tarifa_sin_traslape','ck_cliente_correo','ck_cliente_celular',
        'ck_cuenta_fecha_nacimiento','ck_cuenta_codigo_postal','ck_saldo_max_vigencia',
        'ck_carrito_reservacion_expira','ck_pago_referencia_estado',
        'ck_contribuyente_rfc','ck_contribuyente_regimen','ck_contribuyente_cp',
        'ck_factura_rfc','ck_factura_regimen','ck_factura_cp',
        'ck_factura_total_positivo','ck_factura_uuid_vigente',
        'ck_detalle_saldo_max_tipo','uq_empleado_id_tipo','fk_conductor_empleado_tipo'
    );
    IF v_cnt <> 26 THEN
        RAISE EXCEPTION 'F2 FAIL: Expected 26 named R4 constraints in pg_constraint, found %!', v_cnt;
    END IF;

    SELECT COUNT(*) INTO v_cnt
    FROM pg_indexes
    WHERE schemaname = 'public'
      AND indexname IN (
        'uq_corrida_conductor_titular',
        'uq_detalle_saldo_max_cancelacion',
        'uq_detalle_saldo_max_pago'
      );
    IF v_cnt <> 3 THEN
        RAISE EXCEPTION 'F2 FAIL: Expected 3 R4 partial unique indexes, found %!', v_cnt;
    END IF;

    -- F1 & F3: Catalogs & explicit IDs / setval
    SELECT COUNT(*) INTO v_cnt FROM marca;
    IF v_cnt <> 4 THEN RAISE EXCEPTION 'F1/F3 FAIL: Expected 4 brands, got %', v_cnt; END IF;

    SELECT COUNT(*) INTO v_bad FROM marca
    WHERE (marca_id = 1 AND nombre = 'ADO Platino' AND clase_servicio = 'Lujo')
       OR (marca_id = 2 AND nombre = 'AU' AND clase_servicio = 'Económico')
       OR (marca_id = 3 AND nombre = 'ADO GL' AND clase_servicio = 'Ejecutivo')
       OR (marca_id = 4 AND nombre = 'ADO' AND clase_servicio = 'Primera');
    IF v_bad <> 4 THEN RAISE EXCEPTION 'F1/F3 FAIL: Brand ID/class mapping mismatch!'; END IF;

    SELECT COUNT(*) INTO v_cnt FROM amenidad;
    IF v_cnt <> 18 THEN RAISE EXCEPTION 'F1/F3 FAIL: Expected 18 amenities, got %', v_cnt; END IF;

    SELECT COUNT(*) INTO v_cnt FROM marca_amenidad;
    IF v_cnt <> 33 THEN RAISE EXCEPTION 'F1 FAIL: Expected 33 marca_amenidad links, got %', v_cnt; END IF;

    SELECT COUNT(*) INTO v_cnt FROM autobus;
    IF v_cnt <> 8500 THEN RAISE EXCEPTION 'F3 FAIL: Expected 8500 buses, got %', v_cnt; END IF;

    IF EXISTS (SELECT 1 FROM autobus GROUP BY marca_id HAVING COUNT(*) <> 2125) THEN
        RAISE EXCEPTION 'F1/F3 FAIL: Expected 2125 buses per brand!';
    END IF;

    IF (SELECT last_value FROM pg_sequences WHERE sequencename = 'marca_marca_id_seq') < 4
       OR (SELECT last_value FROM pg_sequences WHERE sequencename = 'amenidad_amenidad_id_seq') < 18
       OR (SELECT last_value FROM pg_sequences WHERE sequencename = 'autobus_autobus_id_seq') < 8500 THEN
        RAISE EXCEPTION 'F3 FAIL: setval sequence sync behind MAX(id) on marca/amenidad/autobus!';
    END IF;

    SELECT COUNT(*) INTO v_cnt FROM categoria_pasajero;
    IF v_cnt <> 9 THEN RAISE EXCEPTION 'F1 FAIL: Expected 9 passenger categories, got %', v_cnt; END IF;

    IF NOT EXISTS (SELECT 1 FROM categoria_pasajero WHERE nombre ILIKE 'Infante%' AND porcentaje_descuento = 100.00 AND ocupa_asiento = FALSE) THEN
        RAISE EXCEPTION 'F1 FAIL: Infante category invariant missing!';
    END IF;

    SELECT COUNT(*) INTO v_cnt FROM tipo_tarifa;
    IF v_cnt <> 6 THEN RAISE EXCEPTION 'F1 FAIL: Expected 6 tariff types, got %', v_cnt; END IF;
END $$;

-- ---------------------------------------------------------------------
-- [2] F9 (R1-48Terms): 394 Terminals (346 Active / 48 Zero-Run/Zero-Staff)
-- ---------------------------------------------------------------------
DO $$
DECLARE
    v_total      INTEGER;
    v_unused     INTEGER;
    v_unused_emp INTEGER;
    v_unused_tar INTEGER;
    v_rep_cnt    INTEGER;
BEGIN
    SELECT COUNT(*) INTO v_total FROM terminal;
    IF v_total <> 394 THEN
        RAISE EXCEPTION 'F9 FAIL: Expected 394 terminals, found %', v_total;
    END IF;

    WITH active_terms AS (
        SELECT terminal_origen_id AS terminal_id FROM tramo
        UNION
        SELECT terminal_destino_id AS terminal_id FROM tramo
    )
    SELECT COUNT(*) INTO v_unused
    FROM terminal t
    WHERE NOT EXISTS (SELECT 1 FROM active_terms a WHERE a.terminal_id = t.terminal_id);

    IF v_unused <> 48 THEN
        RAISE EXCEPTION 'F9 FAIL: Expected exactly 48 zero-tramo terminals (346 active), found %!', v_unused;
    END IF;

    -- Confirm representative unverified terminals (14, 85, 104, 105, 113, 231) are among the 48 unused
    SELECT COUNT(*) INTO v_rep_cnt
    FROM terminal t
    WHERE t.terminal_id IN (14, 85, 104, 105, 113, 231)
      AND NOT EXISTS (SELECT 1 FROM tramo tr WHERE tr.terminal_origen_id = t.terminal_id OR tr.terminal_destino_id = t.terminal_id);
    IF v_rep_cnt <> 6 THEN
        RAISE EXCEPTION 'F9 FAIL: Representative unverified terminals (14,85,104,105,113,231) have unexpected tramos!';
    END IF;

    -- Confirm the 48 unused terminals also have 0 employees and 0 tariffs
    WITH unused_terms AS (
        SELECT t.terminal_id
        FROM terminal t
        WHERE NOT EXISTS (
            SELECT 1 FROM tramo tr WHERE tr.terminal_origen_id = t.terminal_id OR tr.terminal_destino_id = t.terminal_id
        )
    )
    SELECT (SELECT COUNT(*) FROM empleado e JOIN unused_terms u ON u.terminal_id = e.terminal_id),
           (SELECT COUNT(*) FROM tarifa tf JOIN unused_terms u ON u.terminal_id IN (tf.terminal_origen_id, tf.terminal_destino_id))
    INTO v_unused_emp, v_unused_tar;

    IF v_unused_emp <> 0 OR v_unused_tar <> 0 THEN
        RAISE EXCEPTION 'F9 FAIL: 48 unused terminals have staff (%) or tariffs (%)!', v_unused_emp, v_unused_tar;
    END IF;
END $$;

-- ---------------------------------------------------------------------
-- [3] F6 (R3-Staff) & F7 (R3-Identity): Staffing, Conductors & Identities
-- ---------------------------------------------------------------------
DO $$
DECLARE
    v_mecanicos   INTEGER;
    v_tapo_staff  INTEGER;
    v_small_staff INTEGER;
    v_orphan_cond INTEGER;
    v_non_cond    INTEGER;
    v_bad_lic     INTEGER;
    v_cli_cnt     INTEGER;
    v_cta_cnt     INTEGER;
    v_cb_cnt      INTEGER;
    v_pf_mismatch INTEGER;
    v_pm_cnt      INTEGER;
BEGIN
    SELECT COUNT(*) INTO v_mecanicos FROM empleado WHERE tipo_empleado = 'mecanico';
    IF v_mecanicos <= 0 THEN
        RAISE EXCEPTION 'F6 FAIL: No mecanico employees found!';
    END IF;

    -- Proportional staffing: TAPO (terminal_id=1) > typical small terminal > 0
    SELECT COUNT(*) INTO v_tapo_staff FROM empleado WHERE terminal_id = 1;
    SELECT MIN(cnt) INTO v_small_staff FROM (
        SELECT COUNT(*) AS cnt FROM empleado GROUP BY terminal_id
    ) s;
    IF v_tapo_staff <= v_small_staff OR v_small_staff <= 0 THEN
        RAISE EXCEPTION 'F6 FAIL: Staffing not proportional (TAPO=%, min_active=%)!', v_tapo_staff, v_small_staff;
    END IF;

    -- Every 'conductor' employee has a conductor row; 0 non-conductors in conductor
    SELECT COUNT(*) INTO v_orphan_cond
    FROM empleado e
    WHERE e.tipo_empleado = 'conductor'
      AND NOT EXISTS (SELECT 1 FROM conductor c WHERE c.empleado_id = e.empleado_id);
    IF v_orphan_cond <> 0 THEN
        RAISE EXCEPTION 'F6 FAIL: % conductor employees missing from conductor table!', v_orphan_cond;
    END IF;

    SELECT COUNT(*) INTO v_non_cond
    FROM conductor c
    JOIN empleado e ON e.empleado_id = c.empleado_id
    WHERE e.tipo_empleado <> 'conductor' OR c.tipo_empleado <> 'conductor';
    IF v_non_cond <> 0 THEN
        RAISE EXCEPTION 'F6/F2 FAIL: % non-conductor rows found in conductor table!', v_non_cond;
    END IF;

    -- License code format: <codigo_estado><7-digit padded empleado_id>
    SELECT COUNT(*) INTO v_bad_lic
    FROM conductor c
    JOIN empleado e ON e.empleado_id = c.empleado_id
    JOIN terminal t ON t.terminal_id = e.terminal_id
    JOIN ciudad ci ON ci.ciudad_id = t.ciudad_id
    JOIN estado es ON es.estado_id = ci.estado_id
    WHERE c.numero_licencia <> es.codigo_estado || lpad(e.empleado_id::text, 7, '0');
    IF v_bad_lic <> 0 THEN
        RAISE EXCEPTION 'F6 FAIL: % conductors have mismatched license format!', v_bad_lic;
    END IF;

    -- F7: Client / Account / Contribuyente alignment
    SELECT COUNT(*) INTO v_cli_cnt FROM cliente;
    SELECT COUNT(*) INTO v_cta_cnt FROM cuenta;
    SELECT COUNT(*) INTO v_cb_cnt  FROM contribuyente;
    IF v_cli_cnt <> 2000 OR v_cta_cnt <> 1400 OR v_cb_cnt <> 50 THEN
        RAISE EXCEPTION 'F7 FAIL: Expected 2000 clientes, 1400 cuentas, 50 contribuyentes; got %, %, %!', v_cli_cnt, v_cta_cnt, v_cb_cnt;
    END IF;

    SELECT COUNT(*) INTO v_pf_mismatch
    FROM contribuyente cb
    JOIN cuenta cu ON cu.cuenta_id = cb.cuenta_id
    JOIN cliente cl ON cl.cliente_id = cu.cliente_id
    WHERE LENGTH(cb.rfc) = 13 AND cb.correo <> cl.correo;
    IF v_pf_mismatch <> 0 THEN
        RAISE EXCEPTION 'F7 FAIL: % persona fisica contribuyentes have correo <> cliente.correo!', v_pf_mismatch;
    END IF;

    SELECT COUNT(*) INTO v_pm_cnt FROM contribuyente WHERE LENGTH(rfc) = 12;
    IF v_pm_cnt <> 5 THEN
        RAISE EXCEPTION 'F7 FAIL: Expected 5 persona moral contribuyentes (12-char RFC), got %!', v_pm_cnt;
    END IF;
END $$;

-- ---------------------------------------------------------------------
-- [4] F8 (R1-Cutoff) & NOM-087 Driver Checks
-- ---------------------------------------------------------------------
DO $$
DECLARE
    v_is_pre_m4   BOOLEAN;
    v_out_range   INTEGER;
    v_bad_states  INTEGER;
    v_state_cnt   INTEGER;
    v_missing_tit INTEGER;
    v_missing_rel INTEGER;
    v_exp_lic     INTEGER;
    v_bus_ovl     INTEGER;
    v_anden_ovl   INTEGER;
BEGIN
    SELECT is_pre_m4 INTO v_is_pre_m4 FROM _e2e_ctx;

    IF NOT v_is_pre_m4 THEN
        -- FULL mode: check ALL 93,947+ corridas
        SELECT COUNT(*) INTO v_out_range
        FROM corrida
        WHERE fecha_hora_salida < TIMESTAMP '2026-12-14 00:00:00'
           OR fecha_hora_salida > TIMESTAMP '2027-02-28 23:59:59';
        IF v_out_range <> 0 THEN
            RAISE EXCEPTION 'F8 FAIL: % corridas outside 2026-12-14..2027-02-28!', v_out_range;
        END IF;

        SELECT COUNT(DISTINCT estado) INTO v_state_cnt FROM corrida;
        IF v_state_cnt <> 5 THEN
            RAISE EXCEPTION 'F8 FAIL: Expected all 5 corrida states present, found %!', v_state_cnt;
        END IF;

        WITH dur AS (
            SELECT ruta_id, (MAX(min_llegada) - MIN(min_salida)) * INTERVAL '1 minute' AS duracion,
                   MAX(min_llegada) - MIN(min_salida) AS dur_min
            FROM tramo
            GROUP BY ruta_id
        )
        SELECT COUNT(*) INTO v_bad_states
        FROM corrida co
        JOIN dur d ON d.ruta_id = co.ruta_id
        WHERE co.estado <> 'cancelada'
          AND (
            (co.estado = 'finalizada' AND co.fecha_hora_salida + d.duracion >  TIMESTAMP '2026-12-14 18:00:00')
         OR (co.estado = 'en_ruta'    AND NOT (co.fecha_hora_salida <= TIMESTAMP '2026-12-14 18:00:00' AND co.fecha_hora_salida + d.duracion > TIMESTAMP '2026-12-14 18:00:00'))
         OR (co.estado = 'abordando'  AND NOT (co.fecha_hora_salida >  TIMESTAMP '2026-12-14 18:00:00' AND co.fecha_hora_salida <= TIMESTAMP '2026-12-14 18:30:00'))
         OR (co.estado = 'programada' AND co.fecha_hora_salida <= TIMESTAMP '2026-12-14 18:30:00')
          );
        IF v_bad_states <> 0 THEN
            RAISE EXCEPTION 'F8 FAIL: % corridas have state inconsistent with cutoff 2026-12-14 18:00:00!', v_bad_states;
        END IF;

        -- Active runs missing titular or >300 min missing relevo or expired license
        SELECT COUNT(*) INTO v_missing_tit
        FROM corrida co
        WHERE co.estado <> 'cancelada'
          AND NOT EXISTS (SELECT 1 FROM corrida_conductor cc WHERE cc.corrida_id = co.corrida_id AND cc.rol = 'titular');
        IF v_missing_tit <> 0 THEN
            RAISE EXCEPTION 'F6 FAIL: % active corridas missing titular driver!', v_missing_tit;
        END IF;

        WITH long_runs AS (
            SELECT ruta_id FROM tramo GROUP BY ruta_id HAVING MAX(min_llegada) - MIN(min_salida) > 300
        )
        SELECT COUNT(*) INTO v_missing_rel
        FROM corrida co
        JOIN long_runs lr ON lr.ruta_id = co.ruta_id
        WHERE co.estado <> 'cancelada'
          AND NOT EXISTS (SELECT 1 FROM corrida_conductor cc WHERE cc.corrida_id = co.corrida_id AND cc.rol = 'relevo');
        IF v_missing_rel <> 0 THEN
            RAISE EXCEPTION 'F6 FAIL: % >300 min active corridas missing relevo driver!', v_missing_rel;
        END IF;

        SELECT COUNT(*) INTO v_exp_lic
        FROM corrida_conductor cc
        JOIN corrida co ON co.corrida_id = cc.corrida_id
        JOIN conductor cd ON cd.empleado_id = cc.empleado_id
        WHERE cd.vencimiento_licencia < co.fecha_hora_salida::date;
        IF v_exp_lic <> 0 THEN
            RAISE EXCEPTION 'F6 FAIL: % driver assignments have expired license!', v_exp_lic;
        END IF;

        -- Bus 1h cleaning & origin anden 30m non-overlap
        WITH runs AS (
            SELECT co.corrida_id, co.autobus_id, co.fecha_hora_salida AS ini,
                   co.fecha_hora_salida + (MAX(tr.min_llegada) - MIN(tr.min_salida)) * INTERVAL '1 minute' + INTERVAL '1 hour' AS fin_limp,
                   MIN(CASE WHEN tr.secuencia = 1 THEN tr.terminal_origen_id END) AS orig_id,
                   co.anden
            FROM corrida co
            JOIN tramo tr ON tr.ruta_id = co.ruta_id
            WHERE co.estado <> 'cancelada'
            GROUP BY co.corrida_id, co.autobus_id, co.fecha_hora_salida, co.anden
        ),
        bus_lag AS (
            SELECT autobus_id, ini, LAG(fin_limp) OVER (PARTITION BY autobus_id ORDER BY ini, corrida_id) AS prev_fin
            FROM runs
        ),
        anden_lag AS (
            SELECT orig_id, anden, ini, LAG(ini) OVER (PARTITION BY orig_id, anden ORDER BY ini, corrida_id) AS prev_ini
            FROM runs
        )
        SELECT (SELECT COUNT(*) FROM bus_lag WHERE prev_fin > ini),
               (SELECT COUNT(*) FROM anden_lag WHERE prev_ini IS NOT NULL AND ini < prev_ini + INTERVAL '30 minutes')
        INTO v_bus_ovl, v_anden_ovl;

        IF v_bus_ovl <> 0 OR v_anden_ovl <> 0 THEN
            RAISE EXCEPTION 'F12 FAIL: Bus overlap (%) or anden <30m overlap (%)!', v_bus_ovl, v_anden_ovl;
        END IF;
    ELSE
        -- PRE_M4 mode: verify synthetic cutoff runs + NOM-087 on fixture runs
        SELECT COUNT(DISTINCT co.estado) INTO v_state_cnt
        FROM _e2e_fx_corrida fx JOIN corrida co ON co.corrida_id = fx.corrida_id;
        IF v_state_cnt <> 5 THEN
            RAISE EXCEPTION 'F8(PRE_M4) FAIL: Expected 5 fixture states, got %!', v_state_cnt;
        END IF;

        WITH dur AS (
            SELECT ruta_id, (MAX(min_llegada) - MIN(min_salida)) * INTERVAL '1 minute' AS duracion
            FROM tramo GROUP BY ruta_id
        )
        SELECT COUNT(*) INTO v_bad_states
        FROM _e2e_fx_corrida fx
        JOIN corrida co ON co.corrida_id = fx.corrida_id
        JOIN dur d ON d.ruta_id = co.ruta_id
        WHERE co.estado <> fx.expected_estado
           OR (co.estado = 'finalizada' AND co.fecha_hora_salida + d.duracion > TIMESTAMP '2026-12-14 18:00:00')
           OR (co.estado = 'en_ruta'    AND NOT (co.fecha_hora_salida <= TIMESTAMP '2026-12-14 18:00:00' AND co.fecha_hora_salida + d.duracion > TIMESTAMP '2026-12-14 18:00:00'))
           OR (co.estado = 'abordando'  AND NOT (co.fecha_hora_salida > TIMESTAMP '2026-12-14 18:00:00' AND co.fecha_hora_salida <= TIMESTAMP '2026-12-14 18:30:00'))
           OR (co.estado = 'programada' AND co.fecha_hora_salida <= TIMESTAMP '2026-12-14 18:30:00');
        IF v_bad_states <> 0 THEN
            RAISE EXCEPTION 'F8(PRE_M4) FAIL: % fixture runs failed cutoff check!', v_bad_states;
        END IF;

        SELECT COUNT(*) INTO v_missing_rel
        FROM _e2e_fx_corrida fx
        JOIN corrida co ON co.corrida_id = fx.corrida_id
        WHERE co.estado = 'en_ruta'
          AND (NOT EXISTS (SELECT 1 FROM corrida_conductor cc WHERE cc.corrida_id = co.corrida_id AND cc.rol = 'titular')
            OR NOT EXISTS (SELECT 1 FROM corrida_conductor cc WHERE cc.corrida_id = co.corrida_id AND cc.rol = 'relevo'));
        IF v_missing_rel <> 0 THEN
            RAISE EXCEPTION 'F6(PRE_M4) FAIL: Long-haul en_ruta fixture missing titular or relevo!';
        END IF;
    END IF;
END $$;

-- ---------------------------------------------------------------------
-- [5] F10 (R2-Tariffs): Sub-Tramo <= Full Route, Symmetry <= 1.5x, Brand Hierarchy
-- ---------------------------------------------------------------------
DO $$
DECLARE
    v_is_pre_m4 BOOLEAN;
    v_win_ini   DATE;
    v_sub_anom  INTEGER;
    v_sym_anom  INTEGER;
    v_brand_bad INTEGER;
    v_cnt       INTEGER;
BEGIN
    SELECT is_pre_m4, win_ini INTO v_is_pre_m4, v_win_ini FROM _e2e_ctx;

    IF NOT v_is_pre_m4 THEN
        SELECT COUNT(*) INTO v_cnt FROM tarifa;
        IF v_cnt < 25200 THEN
            RAISE EXCEPTION 'F10 FAIL: Expected >= 25200 tariffs, found %!', v_cnt;
        END IF;
    END IF;

    -- Scope to clean fixture window in PRE_M4, or ALL tariffs in FULL mode
    WITH scoped_tarifa AS (
        SELECT * FROM tarifa
        WHERE (NOT v_is_pre_m4) OR vigencia_inicio = v_win_ini
    ),
    ruta_extremos AS (
        SELECT ruta_id,
               MIN(CASE WHEN secuencia = 1 THEN terminal_origen_id END) AS full_orig,
               MAX(CASE WHEN secuencia = max_sec THEN terminal_destino_id END) AS full_dest
        FROM (
            SELECT ruta_id, secuencia, terminal_origen_id, terminal_destino_id,
                   MAX(secuencia) OVER (PARTITION BY ruta_id) AS max_sec
            FROM tramo
        ) s
        GROUP BY ruta_id
    ),
    sub_pairs AS (
        SELECT DISTINCT r.ruta_id, t_sub.terminal_origen_id AS sub_orig, t_sub.terminal_destino_id AS sub_dest,
               r.full_orig, r.full_dest
        FROM tramo t_sub
        JOIN ruta_extremos r ON r.ruta_id = t_sub.ruta_id
        WHERE NOT (t_sub.terminal_origen_id = r.full_orig AND t_sub.terminal_destino_id = r.full_dest)
    )
    SELECT COUNT(*) INTO v_sub_anom
    FROM sub_pairs sp
    JOIN scoped_tarifa tf_sub  ON tf_sub.terminal_origen_id = sp.sub_orig AND tf_sub.terminal_destino_id = sp.sub_dest
    JOIN scoped_tarifa tf_full ON tf_full.terminal_origen_id = sp.full_orig AND tf_full.terminal_destino_id = sp.full_dest
                              AND tf_full.marca_id = tf_sub.marca_id
                              AND daterange(tf_sub.vigencia_inicio, tf_sub.vigencia_fin, '[]')
                                  && daterange(tf_full.vigencia_inicio, tf_full.vigencia_fin, '[]')
    WHERE tf_sub.precio_base > tf_full.precio_base;

    IF v_sub_anom <> 0 THEN
        RAISE EXCEPTION 'F10 FAIL: Found % sub-tramo(s) more expensive than full route!', v_sub_anom;
    END IF;

    WITH scoped_tarifa AS (
        SELECT * FROM tarifa
        WHERE (NOT v_is_pre_m4) OR vigencia_inicio = v_win_ini
    )
    SELECT COUNT(*) INTO v_sym_anom
    FROM scoped_tarifa a
    JOIN scoped_tarifa b
      ON a.terminal_origen_id = b.terminal_destino_id
     AND a.terminal_destino_id = b.terminal_origen_id
     AND a.marca_id = b.marca_id
     AND daterange(a.vigencia_inicio, a.vigencia_fin, '[]') && daterange(b.vigencia_inicio, b.vigencia_fin, '[]')
     AND a.tarifa_id < b.tarifa_id
    WHERE GREATEST(a.precio_base, b.precio_base) > LEAST(a.precio_base, b.precio_base) * 1.5;

    IF v_sym_anom <> 0 THEN
        RAISE EXCEPTION 'F10 FAIL: Found % A->B vs B->A tariff pair(s) with > 1.5x asymmetry!', v_sym_anom;
    END IF;

    -- Brand hierarchy: Platino (1) >= GL (3) >= ADO (4) >= AU (2)
    WITH scoped_tarifa AS (
        SELECT * FROM tarifa
        WHERE (NOT v_is_pre_m4) OR vigencia_inicio = v_win_ini
    ),
    piv AS (
        SELECT terminal_origen_id, terminal_destino_id, vigencia_inicio,
               MAX(CASE WHEN marca_id = 1 THEN precio_base END) AS p_plat,
               MAX(CASE WHEN marca_id = 3 THEN precio_base END) AS p_gl,
               MAX(CASE WHEN marca_id = 4 THEN precio_base END) AS p_ado,
               MAX(CASE WHEN marca_id = 2 THEN precio_base END) AS p_au
        FROM scoped_tarifa
        GROUP BY terminal_origen_id, terminal_destino_id, vigencia_inicio
    )
    SELECT COUNT(*) INTO v_brand_bad
    FROM piv
    WHERE (p_plat IS NOT NULL AND p_gl  IS NOT NULL AND p_plat < p_gl)
       OR (p_gl   IS NOT NULL AND p_ado IS NOT NULL AND p_gl   < p_ado)
       OR (p_ado  IS NOT NULL AND p_au  IS NOT NULL AND p_ado  < p_au);

    IF v_brand_bad <> 0 THEN
        RAISE EXCEPTION 'F10/F1 FAIL: % O-D pairs violate brand hierarchy (Platino >= GL >= ADO >= AU)!', v_brand_bad;
    END IF;
END $$;

-- ---------------------------------------------------------------------
-- [6] F11 (R2-Sales/Invoices), F4 (LoadOrder), F8 (States/Tiers), F12 (Capacity)
-- ---------------------------------------------------------------------
DO $$
DECLARE
    v_is_pre_m4    BOOLEAN;
    v_fac_cnt      INTEGER;
    v_fac_min      TEXT;
    v_fac_max      TEXT;
    v_orphan_fac   INTEGER;
    v_bad_window   INTEGER;
    v_null_uuid    INTEGER;
    v_canc_active  INTEGER;
    v_exp_pend     INTEGER;
    v_exp_held     INTEGER;
    v_bad_seguro   INTEGER;
    v_boleto_st    INTEGER;
    v_canc_st      INTEGER;
    v_canc_ts      INTEGER;
    v_tier_100     INTEGER;
    v_tier_80      INTEGER;
    v_tier_50      INTEGER;
    v_oversell     INTEGER;
    v_inf_seats    INTEGER;
    v_fac_owner    INTEGER;
BEGIN
    SELECT is_pre_m4 INTO v_is_pre_m4 FROM _e2e_ctx;

    IF NOT v_is_pre_m4 THEN
        SELECT COUNT(*), MIN(folio_factura), MAX(folio_factura)
        INTO v_fac_cnt, v_fac_min, v_fac_max
        FROM factura;
        IF v_fac_cnt <> 2000 OR v_fac_min <> 'FAC-000001' OR v_fac_max <> 'FAC-002000' THEN
            RAISE EXCEPTION 'F11 FAIL: Expected 2000 invoices FAC-000001..FAC-002000, got cnt=%, min=%, max=%!', v_fac_cnt, v_fac_min, v_fac_max;
        END IF;
    END IF;

    -- 0 orphan invoices (every factura has >= 1 boleto)
    SELECT COUNT(*) INTO v_orphan_fac
    FROM factura f
    WHERE NOT EXISTS (SELECT 1 FROM boleto b WHERE b.folio_factura = f.folio_factura);
    IF v_orphan_fac <> 0 THEN
        RAISE EXCEPTION 'F11 FAIL: Found % orphan invoice(s) without tickets!', v_orphan_fac;
    END IF;

    -- 90-day purchase window ending 2026-12-14 18:00:00
    SELECT COUNT(*) INTO v_bad_window
    FROM carrito_reservacion
    WHERE fecha_creacion < TIMESTAMP '2026-09-15 18:00:00'
       OR fecha_creacion > TIMESTAMP '2026-12-14 18:00:00';
    IF v_bad_window <> 0 THEN
        RAISE EXCEPTION 'F11 FAIL: Found % carts outside 90-day window [2026-09-15 18:00, 2026-12-14 18:00]!', v_bad_window;
    END IF;

    -- uuid_sat non-null on vigente invoices & 0 canceled invoices on active tickets
    SELECT COUNT(*) INTO v_null_uuid FROM factura WHERE estatus = 'vigente' AND uuid_sat IS NULL;
    IF v_null_uuid <> 0 THEN
        RAISE EXCEPTION 'F11 FAIL: % vigente invoices have uuid_sat IS NULL!', v_null_uuid;
    END IF;

    SELECT COUNT(*) INTO v_canc_active
    FROM factura f
    JOIN boleto b ON b.folio_factura = f.folio_factura
    WHERE f.estatus = 'cancelada' AND b.estado IN ('vigente', 'usado');
    IF v_canc_active <> 0 THEN
        RAISE EXCEPTION 'F11 FAIL: % canceled invoices linked to active tickets!', v_canc_active;
    END IF;

    -- Invoice owner alignment (contribuyente -> cuenta -> cliente matches carrito.cliente_id)
    SELECT COUNT(*) INTO v_fac_owner
    FROM boleto b
    JOIN factura f ON f.folio_factura = b.folio_factura
    JOIN contribuyente cb ON cb.contribuyente_id = f.contribuyente_id
    JOIN cuenta cu ON cu.cuenta_id = cb.cuenta_id
    JOIN detalle_carrito dc ON dc.detalle_id = b.detalle_id
    JOIN carrito_reservacion cr ON cr.reservacion_id = dc.reservacion_id
    WHERE cu.cliente_id <> cr.cliente_id;
    IF v_fac_owner <> 0 THEN
        RAISE EXCEPTION 'F4/F11 FAIL: % invoiced tickets belong to a different cliente than factura.contribuyente!', v_fac_owner;
    END IF;

    -- Expired carts: 0 pending details, 0 held seats
    SELECT COUNT(*) INTO v_exp_pend
    FROM carrito_reservacion cr
    JOIN detalle_carrito dc ON dc.reservacion_id = cr.reservacion_id
    WHERE cr.estado = 'expirado' AND dc.estado = 'pendiente';
    IF v_exp_pend <> 0 THEN
        RAISE EXCEPTION 'F11 FAIL: % expired carts still have pendiente detalle_carrito!', v_exp_pend;
    END IF;

    SELECT COUNT(*) INTO v_exp_held
    FROM carrito_reservacion cr
    JOIN detalle_carrito dc ON dc.reservacion_id = cr.reservacion_id
    JOIN detalle_disponibilidad dd ON dd.detalle_id = dc.detalle_id
    JOIN disponibilidad d ON d.disponibilidad_id = dd.disponibilidad_id
    WHERE cr.estado = 'expirado' AND d.estado = 'bloqueado';
    IF v_exp_held <> 0 THEN
        RAISE EXCEPTION 'F11/F12 FAIL: % expired carts still hold bloqueado seats!', v_exp_held;
    END IF;

    -- Real cost added when seguro = TRUE
    SELECT COUNT(*) INTO v_bad_seguro
    FROM detalle_carrito dc
    JOIN tarifa tf ON tf.tarifa_id = dc.tarifa_id
    JOIN tipo_tarifa tt ON tt.tipo_tarifa_id = dc.tipo_tarifa_id
    JOIN categoria_pasajero cp ON cp.categoria_id = dc.categoria_id
    WHERE dc.seguro = TRUE
      AND dc.precio <= ROUND(tf.precio_base * (1 - tt.porcentaje_descuento / 100.0) * (1 - cp.porcentaje_descuento / 100.0), 2);
    IF v_bad_seguro <> 0 THEN
        RAISE EXCEPTION 'F11 FAIL: % seguro=TRUE items do not include a positive insurance surcharge!', v_bad_seguro;
    END IF;

    -- Infante (ocupa_asiento = FALSE) must hold 0 rows in detalle_disponibilidad
    SELECT COUNT(*) INTO v_inf_seats
    FROM detalle_carrito dc
    JOIN categoria_pasajero cp ON cp.categoria_id = dc.categoria_id
    JOIN detalle_disponibilidad dd ON dd.detalle_id = dc.detalle_id
    WHERE cp.ocupa_asiento = FALSE;
    IF v_inf_seats <> 0 THEN
        RAISE EXCEPTION 'F12 FAIL: % non-seat Infante details have seat rows in detalle_disponibilidad!', v_inf_seats;
    END IF;

    -- Zero seat overselling (max 1 non-cancelled/non-cambiado detail per disponibilidad_id)
    SELECT COUNT(*) INTO v_oversell
    FROM (
        SELECT dd.disponibilidad_id
        FROM detalle_disponibilidad dd
        JOIN detalle_carrito dc ON dc.detalle_id = dd.detalle_id
        WHERE dc.estado IN ('pendiente', 'pagado')
        GROUP BY dd.disponibilidad_id
        HAVING COUNT(*) > 1
    ) o;
    IF v_oversell <> 0 THEN
        RAISE EXCEPTION 'F12 FAIL: % disponibilidad slots oversold by active detalle_carrito rows!', v_oversell;
    END IF;

    -- F8: Ticket & cancellation state + refund tier distribution
    SELECT COUNT(DISTINCT estado) INTO v_boleto_st FROM boleto;
    IF v_boleto_st <> 4 THEN
        RAISE EXCEPTION 'F8 FAIL: Expected all 4 boleto states (vigente,usado,cancelado,cambiado), found %!', v_boleto_st;
    END IF;

    SELECT COUNT(DISTINCT estado_reembolso), COUNT(DISTINCT fecha_cancelacion)
    INTO v_canc_st, v_canc_ts
    FROM cancelacion
    WHERE estado_reembolso IN ('reembolsado', 'abonado', 'pendiente');
    IF v_canc_st < 3 OR v_canc_ts < 3 THEN
        RAISE EXCEPTION 'F8 FAIL: Missing cancelacion states (%) or single-timestamp anomaly (%)!', v_canc_st, v_canc_ts;
    END IF;

    SELECT COUNT(*) FILTER (WHERE dc.precio > 0 AND ABS(cn.monto_reembolso - ROUND(dc.precio * 1.00, 2)) <= 0.05),
           COUNT(*) FILTER (WHERE dc.precio > 0 AND ABS(cn.monto_reembolso - ROUND(dc.precio * 0.80, 2)) <= 0.05),
           COUNT(*) FILTER (WHERE dc.precio > 0 AND ABS(cn.monto_reembolso - ROUND(dc.precio * 0.50, 2)) <= 0.05)
    INTO v_tier_100, v_tier_80, v_tier_50
    FROM cancelacion cn
    JOIN boleto b ON b.boleto_id = cn.boleto_id
    JOIN detalle_carrito dc ON dc.detalle_id = b.detalle_id;

    IF v_tier_100 = 0 OR v_tier_80 = 0 OR v_tier_50 = 0 THEN
        RAISE EXCEPTION 'F8 FAIL: Missing refund tier(s): 100%%=%, 80%%=%, 50%%=%!', v_tier_100, v_tier_80, v_tier_50;
    END IF;
END $$;

-- ---------------------------------------------------------------------
-- [7] F5 (R3-Wallet): Saldo Max Vigencias & Ledger Reconciliation
-- ---------------------------------------------------------------------
DO $$
DECLARE
    v_sm_cnt     INTEGER;
    v_bad_vig    INTEGER;
    v_neg_bal    INTEGER;
    v_miss_abono INTEGER;
    v_miss_cargo INTEGER;
    v_bad_amt    INTEGER;
    v_bad_wallet INTEGER;
    v_sm_pay_cnt INTEGER;
    v_abono_cnt  INTEGER;
BEGIN
    SELECT COUNT(*) INTO v_sm_cnt FROM saldo_max;
    IF v_sm_cnt <> 840 THEN
        RAISE EXCEPTION 'F5 FAIL: Expected 840 saldo_max wallets, found %!', v_sm_cnt;
    END IF;

    SELECT COUNT(*) INTO v_bad_vig
    FROM saldo_max
    WHERE fecha_vigencia < DATE '2026-12-14' OR fecha_vigencia < fecha_creacion::date;
    IF v_bad_vig <> 0 THEN
        RAISE EXCEPTION 'F5 FAIL: % saldo_max wallets have expired or invalid vigencia!', v_bad_vig;
    END IF;

    SELECT COUNT(*) INTO v_neg_bal FROM saldo_max WHERE saldo < 0;
    IF v_neg_bal <> 0 THEN
        RAISE EXCEPTION 'F5 FAIL: % saldo_max wallets have negative balance!', v_neg_bal;
    END IF;

    SELECT COUNT(*) INTO v_sm_pay_cnt FROM pago WHERE metodo_pago = 'saldo_max' AND estado IN ('aprobado', 'reembolsado');
    SELECT COUNT(*) INTO v_abono_cnt  FROM cancelacion WHERE estado_reembolso = 'abonado';
    IF v_sm_pay_cnt = 0 OR v_abono_cnt = 0 THEN
        RAISE EXCEPTION 'F5 FAIL: Expected >0 saldo_max payments (%) and >0 abonado cancellations (%)!', v_sm_pay_cnt, v_abono_cnt;
    END IF;

    SELECT COUNT(*) INTO v_miss_abono
    FROM cancelacion cn
    WHERE cn.estado_reembolso = 'abonado' AND cn.monto_reembolso > 0
      AND NOT EXISTS (SELECT 1 FROM detalle_saldo_max d WHERE d.cancelacion_id = cn.cancelacion_id);

    SELECT COUNT(*) INTO v_miss_cargo
    FROM pago p
    WHERE p.metodo_pago = 'saldo_max' AND p.estado IN ('aprobado', 'reembolsado') AND p.monto > 0
      AND NOT EXISTS (SELECT 1 FROM detalle_saldo_max d WHERE d.pago_id = p.pago_id);

    SELECT (SELECT COUNT(*) FROM detalle_saldo_max d JOIN cancelacion cn ON cn.cancelacion_id = d.cancelacion_id
            WHERE d.tipo_movimiento <> 'abono' OR d.monto <> cn.monto_reembolso)
         + (SELECT COUNT(*) FROM detalle_saldo_max d JOIN pago p ON p.pago_id = d.pago_id
            WHERE d.tipo_movimiento <> 'cargo' OR d.monto <> p.monto)
    INTO v_bad_amt;

    SELECT (SELECT COUNT(*) FROM detalle_saldo_max d
            JOIN cancelacion cn ON cn.cancelacion_id = d.cancelacion_id
            JOIN boleto b ON b.boleto_id = cn.boleto_id
            JOIN detalle_carrito dc ON dc.detalle_id = b.detalle_id
            JOIN carrito_reservacion cr ON cr.reservacion_id = dc.reservacion_id
            LEFT JOIN cuenta cu ON cu.cliente_id = cr.cliente_id
            LEFT JOIN saldo_max sm ON sm.cuenta_id = cu.cuenta_id
            WHERE d.saldo_max_id IS DISTINCT FROM sm.saldo_max_id)
         + (SELECT COUNT(*) FROM detalle_saldo_max d
            JOIN pago p ON p.pago_id = d.pago_id
            JOIN carrito_reservacion cr ON cr.reservacion_id = p.reservacion_id
            LEFT JOIN cuenta cu ON cu.cliente_id = cr.cliente_id
            LEFT JOIN saldo_max sm ON sm.cuenta_id = cu.cuenta_id
            WHERE d.saldo_max_id IS DISTINCT FROM sm.saldo_max_id)
    INTO v_bad_wallet;

    IF v_miss_abono <> 0 OR v_miss_cargo <> 0 OR v_bad_amt <> 0 OR v_bad_wallet <> 0 THEN
        RAISE EXCEPTION 'F5 FAIL: Saldo Max ledger mismatch (miss_abono=%, miss_cargo=%, bad_amt=%, bad_wallet=%)!',
            v_miss_abono, v_miss_cargo, v_bad_amt, v_bad_wallet;
    END IF;
END $$;

-- ---------------------------------------------------------------------
-- [8] F12 Performance-Safe Seat Availability Query (JOIN LATERAL)
-- ---------------------------------------------------------------------
DO $$
DECLARE
    v_found_corrida INTEGER;
    v_found_asiento INTEGER;
BEGIN
    SELECT co.corrida_id, lat.asiento_id
    INTO v_found_corrida, v_found_asiento
    FROM corrida co
    CROSS JOIN LATERAL (
        SELECT a.asiento_id
        FROM asiento a
        WHERE a.corrida_id = co.corrida_id
          AND NOT EXISTS (
              SELECT 1
              FROM disponibilidad d
              WHERE d.asiento_id = a.asiento_id
                AND d.estado <> 'libre'
          )
        ORDER BY a.asiento_id
        LIMIT 1
    ) lat
    WHERE co.estado = 'programada'
    ORDER BY co.corrida_id
    LIMIT 1;

    IF v_found_corrida IS NULL OR v_found_asiento IS NULL THEN
        RAISE EXCEPTION 'F12 FAIL: Performance-safe JOIN LATERAL availability lookup returned no free seat!';
    END IF;
END $$;

DO $$
BEGIN
    RAISE NOTICE '01_e2e_operativo.sql PASSED (rolling back transaction cleanly).';
END $$;

ROLLBACK;
