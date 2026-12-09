-- =====================================================================
-- BD ADO | Datos de ejemplo: DISPONIBILIDAD (pendiente: aún sin registros)
-- BD ADO | Tabla: disponibilidad  (12 de 30)
-- Estado de cada asiento en cada tramo de la corrida.
-- Depende de: asiento.sql, corrida.sql, tramo.sql.
--
-- Reglas que deben cumplir los datos para que concuerden con el resto de la base:
--   * Un registro por cada (asiento, tramo) de la ruta de la corrida del asiento: si la ruta tiene
--     N tramos, cada asiento tiene N registros. detalle_disponibilidad.sql lo da por hecho.
--   * Todos se cargan en estado 'libre' y sin bloqueo_expira. detalle_disponibilidad.sql los pasa a
--     'vendido' o 'bloqueado' al ubicar a cada pasajero, y cancelacion.sql los regresa a 'libre'.
-- Si el script se ejecuta dos veces, falla por llave primaria (no duplica datos).
-- Para repetir la carga:  TRUNCATE disponibilidad RESTART IDENTITY CASCADE;  (borra también detalle_disponibilidad)
-- =====================================================================

SET client_encoding = 'UTF8';

-- (Aquí van los INSERT INTO disponibilidad (disponibilidad_id, asiento_id, tramo_id, estado, bloqueo_expira) VALUES ...)

-- Ajusta el contador de IDENTITY para los siguientes registros
SELECT setval(pg_get_serial_sequence('disponibilidad', 'disponibilidad_id'), COALESCE((SELECT MAX(disponibilidad_id) FROM disponibilidad), 0) + 1, false);

-- Verificación (ambas deben dar 0)
-- Tramos que no pertenecen a la ruta de la corrida del asiento
SELECT COUNT(*) AS tramo_de_otra_ruta
FROM disponibilidad d
JOIN asiento a  ON a.asiento_id = d.asiento_id
JOIN corrida co ON co.corrida_id = a.corrida_id
JOIN tramo t    ON t.tramo_id = d.tramo_id
WHERE t.ruta_id <> co.ruta_id;
-- Asientos a los que les falta algún tramo de su ruta
SELECT COUNT(*) AS asientos_incompletos
FROM asiento a
JOIN corrida co ON co.corrida_id = a.corrida_id
JOIN (SELECT ruta_id, COUNT(*) AS n FROM tramo GROUP BY ruta_id) t ON t.ruta_id = co.ruta_id
LEFT JOIN (SELECT asiento_id, COUNT(*) AS n FROM disponibilidad GROUP BY asiento_id) d ON d.asiento_id = a.asiento_id
WHERE COALESCE(d.n, 0) <> t.n;
