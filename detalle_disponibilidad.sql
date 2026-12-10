-- =====================================================================
-- BD ADO | Datos de ejemplo: DETALLE_DISPONIBILIDAD
-- Módulo 6: Venta (3 de 6)
-- Depende de: detalle_carrito.sql, carrito_reservacion.sql, tarifa.sql, categoria_pasajero,
--             y del módulo de rutas: tramo, corrida, autobus, asiento, disponibilidad.
--
-- Cómo se llena (bloque DO, un pasajero a la vez, en orden de detalle_id):
--   1. Del detalle toma la tarifa (origen, destino, marca) y busca una corrida de esa marca cuya ruta
--      pase por el origen y luego por el destino, que salga entre 1 hora y 90 días después de crear
--      el carrito (1 día mínimo en los carritos de cambio). Reparte las corridas en orden de salida.
--   2. Los pasajeros de un mismo carrito prefieren la misma corrida.
--   3. Busca un asiento cuyos tramos (del que sale del origen al que llega al destino) estén todos
--      'libre' y respeta cupo_por_corrida de la categoría. Inserta una fila por tramo.
--   4. Marca esos tramos en disponibilidad: 'vendido' si el carrito está pagado, o 'bloqueado'
--      (con bloqueo_expira = expira_en del carrito) si está pendiente.
--   5. Cambios de boleto: el renglón 'cambiado' y su reemplazo usan corridas distintas; al colocar el
--      reemplazo se libera el asiento del boleto original.
--   * No se llenan: carritos 'expirado' (los asientos se liberan) ni categorías con ocupa_asiento = FALSE
--     (p. ej. bebé en brazos: no ocupa asiento).
--   * Se asume que disponibilidad tiene un registro por (asiento, tramo) para cada tramo de la ruta
--     de la corrida.
-- Si el script se ejecuta dos veces no duplica filas (omite los detalles que ya tienen asiento).
-- Para repetir la carga:  TRUNCATE detalle_disponibilidad;
--                         UPDATE disponibilidad SET estado = 'libre', bloqueo_expira = NULL WHERE estado <> 'libre';
-- Sugerencia de rendimiento (opcional): CREATE INDEX IF NOT EXISTS ix_corrida_ruta_salida ON corrida (ruta_id, fecha_hora_salida);
-- =====================================================================

SET client_encoding = 'UTF8';

DO $$
DECLARE
    r              RECORD;
    c              RECORD;
    v_off          INTEGER;
    v_offset       INTEGER;
    v_min_adv      INTERVAL;
    v_pref         INTEGER;
    v_prev_res     INTEGER := -1;
    v_cambio_corr  INTEGER;
    v_cambio_disp  INTEGER[];
    v_ntramos      INTEGER;
    v_asiento      INTEGER;
    v_usados       INTEGER;
    v_ok           BOOLEAN;
    v_total_ok     INTEGER := 0;
    v_total_fail   INTEGER := 0;
