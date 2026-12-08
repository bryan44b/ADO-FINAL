-- =====================================================================
-- BD ADO | Datos de ejemplo: DETALLE_CARRITO (aprox. 850 pasajeros en los 500 carritos)
-- Módulo 6: Venta (2 de 6)
-- Depende de: carrito_reservacion.sql, tarifa.sql, tipo_tarifa.sql, categoria_pasajero,
--             y para elegir tarifas "vendibles": tramo, corrida y autobus.
--
-- Reglas usadas (determinísticas, sin random):
--   * Pasajeros por carrito: id%10 = 6,7 -> 2; 8 -> 3; 9 -> 4; el resto -> 1.
--   * Todos los pasajeros de un carrito viajan en el mismo tramo y con el mismo tipo de tarifa.
--   * La tarifa se elige entre las que sí se pueden vender (existe una corrida de esa marca
--     que recorre origen -> destino en orden). Así detalle_disponibilidad.sql siempre encuentra asiento.
--   * tipo_tarifa según el canal:
--       taquilla  -> 1 Regular 55 %, 4 Anticipada Taquilla 25 %, 5 Con Tiempo 12 %, 6 Promocional 8 %
--       web / app -> 1 Regular 40 %, 2 Anticipada 50 % 18 %, 3 Anticipada 30 % 22 %, 5 12 %, 6 8 %
--   * categoria_id: el primer pasajero es "adulto" en ~85 % de los carritos; los demás, en ~62 %.
--     "adulto" se busca por nombre (ILIKE 'adulto%'); si no existe, se usa la categoría sin descuento.
--     Las demás categorías se reparten en ciclo. El primer pasajero nunca es una categoría que no ocupa asiento.
--   * precio = precio_base * (1 - desc. tipo_tarifa/100) * (1 - desc. categoría/100), redondeado a 2 decimales.
--     (Se asume que los descuentos se acumulan; si no es así, cambia solo la expresión de precio.)
--   * seguro: ~20 % de los pasajeros.
--   * estado: 'pagado' si el carrito está pagado; 'pendiente' si está expirado o pendiente.
--   * Cambios de boleto: los carritos 105, 135, 165 ... 495 (id>100, id%30=15) llevan 2 renglones del
--     mismo pasajero: el primero 'cambiado' (boleto original) y el segundo 'pagado' (boleto que lo
--     reemplaza, mismo tramo y mismo precio). El total del carrito no cuenta el renglón 'cambiado'.
--   * Al final se actualiza carrito_reservacion.total con la suma de precios (sin los 'cambiado').
-- Si el script se ejecuta dos veces, falla por llave primaria (no duplica datos).
-- Para repetir la carga:  TRUNCATE detalle_carrito RESTART IDENTITY CASCADE;
--     (y volver a poner total = 0 en los carritos si no se recarga carrito_reservacion)
-- =====================================================================

SET client_encoding = 'UTF8';

BEGIN;

-- Tarifas que sí se pueden vender: existe al menos una corrida (no cancelada) de esa marca
-- en una ruta que pasa por el origen y luego por el destino.
CREATE TEMP TABLE tmp_tarifa_vendible ON COMMIT DROP AS
SELECT ROW_NUMBER() OVER (ORDER BY t.tarifa_id) AS idx,
       t.tarifa_id
FROM tarifa t
WHERE t.vigencia_inicio <= DATE '2026-01-02'
  AND t.vigencia_fin    >= DATE '2026-12-07'
  AND EXISTS (
        SELECT 1
        FROM tramo t1                                  -- tramo donde sube (sale del origen)
        JOIN tramo t2   ON t2.ruta_id = t1.ruta_id AND t2.secuencia >= t1.secuencia   -- tramo donde baja
        JOIN corrida co ON co.ruta_id = t1.ruta_id AND co.estado <> 'cancelada'
        JOIN autobus au ON au.autobus_id = co.autobus_id AND au.marca_id = t.marca_id
        WHERE t1.terminal_origen_id  = t.terminal_origen_id
          AND t2.terminal_destino_id = t.terminal_destino_id
  );

