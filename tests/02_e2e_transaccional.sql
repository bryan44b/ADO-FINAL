-- =====================================================================
-- ADO-FINAL | M_E2E Test 02: Transactional End-to-End Workflows
-- =====================================================================
-- Executes genuine DML workflows inside BEGIN; ... ROLLBACK; with
-- SAVEPOINTs. Works identically on both Pre-M4 (ado_test_e2e Stage 1-5)
-- and M5 (ado_final) without mutating any persistent database rows.
-- =====================================================================

\set ON_ERROR_STOP on
SET client_encoding = 'UTF8';

BEGIN;

-- ---------------------------------------------------------------------
-- [Workflow 1] Full Booking Flow: Lock Seats -> Seguro/Infante/INAPAM ->
--              Failed Payment Retry -> Split Saldo Max + Card ->
--              Sell Seats -> CFDI Factura -> Tickets -> Cargo Ledger
-- ---------------------------------------------------------------------
SAVEPOINT sp_wf1;
DO $$
DECLARE
    v_cli_id      INTEGER;
    v_cta_id      INTEGER;
    v_sm_id       INTEGER;
    v_sm_bal_ini  NUMERIC(10,2);
    v_cb_id       INTEGER;
    v_rfc         VARCHAR(13);
    v_rs          VARCHAR(150);
    v_reg         VARCHAR(5);
    v_uso         VARCHAR(5);
    v_cp          VARCHAR(10);
    v_ruta_id     INTEGER;
    v_tramo_id    INTEGER;
    v_marca_id    INTEGER;
    v_bus_id      INTEGER;
    v_tarifa_id   INTEGER;
    v_precio_base NUMERIC(10,2);
    v_salida      TIMESTAMP;
    v_corrida_id  INTEGER;
    v_asiento_1   INTEGER;
    v_asiento_2   INTEGER;
    v_disp_1      INTEGER;
    v_disp_2      INTEGER;
    v_res_id      INTEGER;
    v_det_1       INTEGER;
    v_det_2       INTEGER;
    v_det_3       INTEGER;
    v_tt_reg      INTEGER;
    v_cat_ad      INTEGER;
    v_cat_inapam  INTEGER;
    v_inapam_cupo SMALLINT;
    v_cat_inf     INTEGER;
    v_p1          NUMERIC(10,2);
    v_p2          NUMERIC(10,2);
    v_p3          NUMERIC(10,2);
    v_total       NUMERIC(10,2);
    v_sm_amt      NUMERIC(10,2);
    v_card_amt    NUMERIC(10,2);
    v_pago_rej    INTEGER;
    v_pago_sm     INTEGER;
    v_pago_card   INTEGER;
    v_sub         NUMERIC(10,2);
    v_imp         NUMERIC(10,2);
    v_sm_bal_fin  NUMERIC(10,2);
    v_inapam_cnt  INTEGER;
    v_inf_dd      INTEGER;
    v_now         TIMESTAMP := TIMESTAMP '2026-12-10 14:00:00';
