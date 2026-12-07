-- Inserta exactamente 1,000,000 de relaciones marca-amenidad.
-- Requiere al menos 1,000,000 de combinaciones posibles entre las filas existentes
-- en marca y amenidad. Carga primero marca.sql y amenidad.sql.
-- Las claves foráneas se toman de las tablas existentes; la PK compuesta evita duplicados.

DO $$
DECLARE
    total_marcas     BIGINT;
    total_amenidades BIGINT;
BEGIN
    SELECT COUNT(*) INTO total_marcas FROM marca;
    SELECT COUNT(*) INTO total_amenidades FROM amenidad;

    IF total_marcas * total_amenidades < 1000000 THEN
        RAISE EXCEPTION
            'No hay suficientes combinaciones marca-amenidad: marcas=%, amenidades=%. Se requieren al menos 1,000,000 combinaciones.',
            total_marcas, total_amenidades;
    END IF;

    INSERT INTO marca_amenidad (marca_id, amenidad_id)
    WITH marcas AS (
        SELECT marca_id, ROW_NUMBER() OVER (ORDER BY marca_id) AS rn
        FROM marca
    ),
    amenidades AS (
        SELECT amenidad_id, ROW_NUMBER() OVER (ORDER BY amenidad_id) AS rn
        FROM amenidad
    )
    SELECT m.marca_id, a.amenidad_id
    FROM GENERATE_SERIES(0, 999999) AS g(n)
    JOIN marcas AS m
      ON m.rn = (g.n % total_marcas) + 1
    JOIN amenidades AS a
      ON a.rn = ((g.n / total_marcas) % total_amenidades) + 1;
END;
$$;
