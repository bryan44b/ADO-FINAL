-- =====================================================================
-- ADO-FINAL | M_E2E Test 03: Negative Constraint & Schema Diagnostics
-- =====================================================================
-- Verifies:
--   1. Zero non-internal triggers (pg_trigger) & zero trigger functions.
--   2. All 14 R4 native constraints (#1..#14) + boundary pass/fail pairs.
--   3. Core FK (23503), NOT NULL (23502), and CHECK (23514) constraints.
-- Uses nested BEGIN ... EXCEPTION subtransactions with GET STACKED
-- DIAGNOSTICS to assert exact RETURNED_SQLSTATE and CONSTRAINT_NAME
-- (or TABLE_NAME + COLUMN_NAME for 23502, and SQLSTATE 428C9 for
-- GENERATED ALWAYS). Wrapped in BEGIN; ... ROLLBACK;.
-- =====================================================================

\set ON_ERROR_STOP on
SET client_encoding = 'UTF8';

BEGIN;

DO $$
DECLARE
    v_cnt         INTEGER;
    v_passed      INTEGER := 0;
    v_sqlstate    TEXT;
    v_constraint  TEXT;
    v_table       TEXT;
    v_column      TEXT;
    v_msg         TEXT;

    -- Dynamic parent IDs
    v_ruta_id     INTEGER;
    v_tramo_dest  INTEGER;
    v_tramo_orig2 INTEGER;
    v_next_sec    SMALLINT;
    v_bus_id      INTEGER;
    v_tramo_id    INTEGER;
    v_corrida_id  INTEGER;
    v_asiento_id  INTEGER;
    v_disp_id     INTEGER;
    v_cond1       INTEGER;
    v_cond2       INTEGER;
    v_cond3       INTEGER;
    v_mec_id      INTEGER;
    v_orig_tf     INTEGER;
    v_dest_tf     INTEGER;
    v_win_ini     DATE;
    v_cli_id      INTEGER;
    v_cta_id      INTEGER;
    v_sm_id       INTEGER;
    v_cb_id       INTEGER;
    v_res_id      INTEGER;
    v_det_id      INTEGER;
    v_det_id2     INTEGER;
    v_det_id3     INTEGER;
    v_tf_id       INTEGER;
    v_tt_id       INTEGER;
    v_cat_id      INTEGER;
    v_pago_id     INTEGER;
    v_canc_id     INTEGER;
BEGIN
    -- -----------------------------------------------------------------
    -- [Gate] Zero Triggers & Zero User Trigger Functions
    -- -----------------------------------------------------------------
    SELECT COUNT(*) INTO v_cnt
    FROM pg_trigger t
    JOIN pg_class c ON c.oid = t.tgrelid
    JOIN pg_namespace n ON n.oid = c.relnamespace
    WHERE n.nspname = 'public' AND NOT t.tgisinternal;
    IF v_cnt <> 0 THEN
        RAISE EXCEPTION 'NEG-GATE FAIL: Found % non-internal trigger(s) in public!', v_cnt;
    END IF;

    SELECT COUNT(*) INTO v_cnt
    FROM pg_proc p
    JOIN pg_namespace n ON n.oid = p.pronamespace
    WHERE n.nspname = 'public' AND p.prorettype = 'trigger'::regtype;
    IF v_cnt <> 0 THEN
        RAISE EXCEPTION 'NEG-GATE FAIL: Found % user trigger function(s) in public!', v_cnt;
    END IF;
    v_passed := v_passed + 1;

    -- -----------------------------------------------------------------
    -- Setup valid parent fixtures inside outer ROLLBACK transaction
    -- -----------------------------------------------------------------
    SELECT t.ruta_id, t.terminal_destino_id, MAX(t2.secuencia) + 1
    INTO v_ruta_id, v_tramo_dest, v_next_sec
    FROM tramo t
    JOIN tramo t2 ON t2.ruta_id = t.ruta_id
    WHERE t.secuencia = 1
    GROUP BY t.ruta_id, t.terminal_destino_id
    ORDER BY t.ruta_id LIMIT 1;

    SELECT terminal_id INTO v_tramo_orig2
    FROM terminal
    WHERE terminal_id <> v_tramo_dest
      AND terminal_id NOT IN (SELECT terminal_origen_id FROM tramo WHERE ruta_id = v_ruta_id)
    ORDER BY terminal_id LIMIT 1;

    SELECT autobus_id INTO v_bus_id FROM autobus WHERE estado_autobus = 'activo' ORDER BY autobus_id LIMIT 1;
    SELECT tramo_id INTO v_tramo_id FROM tramo WHERE ruta_id = v_ruta_id AND secuencia = 1 LIMIT 1;
    SELECT empleado_id INTO v_cond1 FROM conductor ORDER BY empleado_id LIMIT 1;
    SELECT empleado_id INTO v_cond2 FROM conductor WHERE empleado_id > v_cond1 ORDER BY empleado_id LIMIT 1;
    SELECT empleado_id INTO v_cond3 FROM conductor WHERE empleado_id > v_cond2 ORDER BY empleado_id LIMIT 1;
    SELECT empleado_id INTO v_mec_id FROM empleado WHERE tipo_empleado = 'mecanico' ORDER BY empleado_id LIMIT 1;

    SELECT terminal_origen_id, terminal_destino_id INTO v_orig_tf, v_dest_tf
    FROM tarifa ORDER BY tarifa_id LIMIT 1;
    v_win_ini := GREATEST(COALESCE((SELECT MAX(vigencia_fin) FROM tarifa), DATE '2027-02-28') + 1, DATE '2027-07-01');

    -- Fresh test customer/account/wallet/taxpayer/cart/payment/ticket/cancellation
    INSERT INTO cliente (correo, numero_celular) VALUES ('neg.base@example.com', '5511223344') RETURNING cliente_id INTO v_cli_id;
    INSERT INTO cuenta (cliente_id, nombre, apellidos, password_hash) VALUES (v_cli_id, 'Neg', 'Base', 'hash') RETURNING cuenta_id INTO v_cta_id;
    INSERT INTO saldo_max (cuenta_id, saldo, nip_hash, fecha_creacion, fecha_vigencia)
    VALUES (v_cta_id, 500.00, 'nip', TIMESTAMP '2026-12-10 10:00:00', DATE '2026-12-10') RETURNING saldo_max_id INTO v_sm_id;
    INSERT INTO contribuyente (cuenta_id, rfc, razon_social, regimen_fiscal, uso_cfdi, codigo_postal, correo)
    VALUES (v_cta_id, 'XAXX010101000', 'NEG BASE', '612', 'G03', '01000', 'neg.base@example.com') RETURNING contribuyente_id INTO v_cb_id;

    INSERT INTO corrida (autobus_id, ruta_id, fecha_hora_salida, tipo_corrida, estado, anden, puerta)
    VALUES (v_bus_id, v_ruta_id, TIMESTAMP '2027-07-10 10:00:00', 'directo', 'programada', 1, 1) RETURNING corrida_id INTO v_corrida_id;
    INSERT INTO asiento (corrida_id, numero_asiento) VALUES (v_corrida_id, '1') RETURNING asiento_id INTO v_asiento_id;
    INSERT INTO disponibilidad (asiento_id, tramo_id, estado, bloqueo_expira)
    VALUES (v_asiento_id, v_tramo_id, 'libre', NULL) RETURNING disponibilidad_id INTO v_disp_id;

    SELECT tarifa_id INTO v_tf_id FROM tarifa ORDER BY tarifa_id LIMIT 1;
    SELECT tipo_tarifa_id INTO v_tt_id FROM tipo_tarifa LIMIT 1;
    SELECT categoria_id INTO v_cat_id FROM categoria_pasajero LIMIT 1;

    INSERT INTO carrito_reservacion (cliente_id, clave_reservacion, fecha_creacion, expira_en, total, estado, canal_venta)
    VALUES (v_cli_id, 'NEGBAS01', TIMESTAMP '2026-12-10 10:00:00', TIMESTAMP '2026-12-10 11:00:00', 100.00, 'pagado', 'web')
    RETURNING reservacion_id INTO v_res_id;

    INSERT INTO detalle_carrito (reservacion_id, tarifa_id, tipo_tarifa_id, categoria_id, nombre_pasajero, apellidos_pasajero, precio, seguro, estado)
    VALUES (v_res_id, v_tf_id, v_tt_id, v_cat_id, 'Neg', 'Pax', 100.00, FALSE, 'pagado') RETURNING detalle_id INTO v_det_id;

    INSERT INTO detalle_carrito (reservacion_id, tarifa_id, tipo_tarifa_id, categoria_id, nombre_pasajero, apellidos_pasajero, precio, seguro, estado)
    VALUES (v_res_id, v_tf_id, v_tt_id, v_cat_id, 'Neg2', 'Pax2', 100.00, FALSE, 'pagado') RETURNING detalle_id INTO v_det_id2;

    INSERT INTO detalle_carrito (reservacion_id, tarifa_id, tipo_tarifa_id, categoria_id, nombre_pasajero, apellidos_pasajero, precio, seguro, estado)
    VALUES (v_res_id, v_tf_id, v_tt_id, v_cat_id, 'Neg3', 'Pax3', 100.00, FALSE, 'pagado') RETURNING detalle_id INTO v_det_id3;

    INSERT INTO pago (reservacion_id, metodo_pago, monto, referencia, fecha_hora, estado)
    VALUES (v_res_id, 'saldo_max', 100.00, 'SMX-NEG-BASE', TIMESTAMP '2026-12-10 10:05:00', 'aprobado') RETURNING pago_id INTO v_pago_id;

    INSERT INTO boleto (boleto_id, folio_factura, detalle_id, estado)
    VALUES ('BOL-NEG-BASE', NULL, v_det_id, 'cancelado');

    INSERT INTO boleto (boleto_id, folio_factura, detalle_id, estado)
    VALUES ('BOL-NEG-BASE3', NULL, v_det_id3, 'cancelado');

    INSERT INTO cancelacion (boleto_id, fecha_cancelacion, motivo, monto_reembolso, estado_reembolso)
    VALUES ('BOL-NEG-BASE', TIMESTAMP '2026-12-10 12:00:00', 'Neg test', 100.00, 'abonado') RETURNING cancelacion_id INTO v_canc_id;

    -- -----------------------------------------------------------------
    -- [R4 #1] tramo: uq_tramo_destino (23505)
    -- -----------------------------------------------------------------
    BEGIN
        INSERT INTO tramo (ruta_id, terminal_origen_id, terminal_destino_id, secuencia, min_salida, min_llegada)
        VALUES (v_ruta_id, v_tramo_orig2, v_tramo_dest, v_next_sec, 9000, 9060);
        RAISE EXCEPTION 'NEG-01 FAIL: Expected uq_tramo_destino violation!';
    EXCEPTION WHEN OTHERS THEN
        GET STACKED DIAGNOSTICS v_sqlstate = RETURNED_SQLSTATE, v_constraint = CONSTRAINT_NAME, v_msg = MESSAGE_TEXT;
        IF v_sqlstate <> '23505' OR v_constraint <> 'uq_tramo_destino' THEN
            RAISE EXCEPTION 'NEG-01 FAIL: Expected 23505/uq_tramo_destino, got %/% (%)', v_sqlstate, v_constraint, v_msg;
        END IF;
        v_passed := v_passed + 1;
    END;

    -- -----------------------------------------------------------------
    -- [R4 #2] marca: ck_marca_clase (23514)
    -- -----------------------------------------------------------------
    BEGIN
        INSERT INTO marca (nombre, clase_servicio) VALUES ('ADO VIP Neg', 'VIP');
        RAISE EXCEPTION 'NEG-02 FAIL: Expected ck_marca_clase violation!';
    EXCEPTION WHEN OTHERS THEN
        GET STACKED DIAGNOSTICS v_sqlstate = RETURNED_SQLSTATE, v_constraint = CONSTRAINT_NAME;
        IF v_sqlstate <> '23514' OR v_constraint <> 'ck_marca_clase' THEN
            RAISE EXCEPTION 'NEG-02 FAIL: Expected 23514/ck_marca_clase, got %/%', v_sqlstate, v_constraint;
        END IF;
        v_passed := v_passed + 1;
    END;

    -- -----------------------------------------------------------------
    -- [R4 #3] autobus: ck_autobus_asientos (14, 61 fail; 15, 60 pass) & ck_autobus_matricula
    -- -----------------------------------------------------------------
    INSERT INTO autobus (marca_id, matricula, modelo, numero_asientos) VALUES (1, 'NEGBND15', 'B15', 15);
    INSERT INTO autobus (marca_id, matricula, modelo, numero_asientos) VALUES (1, 'NEGBND60', 'B60', 60);

    BEGIN
        INSERT INTO autobus (marca_id, matricula, modelo, numero_asientos) VALUES (1, 'NEGBND14', 'B14', 14);
        RAISE EXCEPTION 'NEG-03a FAIL: Expected ck_autobus_asientos on 14!';
    EXCEPTION WHEN OTHERS THEN
        GET STACKED DIAGNOSTICS v_sqlstate = RETURNED_SQLSTATE, v_constraint = CONSTRAINT_NAME;
        IF v_sqlstate <> '23514' OR v_constraint <> 'ck_autobus_asientos' THEN
            RAISE EXCEPTION 'NEG-03a FAIL: Expected 23514/ck_autobus_asientos, got %/%', v_sqlstate, v_constraint;
        END IF;
        v_passed := v_passed + 1;
    END;

    BEGIN
        INSERT INTO autobus (marca_id, matricula, modelo, numero_asientos) VALUES (1, 'NEGBND61', 'B61', 61);
        RAISE EXCEPTION 'NEG-03b FAIL: Expected ck_autobus_asientos on 61!';
    EXCEPTION WHEN OTHERS THEN
        GET STACKED DIAGNOSTICS v_sqlstate = RETURNED_SQLSTATE, v_constraint = CONSTRAINT_NAME;
        IF v_sqlstate <> '23514' OR v_constraint <> 'ck_autobus_asientos' THEN
            RAISE EXCEPTION 'NEG-03b FAIL: Expected 23514/ck_autobus_asientos, got %/%', v_sqlstate, v_constraint;
        END IF;
        v_passed := v_passed + 1;
    END;

    FOREACH v_msg IN ARRAY ARRAY['abc123', 'AB123', 'AB@1234567'] LOOP
        BEGIN
            INSERT INTO autobus (marca_id, matricula, modelo, numero_asientos) VALUES (1, v_msg, 'BMAT', 40);
            RAISE EXCEPTION 'NEG-04 FAIL: Expected ck_autobus_matricula for "%"!', v_msg;
        EXCEPTION WHEN OTHERS THEN
            GET STACKED DIAGNOSTICS v_sqlstate = RETURNED_SQLSTATE, v_constraint = CONSTRAINT_NAME;
            IF v_sqlstate <> '23514' OR v_constraint <> 'ck_autobus_matricula' THEN
                RAISE EXCEPTION 'NEG-04 FAIL ("%"): Expected 23514/ck_autobus_matricula, got %/%', v_msg, v_sqlstate, v_constraint;
            END IF;
            v_passed := v_passed + 1;
        END;
    END LOOP;

    -- -----------------------------------------------------------------
    -- [R4 #4] corrida: ck_corrida_puerta_anden ((4,1),(5,2) pass; (1,2),(5,1) fail)
    -- -----------------------------------------------------------------
    INSERT INTO corrida (autobus_id, ruta_id, fecha_hora_salida, tipo_corrida, anden, puerta)
    VALUES (v_bus_id, v_ruta_id, TIMESTAMP '2027-07-11 08:00:00', 'directo', 4, 1);
    INSERT INTO corrida (autobus_id, ruta_id, fecha_hora_salida, tipo_corrida, anden, puerta)
    VALUES (v_bus_id, v_ruta_id, TIMESTAMP '2027-07-11 12:00:00', 'directo', 5, 2);

    BEGIN
        INSERT INTO corrida (autobus_id, ruta_id, fecha_hora_salida, tipo_corrida, anden, puerta)
        VALUES (v_bus_id, v_ruta_id, TIMESTAMP '2027-07-11 15:00:00', 'directo', 1, 2);
        RAISE EXCEPTION 'NEG-05a FAIL: Expected ck_corrida_puerta_anden for (1,2)!';
    EXCEPTION WHEN OTHERS THEN
        GET STACKED DIAGNOSTICS v_sqlstate = RETURNED_SQLSTATE, v_constraint = CONSTRAINT_NAME;
        IF v_sqlstate <> '23514' OR v_constraint <> 'ck_corrida_puerta_anden' THEN
            RAISE EXCEPTION 'NEG-05a FAIL: Expected 23514/ck_corrida_puerta_anden, got %/%', v_sqlstate, v_constraint;
        END IF;
        v_passed := v_passed + 1;
    END;

    BEGIN
        INSERT INTO corrida (autobus_id, ruta_id, fecha_hora_salida, tipo_corrida, anden, puerta)
        VALUES (v_bus_id, v_ruta_id, TIMESTAMP '2027-07-11 18:00:00', 'directo', 5, 1);
        RAISE EXCEPTION 'NEG-05b FAIL: Expected ck_corrida_puerta_anden for (5,1)!';
    EXCEPTION WHEN OTHERS THEN
        GET STACKED DIAGNOSTICS v_sqlstate = RETURNED_SQLSTATE, v_constraint = CONSTRAINT_NAME;
        IF v_sqlstate <> '23514' OR v_constraint <> 'ck_corrida_puerta_anden' THEN
            RAISE EXCEPTION 'NEG-05b FAIL: Expected 23514/ck_corrida_puerta_anden, got %/%', v_sqlstate, v_constraint;
        END IF;
        v_passed := v_passed + 1;
    END;

    -- -----------------------------------------------------------------
    -- [R4 #5] disponibilidad: ck_disponibilidad_bloqueo
    -- -----------------------------------------------------------------
    BEGIN
        UPDATE disponibilidad SET estado = 'bloqueado', bloqueo_expira = NULL WHERE disponibilidad_id = v_disp_id;
        RAISE EXCEPTION 'NEG-06a FAIL: Expected ck_disponibilidad_bloqueo for bloqueado+NULL!';
    EXCEPTION WHEN OTHERS THEN
        GET STACKED DIAGNOSTICS v_sqlstate = RETURNED_SQLSTATE, v_constraint = CONSTRAINT_NAME;
        IF v_sqlstate <> '23514' OR v_constraint <> 'ck_disponibilidad_bloqueo' THEN
            RAISE EXCEPTION 'NEG-06a FAIL: Expected 23514/ck_disponibilidad_bloqueo, got %/%', v_sqlstate, v_constraint;
        END IF;
        v_passed := v_passed + 1;
    END;

    BEGIN
        UPDATE disponibilidad SET estado = 'libre', bloqueo_expira = CURRENT_TIMESTAMP WHERE disponibilidad_id = v_disp_id;
        RAISE EXCEPTION 'NEG-06b FAIL: Expected ck_disponibilidad_bloqueo for libre+timestamp!';
    EXCEPTION WHEN OTHERS THEN
        GET STACKED DIAGNOSTICS v_sqlstate = RETURNED_SQLSTATE, v_constraint = CONSTRAINT_NAME;
        IF v_sqlstate <> '23514' OR v_constraint <> 'ck_disponibilidad_bloqueo' THEN
            RAISE EXCEPTION 'NEG-06b FAIL: Expected 23514/ck_disponibilidad_bloqueo, got %/%', v_sqlstate, v_constraint;
        END IF;
        v_passed := v_passed + 1;
    END;

    BEGIN
        UPDATE disponibilidad SET estado = 'vendido', bloqueo_expira = CURRENT_TIMESTAMP WHERE disponibilidad_id = v_disp_id;
        RAISE EXCEPTION 'NEG-06c FAIL: Expected ck_disponibilidad_bloqueo for vendido+timestamp!';
    EXCEPTION WHEN OTHERS THEN
        GET STACKED DIAGNOSTICS v_sqlstate = RETURNED_SQLSTATE, v_constraint = CONSTRAINT_NAME;
        IF v_sqlstate <> '23514' OR v_constraint <> 'ck_disponibilidad_bloqueo' THEN
            RAISE EXCEPTION 'NEG-06c FAIL: Expected 23514/ck_disponibilidad_bloqueo, got %/%', v_sqlstate, v_constraint;
        END IF;
        v_passed := v_passed + 1;
    END;

    -- -----------------------------------------------------------------
    -- [R4 #6] corrida_conductor: uq_corrida_conductor_titular (1 titular + 1 relevo pass; 2nd titular fail)
    -- -----------------------------------------------------------------
    INSERT INTO corrida_conductor (corrida_id, empleado_id, rol) VALUES (v_corrida_id, v_cond1, 'titular');
    INSERT INTO corrida_conductor (corrida_id, empleado_id, rol) VALUES (v_corrida_id, v_cond2, 'relevo');

    BEGIN
        INSERT INTO corrida_conductor (corrida_id, empleado_id, rol) VALUES (v_corrida_id, v_cond3, 'titular');
        RAISE EXCEPTION 'NEG-07 FAIL: Expected uq_corrida_conductor_titular violation!';
    EXCEPTION WHEN OTHERS THEN
        GET STACKED DIAGNOSTICS v_sqlstate = RETURNED_SQLSTATE, v_constraint = CONSTRAINT_NAME;
        IF v_sqlstate <> '23505' OR v_constraint <> 'uq_corrida_conductor_titular' THEN
            RAISE EXCEPTION 'NEG-07 FAIL: Expected 23505/uq_corrida_conductor_titular, got %/%', v_sqlstate, v_constraint;
        END IF;
        v_passed := v_passed + 1;
    END;

    -- -----------------------------------------------------------------
    -- [R4 #7] tarifa: ck_tarifa_precio & ex_tarifa_sin_traslape (23P01)
    -- -----------------------------------------------------------------
    INSERT INTO tarifa (terminal_origen_id, terminal_destino_id, marca_id, precio_base, vigencia_inicio, vigencia_fin)
    VALUES (v_orig_tf, v_dest_tf, 1, 0.01, v_win_ini, v_win_ini + 10);
    -- Adjacent disjoint range (+1 day) must pass
    INSERT INTO tarifa (terminal_origen_id, terminal_destino_id, marca_id, precio_base, vigencia_inicio, vigencia_fin)
    VALUES (v_orig_tf, v_dest_tf, 1, 100.00, v_win_ini + 11, v_win_ini + 20);

    BEGIN
        INSERT INTO tarifa (terminal_origen_id, terminal_destino_id, marca_id, precio_base, vigencia_inicio, vigencia_fin)
        VALUES (v_orig_tf, v_dest_tf, 2, 0.00, v_win_ini, v_win_ini + 10);
        RAISE EXCEPTION 'NEG-08a FAIL: Expected ck_tarifa_precio on 0.00!';
    EXCEPTION WHEN OTHERS THEN
        GET STACKED DIAGNOSTICS v_sqlstate = RETURNED_SQLSTATE, v_constraint = CONSTRAINT_NAME;
        IF v_sqlstate <> '23514' OR v_constraint <> 'ck_tarifa_precio' THEN
            RAISE EXCEPTION 'NEG-08a FAIL: Expected 23514/ck_tarifa_precio, got %/%', v_sqlstate, v_constraint;
        END IF;
        v_passed := v_passed + 1;
    END;

    BEGIN
        INSERT INTO tarifa (terminal_origen_id, terminal_destino_id, marca_id, precio_base, vigencia_inicio, vigencia_fin)
        VALUES (v_orig_tf, v_dest_tf, 2, -50.00, v_win_ini, v_win_ini + 10);
        RAISE EXCEPTION 'NEG-08b FAIL: Expected ck_tarifa_precio on -50.00!';
    EXCEPTION WHEN OTHERS THEN
        GET STACKED DIAGNOSTICS v_sqlstate = RETURNED_SQLSTATE, v_constraint = CONSTRAINT_NAME;
        IF v_sqlstate <> '23514' OR v_constraint <> 'ck_tarifa_precio' THEN
            RAISE EXCEPTION 'NEG-08b FAIL: Expected 23514/ck_tarifa_precio, got %/%', v_sqlstate, v_constraint;
        END IF;
        v_passed := v_passed + 1;
    END;

    -- 1-day boundary touch with DIFFERENT vigencia_inicio hits ex_tarifa_sin_traslape (23P01)
    BEGIN
        INSERT INTO tarifa (terminal_origen_id, terminal_destino_id, marca_id, precio_base, vigencia_inicio, vigencia_fin)
        VALUES (v_orig_tf, v_dest_tf, 1, 200.00, v_win_ini + 10, v_win_ini + 10);
        RAISE EXCEPTION 'NEG-09 FAIL: Expected ex_tarifa_sin_traslape (23P01)!';
    EXCEPTION WHEN OTHERS THEN
        GET STACKED DIAGNOSTICS v_sqlstate = RETURNED_SQLSTATE, v_constraint = CONSTRAINT_NAME;
        IF v_sqlstate <> '23P01' OR v_constraint <> 'ex_tarifa_sin_traslape' THEN
            RAISE EXCEPTION 'NEG-09 FAIL: Expected 23P01/ex_tarifa_sin_traslape, got %/%', v_sqlstate, v_constraint;
        END IF;
        v_passed := v_passed + 1;
    END;

    -- -----------------------------------------------------------------
    -- [R4 #8] cliente & cuenta: correo, celular, fecha_nacimiento, codigo_postal
    -- -----------------------------------------------------------------
    FOREACH v_msg IN ARRAY ARRAY['invalido@sin_tld', 'sin_arroba.com'] LOOP
        BEGIN
            INSERT INTO cliente (correo, numero_celular) VALUES (v_msg, '5512345678');
            RAISE EXCEPTION 'NEG-10 FAIL: Expected ck_cliente_correo for "%"!', v_msg;
        EXCEPTION WHEN OTHERS THEN
            GET STACKED DIAGNOSTICS v_sqlstate = RETURNED_SQLSTATE, v_constraint = CONSTRAINT_NAME;
            IF v_sqlstate <> '23514' OR v_constraint <> 'ck_cliente_correo' THEN
                RAISE EXCEPTION 'NEG-10 FAIL ("%"): Expected 23514/ck_cliente_correo, got %/%', v_msg, v_sqlstate, v_constraint;
            END IF;
            v_passed := v_passed + 1;
        END;
    END LOOP;

    -- Valid 10 and 15 digit phones
    INSERT INTO cliente (correo, numero_celular) VALUES ('neg.p10@example.com', '5512345678');
    INSERT INTO cliente (correo, numero_celular) VALUES ('neg.p15@example.com', '521551234567890');

    FOREACH v_msg IN ARRAY ARRAY['123456789', '55-1234-5678'] LOOP
        BEGIN
            INSERT INTO cliente (correo, numero_celular) VALUES ('neg.badph@example.com', v_msg);
            RAISE EXCEPTION 'NEG-11 FAIL: Expected ck_cliente_celular for "%"!', v_msg;
        EXCEPTION WHEN OTHERS THEN
            GET STACKED DIAGNOSTICS v_sqlstate = RETURNED_SQLSTATE, v_constraint = CONSTRAINT_NAME;
            IF v_sqlstate <> '23514' OR v_constraint <> 'ck_cliente_celular' THEN
                RAISE EXCEPTION 'NEG-11 FAIL ("%"): Expected 23514/ck_cliente_celular, got %/%', v_msg, v_sqlstate, v_constraint;
            END IF;
            v_passed := v_passed + 1;
        END;
    END LOOP;

    -- cuenta boundaries: 1900-01-01 & 01000 pass; 1899-12-31 & bad CP fail
    DECLARE v_c_ok INTEGER; v_c_bad1 INTEGER; v_c_bad2 INTEGER;
    BEGIN
        INSERT INTO cliente (correo, numero_celular) VALUES ('neg.cta.ok@example.com', '5500000001') RETURNING cliente_id INTO v_c_ok;
        INSERT INTO cliente (correo, numero_celular) VALUES ('neg.cta.b1@example.com', '5500000002') RETURNING cliente_id INTO v_c_bad1;
        INSERT INTO cliente (correo, numero_celular) VALUES ('neg.cta.b2@example.com', '5500000003') RETURNING cliente_id INTO v_c_bad2;

        INSERT INTO cuenta (cliente_id, nombre, apellidos, fecha_nacimiento, codigo_postal, password_hash)
        VALUES (v_c_ok, 'Ok', 'Boundary', DATE '1900-01-01', '01000', 'h');

        BEGIN
            INSERT INTO cuenta (cliente_id, nombre, apellidos, fecha_nacimiento, codigo_postal, password_hash)
            VALUES (v_c_bad1, 'Bad', 'Dob', DATE '1899-12-31', '01000', 'h');
            RAISE EXCEPTION 'NEG-12 FAIL: Expected ck_cuenta_fecha_nacimiento!';
        EXCEPTION WHEN OTHERS THEN
            GET STACKED DIAGNOSTICS v_sqlstate = RETURNED_SQLSTATE, v_constraint = CONSTRAINT_NAME;
            IF v_sqlstate <> '23514' OR v_constraint <> 'ck_cuenta_fecha_nacimiento' THEN
                RAISE EXCEPTION 'NEG-12 FAIL: Expected 23514/ck_cuenta_fecha_nacimiento, got %/%', v_sqlstate, v_constraint;
            END IF;
            v_passed := v_passed + 1;
        END;

        FOREACH v_msg IN ARRAY ARRAY['1234', '1234A'] LOOP
            BEGIN
                INSERT INTO cuenta (cliente_id, nombre, apellidos, fecha_nacimiento, codigo_postal, password_hash)
                VALUES (v_c_bad2, 'Bad', 'CP', NULL, v_msg, 'h');
                RAISE EXCEPTION 'NEG-13 FAIL: Expected ck_cuenta_codigo_postal for "%"!', v_msg;
            EXCEPTION WHEN OTHERS THEN
                GET STACKED DIAGNOSTICS v_sqlstate = RETURNED_SQLSTATE, v_constraint = CONSTRAINT_NAME;
                IF v_sqlstate <> '23514' OR v_constraint <> 'ck_cuenta_codigo_postal' THEN
                    RAISE EXCEPTION 'NEG-13 FAIL ("%"): Expected 23514/ck_cuenta_codigo_postal, got %/%', v_msg, v_sqlstate, v_constraint;
                END IF;
                v_passed := v_passed + 1;
            END;
        END LOOP;
    END;

    -- -----------------------------------------------------------------
    -- [R4 #9] saldo_max: ck_saldo_max_vigencia & ck_saldo_max_saldo
    -- -----------------------------------------------------------------
    DECLARE v_cli_sm INTEGER; v_cta_sm INTEGER;
    BEGIN
        INSERT INTO cliente (correo, numero_celular) VALUES ('neg.sm@example.com', '5500000010') RETURNING cliente_id INTO v_cli_sm;
        INSERT INTO cuenta (cliente_id, nombre, apellidos, password_hash) VALUES (v_cli_sm, 'Neg', 'SM', 'h') RETURNING cuenta_id INTO v_cta_sm;

        BEGIN
            INSERT INTO saldo_max (cuenta_id, saldo, nip_hash, fecha_creacion, fecha_vigencia)
            VALUES (v_cta_sm, 100.00, 'nip', TIMESTAMP '2026-12-10 12:00:00', DATE '2026-12-09');
            RAISE EXCEPTION 'NEG-14 FAIL: Expected ck_saldo_max_vigencia!';
        EXCEPTION WHEN OTHERS THEN
            GET STACKED DIAGNOSTICS v_sqlstate = RETURNED_SQLSTATE, v_constraint = CONSTRAINT_NAME;
            IF v_sqlstate <> '23514' OR v_constraint <> 'ck_saldo_max_vigencia' THEN
                RAISE EXCEPTION 'NEG-14 FAIL: Expected 23514/ck_saldo_max_vigencia, got %/%', v_sqlstate, v_constraint;
            END IF;
            v_passed := v_passed + 1;
        END;

        BEGIN
            INSERT INTO saldo_max (cuenta_id, saldo, nip_hash, fecha_creacion, fecha_vigencia)
            VALUES (v_cta_sm, -0.01, 'nip', TIMESTAMP '2026-12-10 12:00:00', DATE '2026-12-10');
            RAISE EXCEPTION 'NEG-15 FAIL: Expected ck_saldo_max_saldo on -0.01!';
        EXCEPTION WHEN OTHERS THEN
            GET STACKED DIAGNOSTICS v_sqlstate = RETURNED_SQLSTATE, v_constraint = CONSTRAINT_NAME;
            IF v_sqlstate <> '23514' OR v_constraint <> 'ck_saldo_max_saldo' THEN
                RAISE EXCEPTION 'NEG-15 FAIL: Expected 23514/ck_saldo_max_saldo, got %/%', v_sqlstate, v_constraint;
            END IF;
            v_passed := v_passed + 1;
        END;
    END;

    -- -----------------------------------------------------------------
    -- [R4 #10] carrito_reservacion: ck_carrito_reservacion_expira
    -- -----------------------------------------------------------------
    -- Exact +2h passes
    INSERT INTO carrito_reservacion (cliente_id, clave_reservacion, fecha_creacion, expira_en, total, estado, canal_venta)
    VALUES (v_cli_id, 'NEGEXP2H', TIMESTAMP '2026-12-10 10:00:00', TIMESTAMP '2026-12-10 12:00:00', 0, 'pendiente', 'web');

    FOREACH v_msg IN ARRAY ARRAY['0 seconds', '-1 minute', '2 hours 1 second'] LOOP
        BEGIN
            INSERT INTO carrito_reservacion (cliente_id, clave_reservacion, fecha_creacion, expira_en, total, estado, canal_venta)
            VALUES (v_cli_id, 'NEGEXPBAD', TIMESTAMP '2026-12-10 10:00:00', TIMESTAMP '2026-12-10 10:00:00' + v_msg::interval, 0, 'pendiente', 'web');
            RAISE EXCEPTION 'NEG-16 FAIL: Expected ck_carrito_reservacion_expira for "+" "%"!', v_msg;
        EXCEPTION WHEN OTHERS THEN
            GET STACKED DIAGNOSTICS v_sqlstate = RETURNED_SQLSTATE, v_constraint = CONSTRAINT_NAME;
            IF v_sqlstate <> '23514' OR v_constraint <> 'ck_carrito_reservacion_expira' THEN
                RAISE EXCEPTION 'NEG-16 FAIL ("%"): Expected 23514/ck_carrito_reservacion_expira, got %/%', v_msg, v_sqlstate, v_constraint;
            END IF;
            v_passed := v_passed + 1;
        END;
    END LOOP;

    -- -----------------------------------------------------------------
    -- [R4 #11] pago: ck_pago_referencia_estado
    -- -----------------------------------------------------------------
    BEGIN
        INSERT INTO pago (reservacion_id, metodo_pago, monto, referencia, estado)
        VALUES (v_res_id, 'tarjeta_credito', 100.00, NULL, 'aprobado');
        RAISE EXCEPTION 'NEG-17a FAIL: Expected ck_pago_referencia_estado for aprobado+NULL!';
    EXCEPTION WHEN OTHERS THEN
        GET STACKED DIAGNOSTICS v_sqlstate = RETURNED_SQLSTATE, v_constraint = CONSTRAINT_NAME;
        IF v_sqlstate <> '23514' OR v_constraint <> 'ck_pago_referencia_estado' THEN
            RAISE EXCEPTION 'NEG-17a FAIL: Expected 23514/ck_pago_referencia_estado, got %/%', v_sqlstate, v_constraint;
        END IF;
        v_passed := v_passed + 1;
    END;

    BEGIN
        INSERT INTO pago (reservacion_id, metodo_pago, monto, referencia, estado)
        VALUES (v_res_id, 'tarjeta_credito', 100.00, 'AUT-BAD-REJ', 'rechazado');
        RAISE EXCEPTION 'NEG-17b FAIL: Expected ck_pago_referencia_estado for rechazado+ref!';
    EXCEPTION WHEN OTHERS THEN
        GET STACKED DIAGNOSTICS v_sqlstate = RETURNED_SQLSTATE, v_constraint = CONSTRAINT_NAME;
        IF v_sqlstate <> '23514' OR v_constraint <> 'ck_pago_referencia_estado' THEN
            RAISE EXCEPTION 'NEG-17b FAIL: Expected 23514/ck_pago_referencia_estado, got %/%', v_sqlstate, v_constraint;
        END IF;
        v_passed := v_passed + 1;
    END;

    -- -----------------------------------------------------------------
    -- [R4 #12] contribuyente & factura: RFC, CP, regimen, total>0, uuid_vigente
    -- -----------------------------------------------------------------
    -- Valid SAT RFC with Ñ and & (13-char fisica and 12-char moral) pass
    INSERT INTO contribuyente (cuenta_id, rfc, razon_social, regimen_fiscal, uso_cfdi, codigo_postal, correo)
    VALUES (v_cta_id, 'N&AÑ900101AB1', 'PERSONA FISICA', '612', 'G03', '01000', 'neg.base@example.com');
    INSERT INTO contribuyente (cuenta_id, rfc, razon_social, regimen_fiscal, uso_cfdi, codigo_postal, correo)
    VALUES (v_cta_id, 'T&G190314PL5', 'EMPRESA MORAL SA', '601', 'G03', '01000', 'neg.base@example.com');

    BEGIN
        INSERT INTO contribuyente (cuenta_id, rfc, razon_social, regimen_fiscal, uso_cfdi, codigo_postal, correo)
        VALUES (v_cta_id, 'BADRFC123', 'BAD', '612', 'G03', '01000', 'neg.base@example.com');
        RAISE EXCEPTION 'NEG-18a FAIL: Expected ck_contribuyente_rfc!';
    EXCEPTION WHEN OTHERS THEN
        GET STACKED DIAGNOSTICS v_sqlstate = RETURNED_SQLSTATE, v_constraint = CONSTRAINT_NAME;
        IF v_sqlstate <> '23514' OR v_constraint <> 'ck_contribuyente_rfc' THEN
            RAISE EXCEPTION 'NEG-18a FAIL: Expected 23514/ck_contribuyente_rfc, got %/%', v_sqlstate, v_constraint;
        END IF;
        v_passed := v_passed + 1;
    END;

    BEGIN
        INSERT INTO contribuyente (cuenta_id, rfc, razon_social, regimen_fiscal, uso_cfdi, codigo_postal, correo)
        VALUES (v_cta_id, 'RESE590224K21', 'BAD', '60', 'G03', '01000', 'neg.base@example.com');
        RAISE EXCEPTION 'NEG-18b FAIL: Expected ck_contribuyente_regimen!';
    EXCEPTION WHEN OTHERS THEN
        GET STACKED DIAGNOSTICS v_sqlstate = RETURNED_SQLSTATE, v_constraint = CONSTRAINT_NAME;
        IF v_sqlstate <> '23514' OR v_constraint <> 'ck_contribuyente_regimen' THEN
            RAISE EXCEPTION 'NEG-18b FAIL: Expected 23514/ck_contribuyente_regimen, got %/%', v_sqlstate, v_constraint;
        END IF;
        v_passed := v_passed + 1;
    END;

    BEGIN
        INSERT INTO contribuyente (cuenta_id, rfc, razon_social, regimen_fiscal, uso_cfdi, codigo_postal, correo)
        VALUES (v_cta_id, 'RESE590224K21', 'BAD', '612', 'G03', '1234', 'neg.base@example.com');
        RAISE EXCEPTION 'NEG-18c FAIL: Expected ck_contribuyente_cp!';
    EXCEPTION WHEN OTHERS THEN
        GET STACKED DIAGNOSTICS v_sqlstate = RETURNED_SQLSTATE, v_constraint = CONSTRAINT_NAME;
        IF v_sqlstate <> '23514' OR v_constraint <> 'ck_contribuyente_cp' THEN
            RAISE EXCEPTION 'NEG-18c FAIL: Expected 23514/ck_contribuyente_cp, got %/%', v_sqlstate, v_constraint;
        END IF;
        v_passed := v_passed + 1;
    END;

    -- factura: cancelada + NULL uuid_sat allowed by schema; vigente + NULL uuid_sat fails
    INSERT INTO factura (folio_factura, uuid_sat, contribuyente_id, rfc, razon_social, regimen_fiscal, uso_cfdi, codigo_postal, subtotal, impuestos, total, estatus)
    VALUES ('FAC-NEG-CAN0', NULL, v_cb_id, 'XAXX010101000', 'NEG', '612', 'G03', '01000', 86.21, 13.79, 100.00, 'cancelada');

    BEGIN
        INSERT INTO factura (folio_factura, uuid_sat, contribuyente_id, rfc, razon_social, regimen_fiscal, uso_cfdi, codigo_postal, subtotal, impuestos, total, estatus)
        VALUES ('FAC-NEG-BAD1', gen_random_uuid(), v_cb_id, 'INVALIDO', 'NEG', '612', 'G03', '01000', 86.21, 13.79, 100.00, 'vigente');
        RAISE EXCEPTION 'NEG-19a FAIL: Expected ck_factura_rfc!';
    EXCEPTION WHEN OTHERS THEN
        GET STACKED DIAGNOSTICS v_sqlstate = RETURNED_SQLSTATE, v_constraint = CONSTRAINT_NAME;
        IF v_sqlstate <> '23514' OR v_constraint <> 'ck_factura_rfc' THEN
            RAISE EXCEPTION 'NEG-19a FAIL: Expected 23514/ck_factura_rfc, got %/%', v_sqlstate, v_constraint;
        END IF;
        v_passed := v_passed + 1;
    END;

    BEGIN
        INSERT INTO factura (folio_factura, uuid_sat, contribuyente_id, rfc, razon_social, regimen_fiscal, uso_cfdi, codigo_postal, subtotal, impuestos, total, estatus)
        VALUES ('FAC-NEG-BAD2', gen_random_uuid(), v_cb_id, 'XAXX010101000', 'NEG', '60A', 'G03', '01000', 86.21, 13.79, 100.00, 'vigente');
        RAISE EXCEPTION 'NEG-19b FAIL: Expected ck_factura_regimen!';
    EXCEPTION WHEN OTHERS THEN
        GET STACKED DIAGNOSTICS v_sqlstate = RETURNED_SQLSTATE, v_constraint = CONSTRAINT_NAME;
        IF v_sqlstate <> '23514' OR v_constraint <> 'ck_factura_regimen' THEN
            RAISE EXCEPTION 'NEG-19b FAIL: Expected 23514/ck_factura_regimen, got %/%', v_sqlstate, v_constraint;
        END IF;
        v_passed := v_passed + 1;
    END;

    BEGIN
        INSERT INTO factura (folio_factura, uuid_sat, contribuyente_id, rfc, razon_social, regimen_fiscal, uso_cfdi, codigo_postal, subtotal, impuestos, total, estatus)
        VALUES ('FAC-NEG-BAD3', gen_random_uuid(), v_cb_id, 'XAXX010101000', 'NEG', '612', 'G03', 'ABCDE', 86.21, 13.79, 100.00, 'vigente');
        RAISE EXCEPTION 'NEG-19c FAIL: Expected ck_factura_cp!';
    EXCEPTION WHEN OTHERS THEN
        GET STACKED DIAGNOSTICS v_sqlstate = RETURNED_SQLSTATE, v_constraint = CONSTRAINT_NAME;
        IF v_sqlstate <> '23514' OR v_constraint <> 'ck_factura_cp' THEN
            RAISE EXCEPTION 'NEG-19c FAIL: Expected 23514/ck_factura_cp, got %/%', v_sqlstate, v_constraint;
        END IF;
        v_passed := v_passed + 1;
    END;

    BEGIN
        INSERT INTO factura (folio_factura, uuid_sat, contribuyente_id, rfc, razon_social, regimen_fiscal, uso_cfdi, codigo_postal, subtotal, impuestos, total, estatus)
        VALUES ('FAC-NEG-BAD4', gen_random_uuid(), v_cb_id, 'XAXX010101000', 'NEG', '612', 'G03', '01000', 0.00, 0.00, 0.00, 'vigente');
        RAISE EXCEPTION 'NEG-19d FAIL: Expected ck_factura_total_positivo!';
    EXCEPTION WHEN OTHERS THEN
        GET STACKED DIAGNOSTICS v_sqlstate = RETURNED_SQLSTATE, v_constraint = CONSTRAINT_NAME;
        IF v_sqlstate <> '23514' OR v_constraint <> 'ck_factura_total_positivo' THEN
            RAISE EXCEPTION 'NEG-19d FAIL: Expected 23514/ck_factura_total_positivo, got %/%', v_sqlstate, v_constraint;
        END IF;
        v_passed := v_passed + 1;
    END;

    BEGIN
        INSERT INTO factura (folio_factura, uuid_sat, contribuyente_id, rfc, razon_social, regimen_fiscal, uso_cfdi, codigo_postal, subtotal, impuestos, total, estatus)
        VALUES ('FAC-NEG-BAD5', NULL, v_cb_id, 'XAXX010101000', 'NEG', '612', 'G03', '01000', 86.21, 13.79, 100.00, 'vigente');
        RAISE EXCEPTION 'NEG-19e FAIL: Expected ck_factura_uuid_vigente!';
    EXCEPTION WHEN OTHERS THEN
        GET STACKED DIAGNOSTICS v_sqlstate = RETURNED_SQLSTATE, v_constraint = CONSTRAINT_NAME;
        IF v_sqlstate <> '23514' OR v_constraint <> 'ck_factura_uuid_vigente' THEN
            RAISE EXCEPTION 'NEG-19e FAIL: Expected 23514/ck_factura_uuid_vigente, got %/%', v_sqlstate, v_constraint;
        END IF;
        v_passed := v_passed + 1;
    END;

    -- -----------------------------------------------------------------
    -- [R4 #13] detalle_saldo_max: ck_detalle_saldo_max_tipo + 2 partial UQs
    -- -----------------------------------------------------------------
    BEGIN
        INSERT INTO detalle_saldo_max (cancelacion_id, saldo_max_id, pago_id, tipo_movimiento, monto)
        VALUES (NULL, v_sm_id, v_pago_id, 'abono', 10.00);
        RAISE EXCEPTION 'NEG-20a FAIL: Expected ck_detalle_saldo_max_tipo (abono+pago_id)!';
    EXCEPTION WHEN OTHERS THEN
        GET STACKED DIAGNOSTICS v_sqlstate = RETURNED_SQLSTATE, v_constraint = CONSTRAINT_NAME;
        IF v_sqlstate <> '23514' OR v_constraint <> 'ck_detalle_saldo_max_tipo' THEN
            RAISE EXCEPTION 'NEG-20a FAIL: Expected 23514/ck_detalle_saldo_max_tipo, got %/%', v_sqlstate, v_constraint;
        END IF;
        v_passed := v_passed + 1;
    END;

    BEGIN
        INSERT INTO detalle_saldo_max (cancelacion_id, saldo_max_id, pago_id, tipo_movimiento, monto)
        VALUES (v_canc_id, v_sm_id, v_pago_id, 'abono', 10.00);
        RAISE EXCEPTION 'NEG-20b FAIL: Expected ck_detalle_saldo_max_tipo (both IDs)!';
    EXCEPTION WHEN OTHERS THEN
        GET STACKED DIAGNOSTICS v_sqlstate = RETURNED_SQLSTATE, v_constraint = CONSTRAINT_NAME;
        IF v_sqlstate <> '23514' OR v_constraint <> 'ck_detalle_saldo_max_tipo' THEN
            RAISE EXCEPTION 'NEG-20b FAIL: Expected 23514/ck_detalle_saldo_max_tipo, got %/%', v_sqlstate, v_constraint;
        END IF;
        v_passed := v_passed + 1;
    END;

    BEGIN
        INSERT INTO detalle_saldo_max (cancelacion_id, saldo_max_id, pago_id, tipo_movimiento, monto)
        VALUES (v_canc_id, v_sm_id, NULL, 'cargo', 10.00);
        RAISE EXCEPTION 'NEG-20c FAIL: Expected ck_detalle_saldo_max_tipo (cargo+canc_id)!';
    EXCEPTION WHEN OTHERS THEN
        GET STACKED DIAGNOSTICS v_sqlstate = RETURNED_SQLSTATE, v_constraint = CONSTRAINT_NAME;
        IF v_sqlstate <> '23514' OR v_constraint <> 'ck_detalle_saldo_max_tipo' THEN
            RAISE EXCEPTION 'NEG-20c FAIL: Expected 23514/ck_detalle_saldo_max_tipo, got %/%', v_sqlstate, v_constraint;
        END IF;
        v_passed := v_passed + 1;
    END;

    BEGIN
        INSERT INTO detalle_saldo_max (cancelacion_id, saldo_max_id, pago_id, tipo_movimiento, monto)
        VALUES (NULL, v_sm_id, NULL, 'cargo', 10.00);
        RAISE EXCEPTION 'NEG-20d FAIL: Expected ck_detalle_saldo_max_tipo (neither ID)!';
    EXCEPTION WHEN OTHERS THEN
        GET STACKED DIAGNOSTICS v_sqlstate = RETURNED_SQLSTATE, v_constraint = CONSTRAINT_NAME;
        IF v_sqlstate <> '23514' OR v_constraint <> 'ck_detalle_saldo_max_tipo' THEN
            RAISE EXCEPTION 'NEG-20d FAIL: Expected 23514/ck_detalle_saldo_max_tipo, got %/%', v_sqlstate, v_constraint;
        END IF;
        v_passed := v_passed + 1;
    END;

    BEGIN
        INSERT INTO detalle_saldo_max (cancelacion_id, saldo_max_id, pago_id, tipo_movimiento, monto)
        VALUES (v_canc_id, v_sm_id, NULL, 'otro', 10.00);
        RAISE EXCEPTION 'NEG-20e FAIL: Expected ck_detalle_saldo_max_tipo (invalid type)!';
    EXCEPTION WHEN OTHERS THEN
        GET STACKED DIAGNOSTICS v_sqlstate = RETURNED_SQLSTATE, v_constraint = CONSTRAINT_NAME;
        IF v_sqlstate <> '23514' OR v_constraint <> 'ck_detalle_saldo_max_tipo' THEN
            RAISE EXCEPTION 'NEG-20e FAIL: Expected 23514/ck_detalle_saldo_max_tipo, got %/%', v_sqlstate, v_constraint;
        END IF;
        v_passed := v_passed + 1;
    END;

    -- Partial unique index duplicates on cancelacion_id and pago_id
    INSERT INTO detalle_saldo_max (cancelacion_id, saldo_max_id, pago_id, tipo_movimiento, monto)
    VALUES (v_canc_id, v_sm_id, NULL, 'abono', 100.00);

    BEGIN
        INSERT INTO detalle_saldo_max (cancelacion_id, saldo_max_id, pago_id, tipo_movimiento, monto)
        VALUES (v_canc_id, v_sm_id, NULL, 'abono', 50.00);
        RAISE EXCEPTION 'NEG-21a FAIL: Expected uq_detalle_saldo_max_cancelacion!';
    EXCEPTION WHEN OTHERS THEN
        GET STACKED DIAGNOSTICS v_sqlstate = RETURNED_SQLSTATE, v_constraint = CONSTRAINT_NAME;
        IF v_sqlstate <> '23505' OR v_constraint <> 'uq_detalle_saldo_max_cancelacion' THEN
            RAISE EXCEPTION 'NEG-21a FAIL: Expected 23505/uq_detalle_saldo_max_cancelacion, got %/%', v_sqlstate, v_constraint;
        END IF;
        v_passed := v_passed + 1;
    END;

    INSERT INTO detalle_saldo_max (cancelacion_id, saldo_max_id, pago_id, tipo_movimiento, monto)
    VALUES (NULL, v_sm_id, v_pago_id, 'cargo', 100.00);

    BEGIN
        INSERT INTO detalle_saldo_max (cancelacion_id, saldo_max_id, pago_id, tipo_movimiento, monto)
        VALUES (NULL, v_sm_id, v_pago_id, 'cargo', 50.00);
        RAISE EXCEPTION 'NEG-21b FAIL: Expected uq_detalle_saldo_max_pago!';
    EXCEPTION WHEN OTHERS THEN
        GET STACKED DIAGNOSTICS v_sqlstate = RETURNED_SQLSTATE, v_constraint = CONSTRAINT_NAME;
        IF v_sqlstate <> '23505' OR v_constraint <> 'uq_detalle_saldo_max_pago' THEN
            RAISE EXCEPTION 'NEG-21b FAIL: Expected 23505/uq_detalle_saldo_max_pago, got %/%', v_sqlstate, v_constraint;
        END IF;
        v_passed := v_passed + 1;
    END;

    -- -----------------------------------------------------------------
    -- [R4 #14] conductor subtype FK & GENERATED ALWAYS (428C9)
    -- -----------------------------------------------------------------
    BEGIN
        INSERT INTO conductor (empleado_id, numero_licencia, vencimiento_licencia, estado_actual)
        VALUES (v_mec_id, 'NEGMEC99999', DATE '2028-01-01', 'disponible');
        RAISE EXCEPTION 'NEG-22a FAIL: Expected fk_conductor_empleado_tipo for mecanico!';
    EXCEPTION WHEN OTHERS THEN
        GET STACKED DIAGNOSTICS v_sqlstate = RETURNED_SQLSTATE, v_constraint = CONSTRAINT_NAME;
        IF v_sqlstate <> '23503' OR v_constraint <> 'fk_conductor_empleado_tipo' THEN
            RAISE EXCEPTION 'NEG-22a FAIL: Expected 23503/fk_conductor_empleado_tipo, got %/%', v_sqlstate, v_constraint;
        END IF;
        v_passed := v_passed + 1;
    END;

    BEGIN
        UPDATE empleado SET tipo_empleado = 'mecanico' WHERE empleado_id = v_cond1;
        RAISE EXCEPTION 'NEG-22b FAIL: Expected fk_conductor_empleado_tipo on empleado update!';
    EXCEPTION WHEN OTHERS THEN
        GET STACKED DIAGNOSTICS v_sqlstate = RETURNED_SQLSTATE, v_constraint = CONSTRAINT_NAME;
        IF v_sqlstate <> '23503' OR v_constraint <> 'fk_conductor_empleado_tipo' THEN
            RAISE EXCEPTION 'NEG-22b FAIL: Expected 23503/fk_conductor_empleado_tipo, got %/%', v_sqlstate, v_constraint;
        END IF;
        v_passed := v_passed + 1;
    END;

    BEGIN
        INSERT INTO conductor (empleado_id, tipo_empleado, numero_licencia, vencimiento_licencia)
        VALUES (v_mec_id, 'taquillero', 'NEGGEN99999', DATE '2028-01-01');
        RAISE EXCEPTION 'NEG-22c FAIL: Expected 428C9 GENERATED ALWAYS!';
    EXCEPTION WHEN OTHERS THEN
        GET STACKED DIAGNOSTICS v_sqlstate = RETURNED_SQLSTATE;
        IF v_sqlstate <> '428C9' THEN
            RAISE EXCEPTION 'NEG-22c FAIL: Expected 428C9, got %', v_sqlstate;
        END IF;
        v_passed := v_passed + 1;
    END;

    -- -----------------------------------------------------------------
    -- [Core FKs] 23503
    -- -----------------------------------------------------------------
    BEGIN
        INSERT INTO corrida (autobus_id, ruta_id, fecha_hora_salida, tipo_corrida, anden, puerta)
        VALUES (-999, v_ruta_id, TIMESTAMP '2027-07-12 10:00:00', 'directo', 1, 1);
        RAISE EXCEPTION 'NEG-23a FAIL: Expected fk_corrida_autobus!';
    EXCEPTION WHEN OTHERS THEN
        GET STACKED DIAGNOSTICS v_sqlstate = RETURNED_SQLSTATE, v_constraint = CONSTRAINT_NAME;
        IF v_sqlstate <> '23503' OR v_constraint <> 'fk_corrida_autobus' THEN
            RAISE EXCEPTION 'NEG-23a FAIL: Expected 23503/fk_corrida_autobus, got %/%', v_sqlstate, v_constraint;
        END IF;
        v_passed := v_passed + 1;
    END;

    BEGIN
        INSERT INTO boleto (boleto_id, folio_factura, detalle_id, estado)
        VALUES ('BOL-NEG-FK1', 'FAC-NOEXISTE', v_det_id2, 'vigente');
        RAISE EXCEPTION 'NEG-23b FAIL: Expected fk_boleto_factura!';
    EXCEPTION WHEN OTHERS THEN
        GET STACKED DIAGNOSTICS v_sqlstate = RETURNED_SQLSTATE, v_constraint = CONSTRAINT_NAME;
        IF v_sqlstate <> '23503' OR v_constraint <> 'fk_boleto_factura' THEN
            RAISE EXCEPTION 'NEG-23b FAIL: Expected 23503/fk_boleto_factura, got %/%', v_sqlstate, v_constraint;
        END IF;
        v_passed := v_passed + 1;
    END;

    BEGIN
        INSERT INTO factura (folio_factura, uuid_sat, contribuyente_id, rfc, razon_social, regimen_fiscal, uso_cfdi, codigo_postal, subtotal, impuestos, total, estatus)
        VALUES ('FAC-NEG-FK1', gen_random_uuid(), -999, 'XAXX010101000', 'NEG', '612', 'G03', '01000', 86.21, 13.79, 100.00, 'vigente');
        RAISE EXCEPTION 'NEG-23c FAIL: Expected fk_factura_contribuyente!';
    EXCEPTION WHEN OTHERS THEN
        GET STACKED DIAGNOSTICS v_sqlstate = RETURNED_SQLSTATE, v_constraint = CONSTRAINT_NAME;
        IF v_sqlstate <> '23503' OR v_constraint <> 'fk_factura_contribuyente' THEN
            RAISE EXCEPTION 'NEG-23c FAIL: Expected 23503/fk_factura_contribuyente, got %/%', v_sqlstate, v_constraint;
        END IF;
        v_passed := v_passed + 1;
    END;

    BEGIN
        INSERT INTO pago (reservacion_id, metodo_pago, monto, referencia, estado)
        VALUES (-999, 'efectivo', 50.00, 'TAQ-NEG', 'aprobado');
        RAISE EXCEPTION 'NEG-23d FAIL: Expected fk_pago_reservacion!';
    EXCEPTION WHEN OTHERS THEN
        GET STACKED DIAGNOSTICS v_sqlstate = RETURNED_SQLSTATE, v_constraint = CONSTRAINT_NAME;
        IF v_sqlstate <> '23503' OR v_constraint <> 'fk_pago_reservacion' THEN
            RAISE EXCEPTION 'NEG-23d FAIL: Expected 23503/fk_pago_reservacion, got %/%', v_sqlstate, v_constraint;
        END IF;
        v_passed := v_passed + 1;
    END;

    BEGIN
        INSERT INTO detalle_carrito (reservacion_id, tarifa_id, tipo_tarifa_id, categoria_id, nombre_pasajero, apellidos_pasajero, precio, seguro, estado)
        VALUES (v_res_id, -999, v_tt_id, v_cat_id, 'X', 'Y', 50.00, FALSE, 'pendiente');
        RAISE EXCEPTION 'NEG-23e FAIL: Expected fk_detalle_carrito_tarifa!';
    EXCEPTION WHEN OTHERS THEN
        GET STACKED DIAGNOSTICS v_sqlstate = RETURNED_SQLSTATE, v_constraint = CONSTRAINT_NAME;
        IF v_sqlstate <> '23503' OR v_constraint <> 'fk_detalle_carrito_tarifa' THEN
            RAISE EXCEPTION 'NEG-23e FAIL: Expected 23503/fk_detalle_carrito_tarifa, got %/%', v_sqlstate, v_constraint;
        END IF;
        v_passed := v_passed + 1;
    END;

    -- -----------------------------------------------------------------
    -- [Core NOT NULLs] 23502 (PG 18.6: check TABLE_NAME + COLUMN_NAME)
    -- -----------------------------------------------------------------
    BEGIN
        INSERT INTO cliente (correo, numero_celular) VALUES (NULL, '5512345678');
        RAISE EXCEPTION 'NEG-24a FAIL: Expected 23502 on cliente.correo!';
    EXCEPTION WHEN OTHERS THEN
        GET STACKED DIAGNOSTICS v_sqlstate = RETURNED_SQLSTATE, v_table = TABLE_NAME, v_column = COLUMN_NAME;
        IF v_sqlstate <> '23502' OR v_table <> 'cliente' OR v_column <> 'correo' THEN
            RAISE EXCEPTION 'NEG-24a FAIL: Expected 23502 cliente.correo, got % %.%', v_sqlstate, v_table, v_column;
        END IF;
        v_passed := v_passed + 1;
    END;

    BEGIN
        INSERT INTO corrida (autobus_id, ruta_id, fecha_hora_salida, tipo_corrida, anden, puerta)
        VALUES (v_bus_id, v_ruta_id, NULL, 'directo', 1, 1);
        RAISE EXCEPTION 'NEG-24b FAIL: Expected 23502 on corrida.fecha_hora_salida!';
    EXCEPTION WHEN OTHERS THEN
        GET STACKED DIAGNOSTICS v_sqlstate = RETURNED_SQLSTATE, v_table = TABLE_NAME, v_column = COLUMN_NAME;
        IF v_sqlstate <> '23502' OR v_table <> 'corrida' OR v_column <> 'fecha_hora_salida' THEN
            RAISE EXCEPTION 'NEG-24b FAIL: Expected 23502 corrida.fecha_hora_salida, got % %.%', v_sqlstate, v_table, v_column;
        END IF;
        v_passed := v_passed + 1;
    END;

    BEGIN
        INSERT INTO factura (folio_factura, uuid_sat, contribuyente_id, rfc, razon_social, regimen_fiscal, uso_cfdi, codigo_postal, subtotal, impuestos, total, estatus)
        VALUES ('FAC-NEG-NN', gen_random_uuid(), v_cb_id, 'XAXX010101000', NULL, '612', 'G03', '01000', 86.21, 13.79, 100.00, 'vigente');
        RAISE EXCEPTION 'NEG-24c FAIL: Expected 23502 on factura.razon_social!';
    EXCEPTION WHEN OTHERS THEN
        GET STACKED DIAGNOSTICS v_sqlstate = RETURNED_SQLSTATE, v_table = TABLE_NAME, v_column = COLUMN_NAME;
        IF v_sqlstate <> '23502' OR v_table <> 'factura' OR v_column <> 'razon_social' THEN
            RAISE EXCEPTION 'NEG-24c FAIL: Expected 23502 factura.razon_social, got % %.%', v_sqlstate, v_table, v_column;
        END IF;
        v_passed := v_passed + 1;
    END;

    BEGIN
        INSERT INTO boleto (boleto_id, folio_factura, detalle_id, estado)
        VALUES ('BOL-NEG-NN', NULL, NULL, 'vigente');
        RAISE EXCEPTION 'NEG-24d FAIL: Expected 23502 on boleto.detalle_id!';
    EXCEPTION WHEN OTHERS THEN
        GET STACKED DIAGNOSTICS v_sqlstate = RETURNED_SQLSTATE, v_table = TABLE_NAME, v_column = COLUMN_NAME;
        IF v_sqlstate <> '23502' OR v_table <> 'boleto' OR v_column <> 'detalle_id' THEN
            RAISE EXCEPTION 'NEG-24d FAIL: Expected 23502 boleto.detalle_id, got % %.%', v_sqlstate, v_table, v_column;
        END IF;
        v_passed := v_passed + 1;
    END;

    -- -----------------------------------------------------------------
    -- [Core CHECKs] 23514
    -- -----------------------------------------------------------------
    BEGIN
        INSERT INTO tramo (ruta_id, terminal_origen_id, terminal_destino_id, secuencia, min_salida, min_llegada)
        VALUES (v_ruta_id, v_tramo_orig2, v_tramo_dest, v_next_sec, 100, 100);
        RAISE EXCEPTION 'NEG-25a FAIL: Expected ck_tramo_minutos!';
    EXCEPTION WHEN OTHERS THEN
        GET STACKED DIAGNOSTICS v_sqlstate = RETURNED_SQLSTATE, v_constraint = CONSTRAINT_NAME;
        IF v_sqlstate <> '23514' OR v_constraint <> 'ck_tramo_minutos' THEN
            RAISE EXCEPTION 'NEG-25a FAIL: Expected 23514/ck_tramo_minutos, got %/%', v_sqlstate, v_constraint;
        END IF;
        v_passed := v_passed + 1;
    END;

    BEGIN
        INSERT INTO corrida (autobus_id, ruta_id, fecha_hora_salida, tipo_corrida, estado, anden, puerta)
        VALUES (v_bus_id, v_ruta_id, TIMESTAMP '2027-07-13 10:00:00', 'directo', 'invalido', 1, 1);
        RAISE EXCEPTION 'NEG-25b FAIL: Expected ck_corrida_estado!';
    EXCEPTION WHEN OTHERS THEN
        GET STACKED DIAGNOSTICS v_sqlstate = RETURNED_SQLSTATE, v_constraint = CONSTRAINT_NAME;
        IF v_sqlstate <> '23514' OR v_constraint <> 'ck_corrida_estado' THEN
            RAISE EXCEPTION 'NEG-25b FAIL: Expected 23514/ck_corrida_estado, got %/%', v_sqlstate, v_constraint;
        END IF;
        v_passed := v_passed + 1;
    END;

    BEGIN
        INSERT INTO factura (folio_factura, uuid_sat, contribuyente_id, rfc, razon_social, regimen_fiscal, uso_cfdi, codigo_postal, subtotal, impuestos, total, estatus)
        VALUES ('FAC-NEG-IMP', gen_random_uuid(), v_cb_id, 'XAXX010101000', 'NEG', '612', 'G03', '01000', 86.21, 13.79, 100.01, 'vigente');
        RAISE EXCEPTION 'NEG-25c FAIL: Expected ck_factura_importes!';
    EXCEPTION WHEN OTHERS THEN
        GET STACKED DIAGNOSTICS v_sqlstate = RETURNED_SQLSTATE, v_constraint = CONSTRAINT_NAME;
        IF v_sqlstate <> '23514' OR v_constraint <> 'ck_factura_importes' THEN
            RAISE EXCEPTION 'NEG-25c FAIL: Expected 23514/ck_factura_importes, got %/%', v_sqlstate, v_constraint;
        END IF;
        v_passed := v_passed + 1;
    END;

    BEGIN
        INSERT INTO boleto (boleto_id, folio_factura, detalle_id, boleto_reemplazado_id, estado)
        VALUES ('BOL-NEG-SELF', NULL, v_det_id2, 'BOL-NEG-SELF', 'vigente');
        RAISE EXCEPTION 'NEG-25d FAIL: Expected ck_boleto_reemplazo!';
    EXCEPTION WHEN OTHERS THEN
        GET STACKED DIAGNOSTICS v_sqlstate = RETURNED_SQLSTATE, v_constraint = CONSTRAINT_NAME;
        IF v_sqlstate <> '23514' OR v_constraint <> 'ck_boleto_reemplazo' THEN
            RAISE EXCEPTION 'NEG-25d FAIL: Expected 23514/ck_boleto_reemplazo, got %/%', v_sqlstate, v_constraint;
        END IF;
        v_passed := v_passed + 1;
    END;

    BEGIN
        INSERT INTO cancelacion (boleto_id, motivo, monto_reembolso, estado_reembolso)
        VALUES ('BOL-NEG-BASE3', 'Neg', -1.00, 'pendiente');
        RAISE EXCEPTION 'NEG-25e FAIL: Expected ck_cancelacion_monto!';
    EXCEPTION WHEN OTHERS THEN
        GET STACKED DIAGNOSTICS v_sqlstate = RETURNED_SQLSTATE, v_constraint = CONSTRAINT_NAME;
        IF v_sqlstate <> '23514' OR v_constraint <> 'ck_cancelacion_monto' THEN
            RAISE EXCEPTION 'NEG-25e FAIL: Expected 23514/ck_cancelacion_monto, got %/%', v_sqlstate, v_constraint;
        END IF;
        v_passed := v_passed + 1;
    END;

    BEGIN
        INSERT INTO pago (reservacion_id, metodo_pago, monto, referencia, estado)
        VALUES (v_res_id, 'efectivo', 0.00, 'TAQ-0', 'aprobado');
        RAISE EXCEPTION 'NEG-25f FAIL: Expected ck_pago_monto!';
    EXCEPTION WHEN OTHERS THEN
        GET STACKED DIAGNOSTICS v_sqlstate = RETURNED_SQLSTATE, v_constraint = CONSTRAINT_NAME;
        IF v_sqlstate <> '23514' OR v_constraint <> 'ck_pago_monto' THEN
            RAISE EXCEPTION 'NEG-25f FAIL: Expected 23514/ck_pago_monto, got %/%', v_sqlstate, v_constraint;
        END IF;
        v_passed := v_passed + 1;
    END;

    BEGIN
        INSERT INTO detalle_saldo_max (cancelacion_id, saldo_max_id, pago_id, tipo_movimiento, monto)
        VALUES (v_canc_id, v_sm_id, NULL, 'abono', 0.00);
        RAISE EXCEPTION 'NEG-25g FAIL: Expected ck_detalle_saldo_max_monto!';
    EXCEPTION WHEN OTHERS THEN
        GET STACKED DIAGNOSTICS v_sqlstate = RETURNED_SQLSTATE, v_constraint = CONSTRAINT_NAME;
        IF v_sqlstate <> '23514' OR v_constraint <> 'ck_detalle_saldo_max_monto' THEN
            RAISE EXCEPTION 'NEG-25g FAIL: Expected 23514/ck_detalle_saldo_max_monto, got %/%', v_sqlstate, v_constraint;
        END IF;
        v_passed := v_passed + 1;
    END;

    RAISE NOTICE '03_pruebas_negativas.sql PASSED (% negative probes & diagnostic checks verified).', v_passed;
END $$;

ROLLBACK;