BEGIN
    SELECT cl.cliente_id, cu.cuenta_id, sm.saldo_max_id, sm.saldo,
           cb.contribuyente_id, cb.rfc, cb.razon_social, cb.regimen_fiscal, cb.uso_cfdi, cb.codigo_postal
    INTO v_cli_id, v_cta_id, v_sm_id, v_sm_bal_ini,
         v_cb_id, v_rfc, v_rs, v_reg, v_uso, v_cp
    FROM contribuyente cb
    JOIN cuenta cu ON cu.cuenta_id = cb.cuenta_id
    JOIN cliente cl ON cl.cliente_id = cu.cliente_id
    JOIN saldo_max sm ON sm.cuenta_id = cu.cuenta_id
    WHERE sm.saldo >= 500.00
      AND sm.fecha_vigencia >= DATE '2026-12-15'
    ORDER BY cb.contribuyente_id
    LIMIT 1;

    -- Dynamically find a 1-tramo route + active tariff + active bus of same marca
    SELECT t.ruta_id, t.tramo_id, tf.marca_id, tf.tarifa_id, tf.precio_base,
           (tf.vigencia_inicio + 1)::timestamp + TIME '10:00:00'
    INTO v_ruta_id, v_tramo_id, v_marca_id, v_tarifa_id, v_precio_base, v_salida
    FROM tramo t
    JOIN (SELECT ruta_id FROM tramo GROUP BY ruta_id HAVING COUNT(*) = 1) r1 ON r1.ruta_id = t.ruta_id
    JOIN tarifa tf ON tf.terminal_origen_id = t.terminal_origen_id
                  AND tf.terminal_destino_id = t.terminal_destino_id
    WHERE tf.vigencia_fin > tf.vigencia_inicio
    ORDER BY t.ruta_id, tf.marca_id
    LIMIT 1;

    SELECT autobus_id INTO v_bus_id
    FROM autobus
    WHERE marca_id = v_marca_id AND estado_autobus = 'activo'
    ORDER BY autobus_id LIMIT 1;

    SELECT tipo_tarifa_id INTO v_tt_reg FROM tipo_tarifa WHERE nombre = 'Tarifa Regular';
    SELECT categoria_id INTO v_cat_ad FROM categoria_pasajero WHERE nombre = 'Adulto';
    SELECT categoria_id, cupo_por_corrida INTO v_cat_inapam, v_inapam_cupo
    FROM categoria_pasajero WHERE nombre ILIKE 'INAPAM%' LIMIT 1;
    SELECT categoria_id INTO v_cat_inf FROM categoria_pasajero WHERE ocupa_asiento = FALSE LIMIT 1;

    IF v_cli_id IS NULL OR v_ruta_id IS NULL OR v_bus_id IS NULL THEN
        RAISE EXCEPTION 'WF1 SETUP FAIL: Missing dynamic parent rows!';
    END IF;

    -- Create corrida, seats, disponibilidad
    INSERT INTO corrida (autobus_id, ruta_id, fecha_hora_salida, tipo_corrida, estado, anden, puerta)
    VALUES (v_bus_id, v_ruta_id, v_salida, 'directo', 'programada', 5, 2)
    RETURNING corrida_id INTO v_corrida_id;

    INSERT INTO asiento (corrida_id, numero_asiento)
    SELECT v_corrida_id, gs::varchar(4) FROM generate_series(1, 6) gs;

    INSERT INTO disponibilidad (asiento_id, tramo_id, estado, bloqueo_expira)
    SELECT a.asiento_id, v_tramo_id, 'libre', NULL
    FROM asiento a WHERE a.corrida_id = v_corrida_id;

    SELECT d.disponibilidad_id, a.asiento_id INTO v_disp_1, v_asiento_1
    FROM disponibilidad d JOIN asiento a ON a.asiento_id = d.asiento_id
    WHERE a.corrida_id = v_corrida_id AND a.numero_asiento = '1';

    SELECT d.disponibilidad_id, a.asiento_id INTO v_disp_2, v_asiento_2
    FROM disponibilidad d JOIN asiento a ON a.asiento_id = d.asiento_id
    WHERE a.corrida_id = v_corrida_id AND a.numero_asiento = '2';

    -- Step 1: Lock seats ('bloqueado' with bloqueo_expira)
    UPDATE disponibilidad
    SET estado = 'bloqueado', bloqueo_expira = v_now + INTERVAL '15 minutes'
    WHERE disponibilidad_id IN (v_disp_1, v_disp_2);

    -- Step 2: Create cart & details (Adulto+seguro, INAPAM, Infante+seguro)
    INSERT INTO carrito_reservacion (cliente_id, clave_reservacion, fecha_creacion, expira_en, total, estado, canal_venta)
    VALUES (v_cli_id, 'E2EWF1001', v_now, v_now + INTERVAL '1 hour', 0, 'pendiente', 'web')
    RETURNING reservacion_id INTO v_res_id;

    v_p1 := v_precio_base + 45.00; -- real insurance cost
    v_p2 := ROUND(v_precio_base * 0.50, 2); -- INAPAM 50%
    v_p3 := 45.00; -- Infante base 0 + insurance
    v_total := v_p1 + v_p2 + v_p3;

    INSERT INTO detalle_carrito (reservacion_id, tarifa_id, tipo_tarifa_id, categoria_id, nombre_pasajero, apellidos_pasajero, precio, seguro, estado)
    VALUES (v_res_id, v_tarifa_id, v_tt_reg, v_cat_ad, 'Maria', 'Gomez', v_p1, TRUE, 'pendiente')
    RETURNING detalle_id INTO v_det_1;

    INSERT INTO detalle_carrito (reservacion_id, tarifa_id, tipo_tarifa_id, categoria_id, nombre_pasajero, apellidos_pasajero, precio, seguro, estado)
    VALUES (v_res_id, v_tarifa_id, v_tt_reg, v_cat_inapam, 'Jose', 'Gomez', v_p2, FALSE, 'pendiente')
    RETURNING detalle_id INTO v_det_2;

    INSERT INTO detalle_carrito (reservacion_id, tarifa_id, tipo_tarifa_id, categoria_id, nombre_pasajero, apellidos_pasajero, precio, seguro, estado)
    VALUES (v_res_id, v_tarifa_id, v_tt_reg, v_cat_inf, 'Mateo', 'Gomez', v_p3, TRUE, 'pendiente')
    RETURNING detalle_id INTO v_det_3;

    INSERT INTO detalle_disponibilidad (detalle_id, disponibilidad_id) VALUES
        (v_det_1, v_disp_1),
        (v_det_2, v_disp_2);

    UPDATE carrito_reservacion SET total = v_total WHERE reservacion_id = v_res_id;

    -- Verify INAPAM cupo per corrida
    SELECT COUNT(*) INTO v_inapam_cnt
    FROM detalle_carrito dc
    JOIN detalle_disponibilidad dd ON dd.detalle_id = dc.detalle_id
    JOIN disponibilidad d ON d.disponibilidad_id = dd.disponibilidad_id
    JOIN asiento a ON a.asiento_id = d.asiento_id
    WHERE a.corrida_id = v_corrida_id AND dc.categoria_id = v_cat_inapam AND dc.estado IN ('pendiente', 'pagado');
    IF v_inapam_cnt > v_inapam_cupo THEN
        RAISE EXCEPTION 'WF1 FAIL: INAPAM cupo exceeded (% > %)!', v_inapam_cnt, v_inapam_cupo;
    END IF;

    -- Step 3: Failed payment ('rechazado', referencia IS NULL)
    INSERT INTO pago (reservacion_id, metodo_pago, monto, referencia, fecha_hora, estado)
    VALUES (v_res_id, 'tarjeta_credito', v_total, NULL, v_now + INTERVAL '2 minutes', 'rechazado')
    RETURNING pago_id INTO v_pago_rej;

    -- Step 4: Retry with split payment ('saldo_max' + 'tarjeta_debito')
    v_sm_amt   := ROUND(LEAST(v_sm_bal_ini - 10.00, v_total * 0.40), 2);
    v_card_amt := v_total - v_sm_amt;

    INSERT INTO pago (reservacion_id, metodo_pago, monto, referencia, fecha_hora, estado)
    VALUES (v_res_id, 'saldo_max', v_sm_amt, 'SMX-E2E-TX1', v_now + INTERVAL '4 minutes', 'aprobado')
    RETURNING pago_id INTO v_pago_sm;

    INSERT INTO pago (reservacion_id, metodo_pago, monto, referencia, fecha_hora, estado)
    VALUES (v_res_id, 'tarjeta_debito', v_card_amt, 'AUT-E2E-TX1', v_now + INTERVAL '4 minutes', 'aprobado')
    RETURNING pago_id INTO v_pago_card;

    -- Step 5: Confirm seats ('vendido', bloqueo_expira=NULL), details, cart, invoice, tickets, ledger
    UPDATE disponibilidad SET estado = 'vendido', bloqueo_expira = NULL WHERE disponibilidad_id IN (v_disp_1, v_disp_2);
    UPDATE detalle_carrito SET estado = 'pagado' WHERE reservacion_id = v_res_id;
    UPDATE carrito_reservacion SET estado = 'pagado' WHERE reservacion_id = v_res_id;

    v_sub := ROUND(v_total / 1.16, 2);
    v_imp := v_total - v_sub;

    INSERT INTO factura (folio_factura, uuid_sat, contribuyente_id, rfc, razon_social, regimen_fiscal, uso_cfdi, codigo_postal, subtotal, impuestos, total, fecha, estatus)
    VALUES ('FAC-E2E-TX-001', gen_random_uuid(), v_cb_id, v_rfc, v_rs, v_reg, v_uso, v_cp, v_sub, v_imp, v_total, v_now + INTERVAL '5 minutes', 'vigente');

    INSERT INTO boleto (boleto_id, folio_factura, detalle_id, boleto_reemplazado_id, estado, fecha_emision) VALUES
        ('BOL-E2E-TX-001', 'FAC-E2E-TX-001', v_det_1, NULL, 'vigente', v_now + INTERVAL '5 minutes'),
        ('BOL-E2E-TX-002', 'FAC-E2E-TX-001', v_det_2, NULL, 'vigente', v_now + INTERVAL '5 minutes'),
        ('BOL-E2E-TX-003', 'FAC-E2E-TX-001', v_det_3, NULL, 'vigente', v_now + INTERVAL '5 minutes');

    INSERT INTO detalle_saldo_max (cancelacion_id, saldo_max_id, pago_id, tipo_movimiento, monto, fecha_hora, descripcion)
    VALUES (NULL, v_sm_id, v_pago_sm, 'cargo', v_sm_amt, v_now + INTERVAL '4 minutes', 'Cargo E2E WF1');

    UPDATE saldo_max SET saldo = saldo - v_sm_amt WHERE saldo_max_id = v_sm_id RETURNING saldo INTO v_sm_bal_fin;

    -- Post-DML assertions
    SELECT COUNT(*) INTO v_inf_dd FROM detalle_disponibilidad WHERE detalle_id = v_det_3;
    IF v_inf_dd <> 0 THEN
        RAISE EXCEPTION 'WF1 FAIL: Infante detail occupied % seats!', v_inf_dd;
    END IF;

    IF v_sm_bal_fin <> v_sm_bal_ini - v_sm_amt THEN
        RAISE EXCEPTION 'WF1 FAIL: Wallet balance mismatch (expected %, got %)!', v_sm_bal_ini - v_sm_amt, v_sm_bal_fin;
    END IF;

    IF (SELECT SUM(monto) FROM pago WHERE reservacion_id = v_res_id AND estado = 'aprobado') <> v_total THEN
        RAISE EXCEPTION 'WF1 FAIL: Approved split payments do not sum to cart total!';
    END IF;

    IF EXISTS (SELECT 1 FROM disponibilidad WHERE disponibilidad_id IN (v_disp_1, v_disp_2) AND (estado <> 'vendido' OR bloqueo_expira IS NOT NULL)) THEN
        RAISE EXCEPTION 'WF1 FAIL: Sold seats did not clear bloqueo_expira!';
    END IF;

    RAISE NOTICE 'Workflow 1 PASSED (booking, seguro, Infante, retry, split saldo_max, CFDI, ledger cargo).';
