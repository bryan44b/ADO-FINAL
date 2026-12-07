-- Inserta 1,000,000 de amenidades en la tabla amenidad.
-- Ejecutar después de crear la tabla con 00_ado_database.sql.
-- Los IDs se generan automáticamente; los nombres son únicos.

INSERT INTO amenidad (nombre)
SELECT 'Amenidad ' || LPAD(generador::TEXT, 7, '0')
FROM GENERATE_SERIES(1, 1000000) AS generador;