BEGIN
    FOR r IN
        SELECT dc.detalle_id,
               dc.reservacion_id,
               dc.categoria_id,
               dc.estado          AS estado_detalle,
               cr.fecha_creacion,
               cr.estado          AS estado_carrito,
               cr.expira_en,
               t.terminal_origen_id,
               t.terminal_destino_id,
               t.marca_id,
               cp.cupo_por_corrida
        FROM detalle_carrito dc
        JOIN carrito_reservacion cr ON cr.reservacion_id = dc.reservacion_id
        JOIN tarifa t               ON t.tarifa_id = dc.tarifa_id
        JOIN categoria_pasajero cp  ON cp.categoria_id = dc.categoria_id
        WHERE cr.estado IN ('pagado', 'pendiente')
          AND cp.ocupa_asiento
          AND NOT EXISTS (SELECT 1 FROM detalle_disponibilidad x WHERE x.detalle_id = dc.detalle_id)
        ORDER BY dc.detalle_id
    LOOP
        -- Al cambiar de carrito se reinician las preferencias
        IF r.reservacion_id <> v_prev_res THEN
            v_prev_res    := r.reservacion_id;
            v_pref        := NULL;
            v_cambio_corr := NULL;
            v_cambio_disp := NULL;
        END IF;

        v_min_adv := CASE WHEN r.estado_detalle = 'cambiado' OR v_cambio_corr IS NOT NULL
                          THEN INTERVAL '1 day' ELSE INTERVAL '1 hour' END;
        v_offset  := CASE WHEN v_pref IS NULL THEN r.detalle_id % 5 ELSE 0 END;
        v_ok      := FALSE;

        FOR pass IN 1..2 LOOP
            IF pass = 2 AND v_offset = 0 THEN
                EXIT;   -- la segunda pasada solo sirve si la primera saltó corridas
            END IF;
            v_off := CASE WHEN pass = 1 THEN v_offset ELSE 0 END;

            FOR c IN
                SELECT co.corrida_id,
                       co.ruta_id,
                       t1.secuencia AS so,          -- primer tramo del viaje (sale del origen)
                       t2.secuencia AS sd           -- último tramo del viaje (llega al destino)
                FROM tramo t1
                JOIN tramo t2   ON t2.ruta_id = t1.ruta_id AND t2.secuencia >= t1.secuencia
                JOIN corrida co ON co.ruta_id = t1.ruta_id
                JOIN autobus au ON au.autobus_id = co.autobus_id
                WHERE t1.terminal_origen_id  = r.terminal_origen_id
                  AND t2.terminal_destino_id = r.terminal_destino_id
                  AND au.marca_id    = r.marca_id
                  AND co.estado     <> 'cancelada'
                  AND co.fecha_hora_salida BETWEEN r.fecha_creacion + v_min_adv
                                               AND r.fecha_creacion + INTERVAL '90 days'
                  AND (v_cambio_corr IS NULL OR co.corrida_id <> v_cambio_corr)
                ORDER BY (co.corrida_id IS DISTINCT FROM v_pref), co.fecha_hora_salida, co.corrida_id
                OFFSET v_off LIMIT 60
            LOOP
                -- Cupo de la categoría en esa corrida
                IF r.cupo_por_corrida IS NOT NULL THEN
                    SELECT COUNT(DISTINCT dd.detalle_id) INTO v_usados
                    FROM detalle_disponibilidad dd
                    JOIN detalle_carrito x ON x.detalle_id = dd.detalle_id
                    JOIN disponibilidad d  ON d.disponibilidad_id = dd.disponibilidad_id
                    JOIN asiento a         ON a.asiento_id = d.asiento_id
                    WHERE a.corrida_id = c.corrida_id
                      AND x.categoria_id = r.categoria_id
                      AND x.estado IN ('pendiente', 'pagado');
                    CONTINUE WHEN v_usados >= r.cupo_por_corrida;
                END IF;

                -- Número de tramos que cubre el viaje
                SELECT COUNT(*) INTO v_ntramos
                FROM tramo
                WHERE ruta_id = c.ruta_id AND secuencia BETWEEN c.so AND c.sd;

                -- Primer asiento con todos los tramos libres
                v_asiento := NULL;
                SELECT a.asiento_id INTO v_asiento
                FROM asiento a
                JOIN disponibilidad d ON d.asiento_id = a.asiento_id
                JOIN tramo tr         ON tr.tramo_id = d.tramo_id
                WHERE a.corrida_id = c.corrida_id
                  AND tr.ruta_id = c.ruta_id
                  AND tr.secuencia BETWEEN c.so AND c.sd
                GROUP BY a.asiento_id
                HAVING COUNT(*) = v_ntramos AND bool_and(d.estado = 'libre')
                ORDER BY a.asiento_id
                LIMIT 1;

                CONTINUE WHEN v_asiento IS NULL;

                -- Liga al pasajero con cada tramo del asiento
                INSERT INTO detalle_disponibilidad (detalle_id, disponibilidad_id)
                SELECT r.detalle_id, d.disponibilidad_id
                FROM disponibilidad d
                JOIN tramo tr ON tr.tramo_id = d.tramo_id
                WHERE d.asiento_id = v_asiento
                  AND tr.ruta_id = c.ruta_id
                  AND tr.secuencia BETWEEN c.so AND c.sd;

                -- Ocupa los tramos: vendido (pagado) o bloqueado mientras se paga (pendiente)
                UPDATE disponibilidad d
                SET estado         = CASE WHEN r.estado_carrito = 'pagado' THEN 'vendido' ELSE 'bloqueado' END,
                    bloqueo_expira = CASE WHEN r.estado_carrito = 'pagado' THEN NULL ELSE r.expira_en END
                FROM tramo tr
                WHERE tr.tramo_id = d.tramo_id
                  AND d.asiento_id = v_asiento
                  AND tr.ruta_id = c.ruta_id
                  AND tr.secuencia BETWEEN c.so AND c.sd;

                -- Manejo de cambios de boleto
                IF r.estado_detalle = 'cambiado' THEN
                    v_cambio_corr := c.corrida_id;
                    v_cambio_disp := ARRAY(SELECT dd.disponibilidad_id
                                           FROM detalle_disponibilidad dd
                                           WHERE dd.detalle_id = r.detalle_id);
                ELSIF v_cambio_corr IS NOT NULL THEN
                    -- Ya quedó ubicado el boleto de reemplazo: se libera el asiento del boleto original
                    UPDATE disponibilidad
                    SET estado = 'libre', bloqueo_expira = NULL
                    WHERE disponibilidad_id = ANY (v_cambio_disp);
                    v_cambio_corr := NULL;
                    v_cambio_disp := NULL;
                END IF;

                v_pref := c.corrida_id;
                v_ok   := TRUE;
                EXIT;
            END LOOP;

            EXIT WHEN v_ok;
        END LOOP;

        IF v_ok THEN
            v_total_ok := v_total_ok + 1;
        ELSE
            v_total_fail := v_total_fail + 1;
        END IF;
    END LOOP;

    RAISE NOTICE 'Pasajeros con asiento asignado: %', v_total_ok;
    RAISE NOTICE 'Pasajeros sin corrida/asiento disponible: % (revisar que haya corridas en los 90 días siguientes a cada compra)', v_total_fail;