END $$;
RELEASE SAVEPOINT sp_wf1;

-- ---------------------------------------------------------------------
-- [Workflow 2] Cancellation & 100%/80%/50% Refund Tiers + Wallet Abono
-- ---------------------------------------------------------------------
SAVEPOINT sp_wf2;
DO $$
DECLARE
    v_cli_id     INTEGER;
    v_sm_id      INTEGER;
    v_sm_ini     NUMERIC(10,2);
    v_sm_fin     NUMERIC(10,2);
    v_ruta_id    INTEGER;
    v_tramo_id   INTEGER;
    v_marca_id   INTEGER;
    v_bus_id     INTEGER;
    v_tarifa_id  INTEGER;
    v_precio     NUMERIC(10,2);
    v_salida     TIMESTAMP := TIMESTAMP '2026-12-20 12:00:00';
    v_corrida_id INTEGER;
    v_tt_reg     INTEGER;
    v_cat_ad     INTEGER;
    v_res_id     INTEGER;
    v_d1         INTEGER; v_d2 INTEGER; v_d3 INTEGER;
    v_s1         INTEGER; v_s2 INTEGER; v_s3 INTEGER;
    v_p1         INTEGER; v_p2 INTEGER; v_p3 INTEGER;
    v_c1         INTEGER;
    v_r100       NUMERIC(10,2);
    v_r80        NUMERIC(10,2);
    v_r50        NUMERIC(10,2);
    v_free_cnt   INTEGER;
