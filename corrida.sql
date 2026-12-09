-- =====================================================================
-- BD ADO | Datos de ejemplo: CORRIDA (pendiente: aún sin registros)
-- BD ADO | Tabla: corrida  (10 de 30)
-- Viaje concreto de una ruta en una fecha y hora.
-- Depende de: autobus.sql, ruta.sql (y tramo.sql para validar).
--
-- Reglas que deben cumplir los datos para que concuerden con el resto de la base:
--   * ruta_id existe en ruta.sql (1 a 5516) y autobus_id en autobus.sql (1 a 8500).
--   * La marca del autobús define qué tarifa se cobra (tarifa.marca_id = autobus.marca_id),
--     así que cada corrida se vende con las tarifas de esa marca.
--   * tipo_corrida: 'directo' si la ruta tiene un solo tramo; 'con_escalas' si tiene más de uno.
--   * estado según la fecha de corte de los datos (2026-12-07 00:00):
--       - salió y ya llegó (salida + duración de la ruta <= corte)  -> 'finalizada' (o 'cancelada');
--       - salió y no ha llegado                                    -> 'en_ruta';
--       - sale en los próximos 30 minutos                          -> 'abordando';
--       - sale después                                             -> 'programada' (o 'cancelada').
--     La duración de la ruta es el min_llegada de su último tramo.
--   * Un autobús no puede tener dos corridas que se encimen, y no debe tener corridas
--     'programada' o 'abordando' si su estado_autobus es 'mantenimiento' o 'fuera_servicio'.
--   * Las ventas (detalle_carrito.sql y detalle_disponibilidad.sql) buscan corridas de enero a
--     diciembre de 2026 y hasta 90 días después de cada compra.
-- Si el script se ejecuta dos veces, falla por llave primaria (no duplica datos).
-- Para repetir la carga:  TRUNCATE corrida RESTART IDENTITY CASCADE;  (borra asiento, disponibilidad y corrida_conductor)
-- =====================================================================

SET client_encoding = 'UTF8';

-- (Aquí van los INSERT INTO corrida (corrida_id, autobus_id, ruta_id, fecha_hora_salida, tipo_corrida, estado) VALUES ...)

-- Ajusta el contador de IDENTITY para los siguientes registros
SELECT setval(pg_get_serial_sequence('corrida', 'corrida_id'), COALESCE((SELECT MAX(corrida_id) FROM corrida), 0) + 1, false);

-- Verificación (todas deben dar 0)
-- tipo_corrida que no corresponde al número de tramos de la ruta
SELECT COUNT(*) AS tipo_incorrecto
FROM corrida co
JOIN (SELECT ruta_id, COUNT(*) AS n FROM tramo GROUP BY ruta_id) t ON t.ruta_id = co.ruta_id
WHERE co.tipo_corrida <> CASE WHEN t.n = 1 THEN 'directo' ELSE 'con_escalas' END;
-- Autobús con dos corridas que se enciman
WITH v AS (
    SELECT co.corrida_id, co.autobus_id, co.fecha_hora_salida AS sale,
           co.fecha_hora_salida + make_interval(mins => d.dur) AS llega
    FROM corrida co
    JOIN (SELECT ruta_id, MAX(min_llegada) AS dur FROM tramo GROUP BY ruta_id) d ON d.ruta_id = co.ruta_id
    WHERE co.estado <> 'cancelada')
SELECT COUNT(*) AS autobus_encimado
FROM v a JOIN v b ON b.autobus_id = a.autobus_id AND b.corrida_id > a.corrida_id
WHERE a.sale < b.llega AND b.sale < a.llega;
-- Corridas por salir con un autobús en mantenimiento o fuera de servicio
SELECT COUNT(*) AS autobus_no_disponible
FROM corrida co JOIN autobus au ON au.autobus_id = co.autobus_id
WHERE co.estado IN ('programada', 'abordando') AND au.estado_autobus <> 'activo';
-- Estado que no corresponde a la fecha de corte
SELECT COUNT(*) AS estado_incongruente
FROM corrida co
JOIN (SELECT ruta_id, MAX(min_llegada) AS dur FROM tramo GROUP BY ruta_id) d ON d.ruta_id = co.ruta_id
WHERE co.estado <> 'cancelada'
  AND co.estado <> CASE
        WHEN co.fecha_hora_salida + make_interval(mins => d.dur) <= TIMESTAMP '2026-12-07 00:00' THEN 'finalizada'
        WHEN co.fecha_hora_salida <= TIMESTAMP '2026-12-07 00:00' THEN 'en_ruta'
        WHEN co.fecha_hora_salida <= TIMESTAMP '2026-12-07 00:30' THEN 'abordando'
        ELSE 'programada' END;