END
$$;

-- Verificación
SELECT COUNT(*) AS filas_detalle_disponibilidad, COUNT(DISTINCT detalle_id) AS pasajeros_con_asiento
FROM detalle_disponibilidad;
-- Pasajeros que deberían tener asiento y no lo tienen (esperado: 0 o muy pocos)
SELECT COUNT(*) AS pasajeros_sin_asiento
FROM detalle_carrito dc
JOIN carrito_reservacion cr ON cr.reservacion_id = dc.reservacion_id
JOIN categoria_pasajero cp  ON cp.categoria_id = dc.categoria_id
WHERE cr.estado IN ('pagado', 'pendiente') AND cp.ocupa_asiento
  AND NOT EXISTS (SELECT 1 FROM detalle_disponibilidad x WHERE x.detalle_id = dc.detalle_id);
-- Estado de los tramos tomados (vendido / bloqueado / libre por cambios)
SELECT d.estado, COUNT(*)
FROM detalle_disponibilidad dd
JOIN disponibilidad d ON d.disponibilidad_id = dd.disponibilidad_id
GROUP BY d.estado ORDER BY d.estado;
-- Un mismo tramo no debe estar ocupado por dos pasajeros activos (debe dar 0)
SELECT COUNT(*) AS tramos_duplicados
FROM (SELECT dd.disponibilidad_id
      FROM detalle_disponibilidad dd
      JOIN detalle_carrito x ON x.detalle_id = dd.detalle_id
      WHERE x.estado IN ('pendiente', 'pagado')
      GROUP BY dd.disponibilidad_id HAVING COUNT(*) > 1) z;