BEGIN
    SELECT cl.cliente_id, sm.saldo_max_id, sm.saldo
    INTO v_cli_id, v_sm_id, v_sm_ini
    FROM saldo_max sm
    JOIN cuenta cu ON cu.cuenta_id = sm.cuenta_id
    JOIN cliente cl ON cl.cliente_id = cu.cliente_id
    WHERE sm.fecha_vigencia >= DATE '2026-12-20'
    ORDER BY sm.saldo_max_id LIMIT 1;

    SELECT t.ruta_id, t.tramo_id, tf.marca_id, tf.tarifa_id, tf.precio_base
    INTO v_ruta_id, v_tramo_id, v_marca_id, v_tarifa_id, v_precio
    FROM tramo t
    JOIN (SELECT ruta_id FROM tramo GROUP BY ruta_id HAVING COUNT(*) = 1) r1 ON r1.ruta_id = t.ruta_id
    JOIN tarifa tf ON tf.terminal_origen_id = t.terminal_origen_id
                  AND tf.terminal_destino_id = t.terminal_destino_id
    ORDER BY t.ruta_id, tf.marca_id LIMIT 1;

    SELECT autobus_id INTO v_bus_id FROM autobus WHERE marca_id = v_marca_id AND estado_autobus = 'activo' ORDER BY autobus_id LIMIT 1;
    SELECT tipo_tarifa_id INTO v_tt_reg FROM tipo_tarifa WHERE nombre = 'Tarifa Regular';
    SELECT categoria_id INTO v_cat_ad FROM categoria_pasajero WHERE nombre = 'Adulto';

    INSERT INTO corrida (autobus_id, ruta_id, fecha_hora_salida, tipo_corrida, estado, anden, puerta)
    VALUES (v_bus_id, v_ruta_id, v_salida, 'directo', 'programada', 8, 2)
    RETURNING corrida_id INTO v_corrida_id;

    INSERT INTO asiento (corrida_id, numero_asiento)
    SELECT v_corrida_id, gs::varchar(4) FROM generate_series(1, 3) gs;

    INSERT INTO disponibilidad (asiento_id, tramo_id, estado, bloqueo_expira)
    SELECT a.asiento_id, v_tramo_id, 'vendido', NULL
    FROM asiento a WHERE a.corrida_id = v_corrida_id;

    SELECT d.disponibilidad_id INTO v_s1 FROM disponibilidad d JOIN asiento a USING (asiento_id) WHERE a.corrida_id = v_corrida_id AND a.numero_asiento = '1';
    SELECT d.disponibilidad_id INTO v_s2 FROM disponibilidad d JOIN asiento a USING (asiento_id) WHERE a.corrida_id = v_corrida_id AND a.numero_asiento = '2';
    SELECT d.disponibilidad_id INTO v_s3 FROM disponibilidad d JOIN asiento a USING (asiento_id) WHERE a.corrida_id = v_corrida_id AND a.numero_asiento = '3';

    INSERT INTO carrito_reservacion (cliente_id, clave_reservacion, fecha_creacion, expira_en, total, estado, canal_venta)
    VALUES (v_cli_id, 'E2EWF2001', TIMESTAMP '2026-12-10 09:00:00', TIMESTAMP '2026-12-10 10:30:00', v_precio * 3, 'pagado', 'web')
    RETURNING reservacion_id INTO v_res_id;

    INSERT INTO detalle_carrito (reservacion_id, tarifa_id, tipo_tarifa_id, categoria_id, nombre_pasajero, apellidos_pasajero, precio, seguro, estado)
    VALUES (v_res_id, v_tarifa_id, v_tt_reg, v_cat_ad, 'P1', 'Test', v_precio, FALSE, 'pagado') RETURNING detalle_id INTO v_d1;
    INSERT INTO detalle_carrito (reservacion_id, tarifa_id, tipo_tarifa_id, categoria_id, nombre_pasajero, apellidos_pasajero, precio, seguro, estado)
    VALUES (v_res_id, v_tarifa_id, v_tt_reg, v_cat_ad, 'P2', 'Test', v_precio, FALSE, 'pagado') RETURNING detalle_id INTO v_d2;
    INSERT INTO detalle_carrito (reservacion_id, tarifa_id, tipo_tarifa_id, categoria_id, nombre_pasajero, apellidos_pasajero, precio, seguro, estado)
    VALUES (v_res_id, v_tarifa_id, v_tt_reg, v_cat_ad, 'P3', 'Test', v_precio, FALSE, 'pagado') RETURNING detalle_id INTO v_d3;

    INSERT INTO detalle_disponibilidad VALUES (v_d1, v_s1), (v_d2, v_s2), (v_d3, v_s3);

    INSERT INTO pago (reservacion_id, metodo_pago, monto, referencia, fecha_hora, estado)
    VALUES (v_res_id, 'tarjeta_credito', v_precio * 3, 'AUT-WF2-001', TIMESTAMP '2026-12-10 09:05:00', 'aprobado')
    RETURNING pago_id INTO v_p2;

    INSERT INTO boleto (boleto_id, folio_factura, detalle_id, estado, fecha_emision) VALUES
        ('BOL-E2E-CN-1', NULL, v_d1, 'vigente', TIMESTAMP '2026-12-10 09:06:00'),
        ('BOL-E2E-CN-2', NULL, v_d2, 'vigente', TIMESTAMP '2026-12-10 09:06:00'),
        ('BOL-E2E-CN-3', NULL, v_d3, 'vigente', TIMESTAMP '2026-12-10 09:06:00');

    -- Tier 1 (>=24h -> 100%, abonado to Saldo Max)
    v_r100 := ROUND(v_precio * 1.00, 2);
    INSERT INTO cancelacion (boleto_id, fecha_cancelacion, motivo, monto_reembolso, estado_reembolso)
    VALUES ('BOL-E2E-CN-1', v_salida - INTERVAL '30 hours', 'Cancelacion >=24h', v_r100, 'abonado')
    RETURNING cancelacion_id INTO v_c1;

    -- Tier 2 (6..24h -> 80%, reembolsado)
    v_r80 := ROUND(v_precio * 0.80, 2);
    INSERT INTO cancelacion (boleto_id, fecha_cancelacion, motivo, monto_reembolso, estado_reembolso)
    VALUES ('BOL-E2E-CN-2', v_salida - INTERVAL '12 hours', 'Cancelacion 6-24h', v_r80, 'reembolsado');

    -- Tier 3 (<6h -> 50%, pendiente)
    v_r50 := ROUND(v_precio * 0.50, 2);
    INSERT INTO cancelacion (boleto_id, fecha_cancelacion, motivo, monto_reembolso, estado_reembolso)
    VALUES ('BOL-E2E-CN-3', v_salida - INTERVAL '2 hours', 'Cancelacion <6h', v_r50, 'pendiente');

    -- Update tickets, details, seats, ledger & wallet balance
    UPDATE boleto SET estado = 'cancelado' WHERE boleto_id IN ('BOL-E2E-CN-1', 'BOL-E2E-CN-2', 'BOL-E2E-CN-3');
    UPDATE detalle_carrito SET estado = 'cancelado' WHERE detalle_id IN (v_d1, v_d2, v_d3);
    UPDATE disponibilidad SET estado = 'libre', bloqueo_expira = NULL WHERE disponibilidad_id IN (v_s1, v_s2, v_s3);

    INSERT INTO detalle_saldo_max (cancelacion_id, saldo_max_id, pago_id, tipo_movimiento, monto, fecha_hora, descripcion)
    VALUES (v_c1, v_sm_id, NULL, 'abono', v_r100, v_salida - INTERVAL '30 hours', 'Abono E2E WF2');

    UPDATE saldo_max SET saldo = saldo + v_r100 WHERE saldo_max_id = v_sm_id RETURNING saldo INTO v_sm_fin;

    SELECT COUNT(*) INTO v_free_cnt FROM disponibilidad WHERE disponibilidad_id IN (v_s1, v_s2, v_s3) AND estado = 'libre' AND bloqueo_expira IS NULL;
    IF v_free_cnt <> 3 THEN
        RAISE EXCEPTION 'WF2 FAIL: Expected 3 released seats, got %!', v_free_cnt;
    END IF;

    IF v_sm_fin <> v_sm_ini + v_r100 THEN
        RAISE EXCEPTION 'WF2 FAIL: Expected wallet balance %, got %!', v_sm_ini + v_r100, v_sm_fin;
    END IF;

    -- Boundary: draining a wallet to exact 0.00 must succeed
    UPDATE saldo_max SET saldo = 0.00 WHERE saldo_max_id = v_sm_id;
    IF (SELECT saldo FROM saldo_max WHERE saldo_max_id = v_sm_id) <> 0.00 THEN
        RAISE EXCEPTION 'WF2 FAIL: Exact zero wallet drain failed!';
    END IF;

    RAISE NOTICE 'Workflow 2 PASSED (100%%/80%%/50%% refund tiers, seat release, wallet abono reconciliation, 0.00 drain).';
