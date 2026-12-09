-- =====================================================================
-- BD ADO | Datos de ejemplo: ASIENTO (pendiente: aún sin registros)
-- BD ADO | Tabla: asiento  (11 de 30)
-- Asientos de cada corrida.
-- Depende de: corrida.sql, autobus.sql.
--
-- Reglas que deben cumplir los datos para que concuerden con el resto de la base:
--   * Cada corrida tiene exactamente autobus.numero_asientos asientos (los del autobús de la corrida),
--     numerados '1', '2', ... hasta numero_asientos.
--   * numero_asiento no se repite dentro de la misma corrida (uq_asiento_corrida_numero).
-- Si el script se ejecuta dos veces, falla por llave primaria (no duplica datos).
-- Para repetir la carga:  TRUNCATE asiento RESTART IDENTITY CASCADE;  (borra también disponibilidad)
-- =====================================================================

SET client_encoding = 'UTF8';

-- (Aquí van los INSERT INTO asiento (asiento_id, corrida_id, numero_asiento) VALUES ...)

-- Ajusta el contador de IDENTITY para los siguientes registros
SELECT setval(pg_get_serial_sequence('asiento', 'asiento_id'), COALESCE((SELECT MAX(asiento_id) FROM asiento), 0) + 1, false);

-- Verificación (debe dar 0): corridas cuyo número de asientos no es el de su autobús
SELECT COUNT(*) AS corridas_con_asientos_incorrectos
FROM corrida co
JOIN autobus au ON au.autobus_id = co.autobus_id
LEFT JOIN (SELECT corrida_id, COUNT(*) AS n FROM asiento GROUP BY corrida_id) a ON a.corrida_id = co.corrida_id
WHERE COALESCE(a.n, 0) <> au.numero_asientos;
