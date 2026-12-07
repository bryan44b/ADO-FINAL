-- Genera exactamente 1,000,000 de registros en amenidad.
-- La tabla define amenidad_id como identity y nombre como NOT NULL y UNIQUE.
-- Por ello se omite amenidad_id y cada registro recibe un nombre único.
-- Ejecutar después de crear la tabla amenidad con 00_ado_database.sql.

DO $$
DECLARE
    i INTEGER;
BEGIN
    FOR i IN 1..1000000 LOOP
        INSERT INTO amenidad (nombre)
        VALUES ('Amenidad ' || LPAD(i::TEXT, 7, '0'));
    END LOOP;
END;
$$;