END $$;
RELEASE SAVEPOINT sp_wf2;

-- ---------------------------------------------------------------------
-- [Workflow 3] Multi-Tramo de_paso Disjoint Segment Reuse +
--              Ticket Exchange (cambiado -> boleto_reemplazado_id)
-- ---------------------------------------------------------------------
SAVEPOINT sp_wf3;
DO $$
DECLARE
    v_ruta_id    INTEGER;
    v_t1_id      INTEGER;
    v_t2_id      INTEGER;
    v_orig       INTEGER;
    v_mid        INTEGER;
    v_dest       INTEGER;
    v_win_ini    DATE;
    v_tf_ab      INTEGER;
    v_tf_bc      INTEGER;
    v_bus_id     INTEGER;
    v_c1_id      INTEGER;
    v_c2_id      INTEGER;
    v_a1_c1      INTEGER;
    v_a1_c2      INTEGER;
    v_d_c1_t1    INTEGER;
    v_d_c1_t2    INTEGER;
    v_d_c2_t1    INTEGER;
    v_cli1       INTEGER;
    v_cli2       INTEGER;
    v_tt_reg     INTEGER;
    v_cat_ad     INTEGER;
    v_res1       INTEGER;
    v_res2       INTEGER;
    v_det_p1_old INTEGER;
    v_det_p1_new INTEGER;
    v_det_p2     INTEGER;
    v_blocked_ac INTEGER;
    v_t2_state   VARCHAR(20);
    v_t1_state   VARCHAR(20);
    v_c2_state   VARCHAR(20);
