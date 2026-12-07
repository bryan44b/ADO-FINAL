-- Inserta 1,000,000 de registros en la tabla marca.
-- La tabla define marca_id como identity, nombre como UNIQUE y clase_servicio como NOT NULL.
-- Por ello se omite marca_id, se generan nombres únicos y se asigna una clase válida en cada fila.
-- Ejecutar después de crear las tablas con 00_ado_database.sql.

INSERT INTO marca (nombre, clase_servicio)
SELECT
    'Marca ' || LPAD(generador::TEXT, 7, '0'),
    CASE (generador % 5)
        WHEN 0 THEN 'Economico'
        WHEN 1 THEN 'Primera'
        WHEN 2 THEN 'Ejecutivo'
        WHEN 3 THEN 'Lujo'
        ELSE 'Estándar'
    END
FROM GENERATE_SERIES(1, 1000000) AS generador;
