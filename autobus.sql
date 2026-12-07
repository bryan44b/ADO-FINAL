-- Inserta exactamente 1,000,000 de autobuses.
-- Requiere que la tabla marca ya tenga al menos un registro.
-- Los marca_id se toman de marca para cumplir la llave foránea.
-- autobus_id se genera automáticamente.

DO $$
DECLARE
    total_marcas BIGINT;
BEGIN
    SELECT COUNT(*) INTO total_marcas FROM marca;

    IF total_marcas = 0 THEN
        RAISE EXCEPTION 'La tabla marca debe tener al menos un registro antes de insertar autobuses.';
    END IF;

    INSERT INTO autobus (marca_id, matricula, modelo, numero_asientos, estado_autobus)
    SELECT
        marcas.marca_id,
        'ADO' || LPAD(g.n::TEXT, 7, '0'),
        'Modelo ' || LPAD(g.n::TEXT, 7, '0'),
        (40 + (g.n % 11))::SMALLINT,
        CASE (g.n % 3)
            WHEN 0 THEN 'activo'
            WHEN 1 THEN 'mantenimiento'
            ELSE 'fuera_servicio'
        END
    FROM GENERATE_SERIES(1, 1000000) AS g(n)
    JOIN (
        SELECT marca_id, ROW_NUMBER() OVER (ORDER BY marca_id) AS rn
        FROM marca
    ) AS marcas
      ON marcas.rn = ((g.n - 1) % total_marcas) + 1;
END;
$$;