BEGIN
    SELECT t1.ruta_id, t1.tramo_id, t2.tramo_id, t1.terminal_origen_id, t1.terminal_destino_id, t2.terminal_destino_id
    INTO v_ruta_id, v_t1_id, v_t2_id, v_orig, v_mid, v_dest
    FROM tramo t1
    JOIN tramo t2 ON t2.ruta_id = t1.ruta_id AND t2.secuencia = 2
    WHERE t1.secuencia = 1 AND t1.terminal_origen_id <> t2.terminal_destino_id
    ORDER BY t1.ruta_id LIMIT 1;

    v_win_ini := GREATEST(COALESCE((SELECT MAX(vigencia_fin) FROM tarifa), DATE '2027-02-28') + 1, DATE '2027-04-01');
    INSERT INTO tarifa (terminal_origen_id, terminal_destino_id, marca_id, precio_base, vigencia_inicio, vigencia_fin)
    VALUES (v_orig, v_mid, 4, 300.00, v_win_ini, v_win_ini + 10) RETURNING tarifa_id INTO v_tf_ab;
    INSERT INTO tarifa (terminal_origen_id, terminal_destino_id, marca_id, precio_base, vigencia_inicio, vigencia_fin)
    VALUES (v_mid, v_dest, 4, 320.00, v_win_ini, v_win_ini + 10) RETURNING tarifa_id INTO v_tf_bc;

    SELECT autobus_id INTO v_bus_id FROM autobus WHERE marca_id = 4 AND estado_autobus = 'activo' ORDER BY autobus_id LIMIT 1;
    SELECT cliente_id INTO v_cli1 FROM cliente ORDER BY cliente_id LIMIT 1;
    SELECT cliente_id INTO v_cli2 FROM cliente WHERE cliente_id <> v_cli1 ORDER BY cliente_id LIMIT 1;
    SELECT tipo_tarifa_id INTO v_tt_reg FROM tipo_tarifa WHERE nombre = 'Tarifa Regular';
    SELECT categoria_id INTO v_cat_ad FROM categoria_pasajero WHERE nombre = 'Adulto';

    INSERT INTO corrida (autobus_id, ruta_id, fecha_hora_salida, tipo_corrida, estado, anden, puerta)
    VALUES (v_bus_id, v_ruta_id, v_win_ini::timestamp + TIME '08:00:00', 'de_paso', 'programada', 1, 1)
    RETURNING corrida_id INTO v_c1_id;

    INSERT INTO corrida (autobus_id, ruta_id, fecha_hora_salida, tipo_corrida, estado, anden, puerta)
    VALUES (v_bus_id, v_ruta_id, v_win_ini::timestamp + TIME '16:00:00', 'de_paso', 'programada', 2, 1)
    RETURNING corrida_id INTO v_c2_id;

    INSERT INTO asiento (corrida_id, numero_asiento) VALUES (v_c1_id, '1') RETURNING asiento_id INTO v_a1_c1;
    INSERT INTO asiento (corrida_id, numero_asiento) VALUES (v_c2_id, '1') RETURNING asiento_id INTO v_a1_c2;

    INSERT INTO disponibilidad (asiento_id, tramo_id, estado) VALUES (v_a1_c1, v_t1_id, 'libre') RETURNING disponibilidad_id INTO v_d_c1_t1;
    INSERT INTO disponibilidad (asiento_id, tramo_id, estado) VALUES (v_a1_c1, v_t2_id, 'libre') RETURNING disponibilidad_id INTO v_d_c1_t2;
    INSERT INTO disponibilidad (asiento_id, tramo_id, estado) VALUES (v_a1_c2, v_t1_id, 'libre') RETURNING disponibilidad_id INTO v_d_c2_t1;

    -- Passenger 1 buys A->B (t1) on Run 1 Seat 1
    INSERT INTO carrito_reservacion (cliente_id, clave_reservacion, fecha_creacion, expira_en, total, estado, canal_venta)
    VALUES (v_cli1, 'E2EWF3001', TIMESTAMP '2026-12-10 10:00:00', TIMESTAMP '2026-12-10 11:00:00', 300.00, 'pagado', 'taquilla')
    RETURNING reservacion_id INTO v_res1;

    INSERT INTO detalle_carrito (reservacion_id, tarifa_id, tipo_tarifa_id, categoria_id, nombre_pasajero, apellidos_pasajero, precio, seguro, estado)
    VALUES (v_res1, v_tf_ab, v_tt_reg, v_cat_ad, 'Pasajero', 'Uno', 300.00, FALSE, 'pagado')
    RETURNING detalle_id INTO v_det_p1_old;

    INSERT INTO detalle_disponibilidad VALUES (v_det_p1_old, v_d_c1_t1);
    UPDATE disponibilidad SET estado = 'vendido' WHERE disponibilidad_id = v_d_c1_t1;
    INSERT INTO pago (reservacion_id, metodo_pago, monto, referencia, fecha_hora, estado)
    VALUES (v_res1, 'efectivo', 300.00, 'TAQ-WF3-001', TIMESTAMP '2026-12-10 10:05:00', 'aprobado');
    INSERT INTO boleto (boleto_id, folio_factura, detalle_id, estado)
    VALUES ('BOL-E2E-EX-OLD', NULL, v_det_p1_old, 'vigente');

    -- Check A->C on Run 1 Seat 1 is NOT available (t1 is vendido), while B->C (t2) IS libre
    SELECT COUNT(*) INTO v_blocked_ac
    FROM disponibilidad d
    WHERE d.asiento_id = v_a1_c1 AND d.tramo_id IN (v_t1_id, v_t2_id) AND d.estado <> 'libre';
    IF v_blocked_ac <> 1 THEN
        RAISE EXCEPTION 'WF3 FAIL: Expected exactly 1 occupied tramo (A->B) blocking A->C, got %!', v_blocked_ac;
    END IF;

    -- Passenger 2 buys B->C (t2) on the SAME Run 1 Seat 1
    INSERT INTO carrito_reservacion (cliente_id, clave_reservacion, fecha_creacion, expira_en, total, estado, canal_venta)
    VALUES (v_cli2, 'E2EWF3002', TIMESTAMP '2026-12-10 10:10:00', TIMESTAMP '2026-12-10 11:10:00', 320.00, 'pagado', 'web')
    RETURNING reservacion_id INTO v_res2;

    INSERT INTO detalle_carrito (reservacion_id, tarifa_id, tipo_tarifa_id, categoria_id, nombre_pasajero, apellidos_pasajero, precio, seguro, estado)
    VALUES (v_res2, v_tf_bc, v_tt_reg, v_cat_ad, 'Pasajero', 'Dos', 320.00, FALSE, 'pagado')
    RETURNING detalle_id INTO v_det_p2;

    INSERT INTO detalle_disponibilidad VALUES (v_det_p2, v_d_c1_t2);
    UPDATE disponibilidad SET estado = 'vendido' WHERE disponibilidad_id = v_d_c1_t2;
    INSERT INTO pago (reservacion_id, metodo_pago, monto, referencia, fecha_hora, estado)
    VALUES (v_res2, 'tarjeta_debito', 320.00, 'AUT-WF3-002', TIMESTAMP '2026-12-10 10:12:00', 'aprobado');
    INSERT INTO boleto (boleto_id, folio_factura, detalle_id, estado)
    VALUES ('BOL-E2E-EX-P2', NULL, v_det_p2, 'vigente');

    -- Exchange Passenger 1's A->B ticket from Run 1 to Run 2
    UPDATE boleto SET estado = 'cambiado' WHERE boleto_id = 'BOL-E2E-EX-OLD';
    UPDATE detalle_carrito SET estado = 'cambiado' WHERE detalle_id = v_det_p1_old;
    UPDATE disponibilidad SET estado = 'libre' WHERE disponibilidad_id = v_d_c1_t1;

    INSERT INTO detalle_carrito (reservacion_id, tarifa_id, tipo_tarifa_id, categoria_id, nombre_pasajero, apellidos_pasajero, precio, seguro, estado)
    VALUES (v_res1, v_tf_ab, v_tt_reg, v_cat_ad, 'Pasajero', 'Uno', 300.00, FALSE, 'pagado')
    RETURNING detalle_id INTO v_det_p1_new;

    INSERT INTO detalle_disponibilidad VALUES (v_det_p1_new, v_d_c2_t1);
    UPDATE disponibilidad SET estado = 'vendido' WHERE disponibilidad_id = v_d_c2_t1;
    INSERT INTO boleto (boleto_id, folio_factura, detalle_id, boleto_reemplazado_id, estado)
    VALUES ('BOL-E2E-EX-NEW', NULL, v_det_p1_new, 'BOL-E2E-EX-OLD', 'vigente');

    UPDATE carrito_reservacion
    SET total = (SELECT COALESCE(SUM(precio), 0) FROM detalle_carrito WHERE reservacion_id = v_res1 AND estado <> 'cambiado')
    WHERE reservacion_id = v_res1;

    SELECT estado INTO v_t1_state FROM disponibilidad WHERE disponibilidad_id = v_d_c1_t1;
    SELECT estado INTO v_t2_state FROM disponibilidad WHERE disponibilidad_id = v_d_c1_t2;
    SELECT estado INTO v_c2_state FROM disponibilidad WHERE disponibilidad_id = v_d_c2_t1;

    IF v_t1_state <> 'libre' OR v_t2_state <> 'vendido' OR v_c2_state <> 'vendido' THEN
        RAISE EXCEPTION 'WF3 FAIL: Disjoint segment / exchange seat states invalid (t1=%, t2=%, c2=%)!', v_t1_state, v_t2_state, v_c2_state;
    END IF;

    IF (SELECT total FROM carrito_reservacion WHERE reservacion_id = v_res1) <> 300.00 THEN
        RAISE EXCEPTION 'WF3 FAIL: Cart total included cambiado detail!';
    END IF;

    RAISE NOTICE 'Workflow 3 PASSED (de_paso disjoint segment reuse A->B + B->C and ticket exchange cambiado).';