INSERT INTO detalle_carrito
    (detalle_id, reservacion_id, tarifa_id, tipo_tarifa_id, categoria_id,
     nombre_pasajero, apellidos_pasajero, precio, seguro, estado)
WITH param AS (
    SELECT (SELECT COUNT(*) FROM tmp_tarifa_vendible) AS n_tar,
           COALESCE(
               (SELECT categoria_id FROM categoria_pasajero WHERE nombre ILIKE 'adulto%' ORDER BY categoria_id LIMIT 1),
               (SELECT MIN(categoria_id) FROM categoria_pasajero WHERE porcentaje_descuento = 0),
               (SELECT MIN(categoria_id) FROM categoria_pasajero)
           ) AS cat_adulto
),
otras_a AS (   -- categorías distintas de adulto que ocupan asiento
    SELECT ROW_NUMBER() OVER (ORDER BY cp.categoria_id) AS rn, cp.categoria_id
    FROM categoria_pasajero cp, param pr
    WHERE cp.categoria_id <> pr.cat_adulto AND cp.ocupa_asiento
),
otras_t AS (   -- todas las categorías distintas de adulto
    SELECT ROW_NUMBER() OVER (ORDER BY cp.categoria_id) AS rn, cp.categoria_id
    FROM categoria_pasajero cp, param pr
    WHERE cp.categoria_id <> pr.cat_adulto
),
nom AS (
    SELECT ARRAY['María','José','Juan','Ana','Luis','Carmen','Carlos','Laura','Miguel','Patricia',
                 'Jorge','Rosa','Francisco','Elena','Pedro','Lucía','Alejandro','Daniela','Ricardo','Gabriela',
                 'Fernando','Paola','Eduardo','Claudia','Diego','Valeria','Héctor','Karla','Arturo','Sofía',
                 'Raúl','Mariana','Javier','Andrea','Sergio','Verónica','Manuel','Fernanda','Óscar','Isabel']::text[] AS nombres,
           ARRAY['García','Hernández','López','Martínez','González','Pérez','Rodríguez','Sánchez','Ramírez','Cruz',
                 'Flores','Gómez','Morales','Vázquez','Reyes','Jiménez','Torres','Díaz','Gutiérrez','Ruiz',
                 'Mendoza','Aguilar','Ortiz','Castillo','Romero','Álvarez','Méndez','Rojas','Silva','Herrera',
                 'Medina','Castro','Vargas','Guerrero','Ramos','Navarro']::text[] AS apellidos
),
cart AS (
    SELECT cr.reservacion_id AS rid,
           cr.estado         AS estado_carrito,
           ((cr.reservacion_id * 37 + 11) % 100) AS h,
           cr.canal_venta,
           (cr.reservacion_id > 100 AND cr.reservacion_id < 497 AND cr.reservacion_id % 30 = 15) AS es_cambio,
           CASE cr.reservacion_id % 10 WHEN 6 THEN 2 WHEN 7 THEN 2 WHEN 8 THEN 3 WHEN 9 THEN 4 ELSE 1 END AS n_pas
    FROM carrito_reservacion cr
),
cart_tipo AS (
    SELECT c.*,
           CASE WHEN c.canal_venta = 'taquilla' THEN
                    CASE WHEN c.h < 55 THEN 1 WHEN c.h < 80 THEN 4 WHEN c.h < 92 THEN 5 ELSE 6 END
                ELSE
                    CASE WHEN c.h < 40 THEN 1 WHEN c.h < 58 THEN 2 WHEN c.h < 80 THEN 3 WHEN c.h < 92 THEN 5 ELSE 6 END
           END AS tipo_id
    FROM cart c
),
lineas AS (    -- un renglón por pasajero (2 renglones en los carritos de cambio)
    SELECT ct.*,
           s.j,
           CASE WHEN ct.es_cambio THEN 1 ELSE s.j END AS p
    FROM cart_tipo ct
    CROSS JOIN LATERAL generate_series(1, CASE WHEN ct.es_cambio THEN 2 ELSE ct.n_pas END) AS s(j)
),
numeradas AS (
    SELECT l.*,
           ROW_NUMBER() OVER (ORDER BY l.rid, l.j) AS detalle_id,
           ((l.rid * 13 + l.p * 17) % 100)         AS h2
    FROM lineas l
),
con_cat AS (
    SELECT n.*,
           CASE
               WHEN n.h2 < (CASE WHEN n.p = 1 THEN 85 ELSE 62 END) THEN pr.cat_adulto
               ELSE COALESCE(
                        CASE WHEN n.p = 1
                             THEN (SELECT oa.categoria_id FROM otras_a oa
                                   WHERE oa.rn = (n.h2 % NULLIF((SELECT COUNT(*) FROM otras_a), 0)) + 1)
                             ELSE (SELECT ot.categoria_id FROM otras_t ot
                                   WHERE ot.rn = (n.h2 % NULLIF((SELECT COUNT(*) FROM otras_t), 0)) + 1)
                        END,
                        pr.cat_adulto)
           END AS categoria_id
    FROM numeradas n
    CROSS JOIN param pr
)
SELECT  cc.detalle_id,
        cc.rid,
        t.tarifa_id,
        tt.tipo_tarifa_id,
        cp.categoria_id,
        nm.nombres[(cc.rid * 7 + cc.p * 13) % CARDINALITY(nm.nombres) + 1],
        nm.apellidos[(cc.rid * 11 + cc.p * 5) % CARDINALITY(nm.apellidos) + 1] || ' ' ||
        nm.apellidos[(cc.rid * 3 + cc.p * 19 + 7) % CARDINALITY(nm.apellidos) + 1],
        ROUND(t.precio_base * (1 - tt.porcentaje_descuento / 100.0) * (1 - cp.porcentaje_descuento / 100.0), 2),
        ((cc.rid * 7 + cc.p * 3) % 5 = 0),
        CASE
            WHEN cc.es_cambio AND cc.j = 1          THEN 'cambiado'
            WHEN cc.estado_carrito = 'pagado'       THEN 'pagado'
            ELSE 'pendiente'
        END
