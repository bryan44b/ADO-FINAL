-- =====================================================================
-- BD ADO | Datos de ejemplo: CORRIDA_CONDUCTOR
-- BD ADO | Tabla: corrida_conductor  (15 de 30)
-- Depende de: corrida.sql, conductor.sql, empleado.sql, tramo.sql, terminal.sql, ciudad.sql.
--
-- Cómo se llena (bloque DO, una corrida a la vez, en orden de salida):
--   1. Duración de la corrida = min_llegada del último tramo de su ruta (tramo.sql).
--   2. Titular: un conductor libre a la hora de salida, buscado en este orden:
--        a) con base (empleado.terminal_id) en la terminal de origen de la ruta;
--        b) con base en otra terminal de la misma ciudad;
--        c) con base en el mismo estado;
--        d) cualquier conductor libre.
--      Entre los candidatos se elige el que lleva más tiempo libre (reparte la carga) y,
--      a igualdad, el de menor empleado_id.
--   3. Relevo: si la corrida dura más de 5 horas (NOM-087-SCT-2: máximo 5 h de manejo continuo)
--      se asigna un segundo conductor con rol 'relevo', con las mismas reglas.
--   4. Un conductor "libre" cumple:
--        - estado_actual <> 'inactivo' y licencia vigente el día de la salida;
--        - no tiene otra corrida que se encime: después de cada corrida queda ocupado
--          la duración del viaje de regreso a su base más 8 h de descanso
--          (libre desde = llegada + duración + 8 h).
--   * No se asignan conductores a las corridas 'cancelada'.
--   * Si no hay ningún conductor libre la corrida se queda sin ese conductor y se cuenta en el aviso final.
--   Al terminar se actualiza conductor.estado_actual al corte 2026-12-14 18:00:00 (sin tocar 'inactivo'):
--     - 'en_ruta'  si tiene una corrida 'abordando' o 'en_ruta';
--     - 'asignado' si tiene una corrida 'programada' que sale en las 24 h siguientes al corte.
-- Si el script se ejecuta dos veces no duplica filas (omite las corridas que ya tienen titular).
-- Para repetir la carga:  TRUNCATE corrida_conductor;
-- Sugerencia de rendimiento (opcional): CREATE INDEX IF NOT EXISTS ix_corrida_salida ON corrida (fecha_hora_salida);
-- =====================================================================

SET client_encoding = 'UTF8';

DO $$
DECLARE
    -- Reglas ajustables
    c_max_manejo   CONSTANT INTEGER  := 300;                    -- minutos sin relevo
    c_descanso     CONSTANT INTERVAL := INTERVAL '8 hours';     -- descanso entre corridas

    -- Conductores activos ordenados por estado, ciudad, terminal y empleado_id: así los de una
    -- terminal, una ciudad o un estado quedan juntos y se recorren por rango [ini, fin].
    a_ids          INTEGER[];
    ini_term       INTEGER[];  fin_term  INTEGER[];
    ini_ciu        INTEGER[];  fin_ciu   INTEGER[];
    ini_edo        INTEGER[];  fin_edo   INTEGER[];
    v_libre_desde  TIMESTAMP[];          -- por empleado_id: hora desde la que está libre
    v_vence        DATE[];               -- por empleado_id: vencimiento de la licencia

    r              RECORD;
    v_lo           INTEGER;
    v_hi           INTEGER;
    v_id           INTEGER;
    v_cond         INTEGER;
    v_mejor        TIMESTAMP;
    v_libre        TIMESTAMP;
    v_rol          TEXT;
    v_titulares    INTEGER := 0;
    v_relevos      INTEGER := 0;
    v_fuera_base   INTEGER := 0;
    v_sin_cond     INTEGER := 0;