END $$;
RELEASE SAVEPOINT sp_wf3;

-- ---------------------------------------------------------------------
-- [Workflow 4] Cart Expiration Cleanup (Exact +2h Boundary -> expirado)
-- ---------------------------------------------------------------------
SAVEPOINT sp_wf4;
DO $$
DECLARE
    v_cli_id    INTEGER;
    v_tarifa_id INTEGER;
    v_tt_reg    INTEGER;
    v_cat_ad    INTEGER;
    v_disp_id   INTEGER;
    v_res_id    INTEGER;
    v_det_id    INTEGER;
    v_crea      TIMESTAMP := TIMESTAMP '2026-12-10 08:00:00';
    v_exp       TIMESTAMP := TIMESTAMP '2026-12-10 10:00:00'; -- exact +2 hours boundary
BEGIN
    SELECT cliente_id INTO v_cli_id FROM cliente ORDER BY cliente_id LIMIT 1;
    SELECT tarifa_id INTO v_tarifa_id FROM tarifa ORDER BY tarifa_id LIMIT 1;
    SELECT tipo_tarifa_id INTO v_tt_reg FROM tipo_tarifa WHERE nombre = 'Tarifa Regular';
    SELECT categoria_id INTO v_cat_ad FROM categoria_pasajero WHERE nombre = 'Adulto';

    SELECT d.disponibilidad_id INTO v_disp_id
    FROM corrida co
    CROSS JOIN LATERAL (
        SELECT d2.disponibilidad_id
        FROM asiento a
        JOIN disponibilidad d2 ON d2.asiento_id = a.asiento_id
        WHERE a.corrida_id = co.corrida_id AND d2.estado = 'libre'
        LIMIT 1
    ) d
    WHERE co.estado = 'programada'
    LIMIT 1;

    UPDATE disponibilidad SET estado = 'bloqueado', bloqueo_expira = v_exp WHERE disponibilidad_id = v_disp_id;

    INSERT INTO carrito_reservacion (cliente_id, clave_reservacion, fecha_creacion, expira_en, total, estado, canal_venta)
    VALUES (v_cli_id, 'E2EWF4001', v_crea, v_exp, 500.00, 'pendiente', 'app')
    RETURNING reservacion_id INTO v_res_id;

    INSERT INTO detalle_carrito (reservacion_id, tarifa_id, tipo_tarifa_id, categoria_id, nombre_pasajero, apellidos_pasajero, precio, seguro, estado)
    VALUES (v_res_id, v_tarifa_id, v_tt_reg, v_cat_ad, 'Exp', 'Boundary', 500.00, FALSE, 'pendiente')
    RETURNING detalle_id INTO v_det_id;

    INSERT INTO detalle_disponibilidad VALUES (v_det_id, v_disp_id);

    -- Expire cart
    UPDATE carrito_reservacion SET estado = 'expirado' WHERE reservacion_id = v_res_id;
    UPDATE detalle_carrito SET estado = 'cancelado' WHERE reservacion_id = v_res_id AND estado = 'pendiente';
    UPDATE disponibilidad SET estado = 'libre', bloqueo_expira = NULL
    WHERE disponibilidad_id IN (SELECT disponibilidad_id FROM detalle_disponibilidad WHERE detalle_id = v_det_id);

    IF EXISTS (SELECT 1 FROM detalle_carrito WHERE reservacion_id = v_res_id AND estado <> 'cancelado')
       OR EXISTS (SELECT 1 FROM disponibilidad WHERE disponibilidad_id = v_disp_id AND (estado <> 'libre' OR bloqueo_expira IS NOT NULL)) THEN
        RAISE EXCEPTION 'WF4 FAIL: Expired cart cleanup left pending details or locked seats!';
    END IF;

    RAISE NOTICE 'Workflow 4 PASSED (exact +2h cart expiration & seat release).';
