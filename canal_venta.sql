-- =====================================================================
-- BD ADO | Datos de ejemplo: CANAL_VENTA (6 registros)
-- Los IDs van explícitos (1 a 6). Al final se ajusta el contador de IDENTITY.
-- Si el script se ejecuta dos veces, falla por llave primaria (no duplica datos).
-- Para repetir la carga:  TRUNCATE canal_venta RESTART IDENTITY CASCADE;  (borra todo lo que dependa de canal_venta)
-- =====================================================================

SET client_encoding = 'UTF8';

INSERT INTO canal_venta (canal_id, nombre, tipo_canal) VALUES
    (1, 'Sitio web', 'digital'),
    (2, 'App móvil', 'digital'),
    (3, 'Taquilla', 'presencial'),
    (4, 'Kiosco de autoservicio', 'presencial'),
    (5, 'Call center', 'telefonico'),
    (6, 'Agencia de viajes', 'tercero');

SELECT setval(pg_get_serial_sequence('canal_venta', 'canal_id'), (SELECT MAX(canal_id) FROM canal_venta));

-- Verificación
SELECT COUNT(*) AS total_canales FROM canal_venta;   -- 6
SELECT * FROM canal_venta ORDER BY canal_id;