BEGIN
    CREATE TEMP TABLE tmp_cond ON COMMIT DROP AS
    SELECT row_number() OVER (ORDER BY ci.estado_id, t.ciudad_id, e.terminal_id, c.empleado_id)::INTEGER AS pos,
           c.empleado_id, e.terminal_id, t.ciudad_id, ci.estado_id, c.vencimiento_licencia
    FROM conductor c
    JOIN empleado e  ON e.empleado_id = c.empleado_id
    JOIN terminal t  ON t.terminal_id = e.terminal_id
    JOIN ciudad ci   ON ci.ciudad_id  = t.ciudad_id
    WHERE c.estado_actual <> 'inactivo';

    SELECT array_agg(empleado_id ORDER BY pos) INTO a_ids FROM tmp_cond;
    IF a_ids IS NULL THEN
        RAISE NOTICE 'No hay conductores activos: carga primero conductor.sql';
        RETURN;
    END IF;

    FOR r IN SELECT empleado_id, vencimiento_licencia FROM tmp_cond LOOP
        v_libre_desde[r.empleado_id] := TIMESTAMP '1900-01-01';
        v_vence[r.empleado_id]       := r.vencimiento_licencia;
    END LOOP;
    FOR r IN SELECT terminal_id AS k, MIN(pos) AS lo, MAX(pos) AS hi FROM tmp_cond GROUP BY terminal_id LOOP
        ini_term[r.k] := r.lo;  fin_term[r.k] := r.hi;
    END LOOP;
    FOR r IN SELECT ciudad_id AS k, MIN(pos) AS lo, MAX(pos) AS hi FROM tmp_cond GROUP BY ciudad_id LOOP
        ini_ciu[r.k] := r.lo;   fin_ciu[r.k] := r.hi;
    END LOOP;
    FOR r IN SELECT estado_id AS k, MIN(pos) AS lo, MAX(pos) AS hi FROM tmp_cond GROUP BY estado_id LOOP
        ini_edo[r.k] := r.lo;   fin_edo[r.k] := r.hi;
    END LOOP;

    -- Si ya había asignaciones (segunda corrida del script), se respetan
    FOR r IN
        SELECT cc.empleado_id,
               MAX(co.fecha_hora_salida + 2 * make_interval(mins => d.dur) + c_descanso) AS libre
        FROM corrida_conductor cc
        JOIN corrida co ON co.corrida_id = cc.corrida_id
        JOIN (SELECT ruta_id, MAX(min_llegada) AS dur FROM tramo GROUP BY ruta_id) d ON d.ruta_id = co.ruta_id
        GROUP BY cc.empleado_id
    LOOP
        IF v_libre_desde[r.empleado_id] IS NOT NULL THEN
            v_libre_desde[r.empleado_id] := r.libre;
        END IF;
    END LOOP;

    FOR r IN
        SELECT co.corrida_id,
               co.fecha_hora_salida              AS salida,
               d.dur,
               t1.terminal_origen_id             AS origen,
               te.ciudad_id,
               ci.estado_id
        FROM corrida co
        JOIN (SELECT ruta_id, MAX(min_llegada) AS dur FROM tramo GROUP BY ruta_id) d ON d.ruta_id = co.ruta_id
        JOIN tramo t1    ON t1.ruta_id = co.ruta_id AND t1.secuencia = 1
        JOIN terminal te ON te.terminal_id = t1.terminal_origen_id
        JOIN ciudad ci   ON ci.ciudad_id = te.ciudad_id
        WHERE co.estado <> 'cancelada'
          AND NOT EXISTS (SELECT 1 FROM corrida_conductor x WHERE x.corrida_id = co.corrida_id AND x.rol = 'titular')
        ORDER BY co.fecha_hora_salida, co.corrida_id
    LOOP
        v_libre := r.salida + 2 * make_interval(mins => r.dur) + c_descanso;

        FOREACH v_rol IN ARRAY CASE WHEN r.dur > c_max_manejo THEN ARRAY['titular', 'relevo'] ELSE ARRAY['titular'] END
        LOOP
            v_cond := NULL;

            -- Nivel 1: misma terminal; 2: misma ciudad; 3: mismo estado; 4: cualquiera
            FOR nivel IN 1..4 LOOP
                CASE nivel
                    WHEN 1 THEN v_lo := ini_term[r.origen];   v_hi := fin_term[r.origen];
                    WHEN 2 THEN v_lo := ini_ciu[r.ciudad_id]; v_hi := fin_ciu[r.ciudad_id];
                    WHEN 3 THEN v_lo := ini_edo[r.estado_id]; v_hi := fin_edo[r.estado_id];
                    ELSE        v_lo := 1;                    v_hi := array_length(a_ids, 1);
                END CASE;
                CONTINUE WHEN v_lo IS NULL;

                v_mejor := NULL;
                FOR i IN v_lo..v_hi LOOP
                    v_id := a_ids[i];
                    IF v_libre_desde[v_id] <= r.salida
                       AND v_vence[v_id] >= r.salida::date
                       AND (v_mejor IS NULL OR v_libre_desde[v_id] < v_mejor
                            OR (v_libre_desde[v_id] = v_mejor AND v_id < v_cond)) THEN
                        v_cond  := v_id;
                        v_mejor := v_libre_desde[v_id];
                    END IF;
                END LOOP;

                IF v_cond IS NOT NULL THEN
                    IF nivel > 1 THEN
                        v_fuera_base := v_fuera_base + 1;
                    END IF;
                    EXIT;
                END IF;
            END LOOP;

            IF v_cond IS NULL THEN
                v_sin_cond := v_sin_cond + 1;
                CONTINUE;
            END IF;

            INSERT INTO corrida_conductor (corrida_id, empleado_id, rol) VALUES (r.corrida_id, v_cond, v_rol);
            v_libre_desde[v_cond] := v_libre;

            IF v_rol = 'titular' THEN
                v_titulares := v_titulares + 1;
            ELSE
                v_relevos := v_relevos + 1;
            END IF;
        END LOOP;
    END LOOP;

    -- Estado de cada conductor al corte 2026-12-14 18:00:00
    UPDATE conductor c
    SET estado_actual = 'en_ruta'
    WHERE c.estado_actual <> 'inactivo'
      AND EXISTS (SELECT 1 FROM corrida_conductor cc JOIN corrida co ON co.corrida_id = cc.corrida_id
                  WHERE cc.empleado_id = c.empleado_id AND co.estado IN ('abordando', 'en_ruta'));

    UPDATE conductor c
    SET estado_actual = 'asignado'
    WHERE c.estado_actual NOT IN ('inactivo', 'en_ruta')
      AND EXISTS (SELECT 1 FROM corrida_conductor cc JOIN corrida co ON co.corrida_id = cc.corrida_id
                  WHERE cc.empleado_id = c.empleado_id AND co.estado = 'programada'
                    AND co.fecha_hora_salida >= TIMESTAMP '2026-12-14 18:00:00'
                    AND co.fecha_hora_salida <  TIMESTAMP '2026-12-15 18:00:00');

    RAISE NOTICE 'Titulares asignados: %, relevos asignados: %', v_titulares, v_relevos;
    RAISE NOTICE 'Asignaciones con conductor de otra terminal: %', v_fuera_base;
    RAISE NOTICE 'Lugares sin conductor libre: % (revisar si hay suficientes conductores para las corridas)', v_sin_cond;