FROM con_cat cc
CROSS JOIN param pr
CROSS JOIN nom nm
JOIN tmp_tarifa_vendible tv ON tv.idx = ((cc.rid * 7919 + 13) % pr.n_tar) + 1
JOIN tarifa t               ON t.tarifa_id = tv.tarifa_id
JOIN tipo_tarifa tt         ON tt.tipo_tarifa_id = cc.tipo_id
JOIN categoria_pasajero cp  ON cp.categoria_id = cc.categoria_id
ORDER BY cc.detalle_id;

-- Ajusta el contador de IDENTITY para los siguientes registros
SELECT setval(pg_get_serial_sequence('detalle_carrito', 'detalle_id'),
              (SELECT MAX(detalle_id) FROM detalle_carrito));

-- El total del carrito es la suma de los precios de sus pasajeros (el boleto 'cambiado' ya no cuenta)
UPDATE carrito_reservacion cr
SET total = s.suma
FROM (
    SELECT reservacion_id, SUM(precio) AS suma
    FROM detalle_carrito
    WHERE estado <> 'cambiado'
    GROUP BY reservacion_id
) s
WHERE s.reservacion_id = cr.reservacion_id;

COMMIT;

-- Verificación
SELECT COUNT(*) AS total_detalles FROM detalle_carrito;
SELECT COUNT(DISTINCT reservacion_id) AS carritos_con_detalle FROM detalle_carrito;      -- 500 (si no, faltan tarifas vendibles o categorías)
SELECT estado, COUNT(*) FROM detalle_carrito GROUP BY estado ORDER BY estado;
SELECT tipo_tarifa_id, COUNT(*) FROM detalle_carrito GROUP BY tipo_tarifa_id ORDER BY 1;
SELECT categoria_id, COUNT(*) FROM detalle_carrito GROUP BY categoria_id ORDER BY 1;
-- El total del carrito debe coincidir con la suma de sus detalles (debe dar 0)
SELECT COUNT(*) AS totales_que_no_cuadran
FROM carrito_reservacion cr
WHERE cr.total <> COALESCE((SELECT SUM(d.precio) FROM detalle_carrito d
                            WHERE d.reservacion_id = cr.reservacion_id AND d.estado <> 'cambiado'), 0);
SELECT * FROM detalle_carrito ORDER BY detalle_id LIMIT 10;
