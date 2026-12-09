-- =====================================================================
-- BD ADO | Datos de ejemplo: ASIENTO (uno por lugar del autobús en cada corrida; 3618233 registros)
-- BD ADO | Tabla: asiento  (11 de 30)
-- Asientos de cada corrida.
-- Depende de: corrida.sql, autobus.sql.
--
-- Cómo se llena (INSERT ... SELECT, sin random):
--   * Cada corrida tiene exactamente autobus.numero_asientos asientos (los del autobús de la corrida),
--     numerados '1', '2', ... hasta numero_asientos. También las canceladas, que ya tenían asientos
--     a la venta antes de cancelarse.
--   * asiento_id se asigna en orden de corrida_id y número de asiento.
-- Se genera con una consulta en lugar de escribir los valores porque serían millones de filas.
-- Si el script se ejecuta dos veces no duplica filas (omite las corridas que ya tienen asientos).
-- Para repetir la carga:  TRUNCATE asiento RESTART IDENTITY CASCADE;  (borra también disponibilidad)
-- =====================================================================

SET client_encoding = 'UTF8';

INSERT INTO asiento (corrida_id, numero_asiento)
SELECT co.corrida_id, n::text
FROM corrida co
JOIN autobus au ON au.autobus_id = co.autobus_id
CROSS JOIN LATERAL generate_series(1, au.numero_asientos) AS n
WHERE NOT EXISTS (SELECT 1 FROM asiento a WHERE a.corrida_id = co.corrida_id)
ORDER BY co.corrida_id, n;

ANALYZE asiento;

-- Verificación (debe dar 0): corridas cuyo número de asientos no es el de su autobús
SELECT COUNT(*) AS corridas_con_asientos_incorrectos
FROM corrida co
JOIN autobus au ON au.autobus_id = co.autobus_id
LEFT JOIN (SELECT corrida_id, COUNT(*) AS n FROM asiento GROUP BY corrida_id) a ON a.corrida_id = co.corrida_id
WHERE COALESCE(a.n, 0) <> au.numero_asientos;
SELECT COUNT(*) AS total_asientos FROM asiento;