END
$$;


-- Verificación
SELECT rol, COUNT(*) FROM corrida_conductor GROUP BY rol ORDER BY rol;
-- Corridas no canceladas sin titular (esperado: 0)
SELECT COUNT(*) AS corridas_sin_titular
FROM corrida co
WHERE co.estado <> 'cancelada'
  AND NOT EXISTS (SELECT 1 FROM corrida_conductor cc WHERE cc.corrida_id = co.corrida_id AND cc.rol = 'titular');
-- Un conductor no debe tener dos corridas que se encimen (debe dar 0)
WITH v AS (
    SELECT cc.empleado_id, co.corrida_id, co.fecha_hora_salida AS sale,
           co.fecha_hora_salida + make_interval(mins => d.dur) AS llega
    FROM corrida_conductor cc
    JOIN corrida co ON co.corrida_id = cc.corrida_id
    JOIN (SELECT ruta_id, MAX(min_llegada) AS dur FROM tramo GROUP BY ruta_id) d ON d.ruta_id = co.ruta_id)
SELECT COUNT(*) AS corridas_encimadas
FROM v a JOIN v b ON b.empleado_id = a.empleado_id AND b.corrida_id > a.corrida_id
WHERE a.sale < b.llega AND b.sale < a.llega;
-- Estado de los conductores al corte
SELECT estado_actual, COUNT(*) FROM conductor GROUP BY estado_actual ORDER BY estado_actual;