END $$;
RELEASE SAVEPOINT sp_wf4;

-- ---------------------------------------------------------------------
-- [Workflow 5] Long-Haul NOM-087 Run + New Customer/Wallet/Contribuyente
--              + Explicit-ID setval nextval Checks
-- ---------------------------------------------------------------------
SAVEPOINT sp_seq_probe;
DO $$
DECLARE
    v_next_marca INTEGER;
    v_next_amen  INTEGER;
    v_next_bus   INTEGER;
BEGIN
    -- Probe setval nextval on marca, amenidad, autobus inside SQL savepoint
    INSERT INTO marca (nombre, clase_servicio) VALUES ('ADO E2E Test Brand', 'Primera') RETURNING marca_id INTO v_next_marca;
    INSERT INTO amenidad (nombre) VALUES ('Amenidad E2E Test') RETURNING amenidad_id INTO v_next_amen;
    INSERT INTO autobus (marca_id, matricula, modelo, numero_asientos, estado_autobus)
    VALUES (1, 'E2EBUS01', 'Volvo 9800', 40, 'activo') RETURNING autobus_id INTO v_next_bus;
    IF v_next_marca <= 4 OR v_next_amen <= 18 OR v_next_bus <= 8500 THEN
        RAISE EXCEPTION 'WF5 FAIL: setval nextval probe collided or <= MAX(id): marca=%, amen=%, bus=%!', v_next_marca, v_next_amen, v_next_bus;
    END IF;
END $$;
ROLLBACK TO SAVEPOINT sp_seq_probe;

SAVEPOINT sp_wf5;
DO $$
DECLARE
    v_ruta_long  INTEGER;
    v_bus_id     INTEGER;
    v_c_id       INTEGER;
    v_cond1      INTEGER;
    v_cond2      INTEGER;
    v_cli_new    INTEGER;
    v_cta_new    INTEGER;
    v_sm_new     INTEGER;
    v_cb_new     INTEGER;
BEGIN
    -- Register new customer + account + same-day vigencia wallet + contribuyente
    INSERT INTO cliente (correo, numero_celular)
    VALUES ('e2e.nuevo.cliente@example.com', '5599887766')
    RETURNING cliente_id INTO v_cli_new;

    INSERT INTO cuenta (cliente_id, nombre, apellidos, fecha_nacimiento, genero, codigo_postal, password_hash)
    VALUES (v_cli_new, 'Nuevo', 'Cliente E2E', DATE '1900-01-01', 'prefiero_no_decir', '01000', '$2b$12$e2etesthash000000000000000000000')
    RETURNING cuenta_id INTO v_cta_new;

    INSERT INTO saldo_max (cuenta_id, saldo, nip_hash, fecha_creacion, fecha_vigencia)
    VALUES (v_cta_new, 100.00, '$2b$12$e2eniphash', TIMESTAMP '2026-12-10 12:00:00', DATE '2026-12-10')
    RETURNING saldo_max_id INTO v_sm_new;

    INSERT INTO contribuyente (cuenta_id, rfc, razon_social, regimen_fiscal, uso_cfdi, codigo_postal, correo)
    VALUES (v_cta_new, 'XEXX010101000', 'NUEVO CLIENTE E2E', '612', 'G03', '01000', 'e2e.nuevo.cliente@example.com')
    RETURNING contribuyente_id INTO v_cb_new;

    IF v_cli_new <= 2000 OR v_cta_new <= 1400 OR v_sm_new <= 840 OR v_cb_new <= 50 THEN
        RAISE EXCEPTION 'WF5 FAIL: IDENTITY sequences behind MAX(id)!';
    END IF;

    -- Schedule >300 min run with puerta = (anden + 3)/4 and titular + relevo
    SELECT ruta_id INTO v_ruta_long
    FROM tramo GROUP BY ruta_id HAVING MAX(min_llegada) - MIN(min_salida) > 300 ORDER BY ruta_id LIMIT 1;

    SELECT autobus_id INTO v_bus_id FROM autobus WHERE estado_autobus = 'activo' ORDER BY autobus_id LIMIT 1;
    SELECT empleado_id INTO v_cond1 FROM conductor WHERE estado_actual = 'disponible' AND vencimiento_licencia >= DATE '2027-03-01' ORDER BY empleado_id LIMIT 1;
    SELECT empleado_id INTO v_cond2 FROM conductor WHERE estado_actual = 'disponible' AND vencimiento_licencia >= DATE '2027-03-01' AND empleado_id <> v_cond1 ORDER BY empleado_id LIMIT 1;

    INSERT INTO corrida (autobus_id, ruta_id, fecha_hora_salida, tipo_corrida, estado, anden, puerta)
    VALUES (v_bus_id, v_ruta_long, TIMESTAMP '2027-01-15 09:00:00', 'directo', 'programada', 7, 2)
    RETURNING corrida_id INTO v_c_id;

    INSERT INTO corrida_conductor (corrida_id, empleado_id, rol) VALUES
        (v_c_id, v_cond1, 'titular'),
        (v_c_id, v_cond2, 'relevo');

    UPDATE conductor SET estado_actual = 'asignado' WHERE empleado_id IN (v_cond1, v_cond2);

    IF (SELECT COUNT(*) FROM corrida_conductor WHERE corrida_id = v_c_id) <> 2 THEN
        RAISE EXCEPTION 'WF5 FAIL: Long-haul run missing titular + relevo!';
    END IF;

    RAISE NOTICE 'Workflow 5 PASSED (NOM-087 >300m run, new customer/wallet/contribuyente, setval nextval checks).';
END $$;
RELEASE SAVEPOINT sp_wf5;

DO $$
BEGIN
    RAISE NOTICE '02_e2e_transaccional.sql PASSED (rolling back all workflows cleanly).';
END $$;

ROLLBACK;
