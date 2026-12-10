-- =====================================================================
-- BD ADO | Datos de ejemplo: DISPONIBILIDAD (uno por asiento y tramo de cada corrida; 3969413 registros)
-- BD ADO | Tabla: disponibilidad  (12 de 30)
-- Estado de cada asiento en cada tramo de la corrida.
-- Depende de: asiento.sql, corrida.sql, tramo.sql.
--
-- Cómo se llena (INSERT ... SELECT, sin random):
--   * Un registro por cada (asiento, tramo) de la ruta de la corrida del asiento: si la ruta tiene
--     N tramos, cada asiento tiene N registros. detalle_disponibilidad.sql lo da por hecho.
--   * Todos se cargan en estado 'libre' y sin bloqueo_expira. detalle_disponibilidad.sql los pasa a
--     'vendido' o 'bloqueado' al ubicar a cada pasajero, y cancelacion.sql los regresa a 'libre'.
--   * disponibilidad_id se asigna en orden de asiento_id y secuencia del tramo.
-- Se genera con una consulta en lugar de escribir los valores porque serían millones de filas.
-- Si el script se ejecuta dos veces no duplica filas (omite los asientos que ya tienen registros).
-- Para repetir la carga:  TRUNCATE disponibilidad RESTART IDENTITY CASCADE;  (borra también detalle_disponibilidad)
-- =====================================================================

SET client_encoding = 'UTF8';

INSERT INTO disponibilidad (asiento_id, tramo_id, estado)
SELECT a.asiento_id, t.tramo_id, 'libre'
FROM asiento a
JOIN corrida co ON co.corrida_id = a.corrida_id
JOIN tramo t    ON t.ruta_id = co.ruta_id
WHERE NOT EXISTS (SELECT 1 FROM disponibilidad d WHERE d.asiento_id = a.asiento_id)
ORDER BY a.asiento_id, t.secuencia;

ANALYZE disponibilidad;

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
SELECT COUNT(*) AS total_disponibilidad FROM disponibilidad;
