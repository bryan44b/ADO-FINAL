-- #####################################################################
-- 99_verificacion.sql - Verificacion integral entre tablas (ADO-FINAL)
-- Comprueba las reglas de negocio que cruzan varias tablas y que, por
-- diseno (0 triggers), no se expresan como restricciones nativas.
-- Cada regla debe reportar 0 violaciones; si alguna falla, el script
-- termina con ERROR (con psql -v ON_ERROR_STOP=1 la carga se detiene).
-- Corte operativo: 2026-12-14 18:00:00
-- Uso: psql -v ON_ERROR_STOP=1 -U postgres -d ado_final -f 99_verificacion.sql
-- Solo lectura: unicamente crea una tabla TEMP que desaparece al cerrar la sesion.
-- #####################################################################

DROP TABLE IF EXISTS pg_temp.verificacion_resultado;

CREATE TEMP TABLE verificacion_resultado (
    n            INTEGER PRIMARY KEY,
    regla        TEXT    NOT NULL,
    violaciones  BIGINT  NOT NULL
);

-- Duracion de cada ruta (minuto de llegada del ultimo tramo) y ventana de ocupacion de cada corrida
CREATE TEMP VIEW v_corrida_ventana AS
SELECT co.corrida_id, co.autobus_id, co.ruta_id, co.estado, co.fecha_hora_salida,
       tsrange(co.fecha_hora_salida, co.fecha_hora_salida + d.dur * INTERVAL '1 minute') AS ventana,
       co.fecha_hora_salida + d.dur * INTERVAL '1 minute' AS llegada
FROM corrida co
JOIN (SELECT ruta_id, max(min_llegada) AS dur FROM tramo GROUP BY ruta_id) d USING (ruta_id);

-- Corrida a la que pertenece cada boleto
CREATE TEMP VIEW v_boleto_corrida AS
SELECT DISTINCT b.boleto_id, b.estado AS estado_boleto, co.corrida_id, co.estado AS estado_corrida
FROM boleto b
JOIN detalle_disponibilidad dd USING (detalle_id)
JOIN disponibilidad d USING (disponibilidad_id)
JOIN asiento a USING (asiento_id)
JOIN corrida co ON co.corrida_id = a.corrida_id;

INSERT INTO verificacion_resultado (n, regla, violaciones) VALUES
-- ===================== Operacion y corte =====================
( 1, 'corrida: salida fuera de 2026-12-14..2027-02-28',
   (SELECT count(*) FROM corrida WHERE fecha_hora_salida < DATE '2026-12-14' OR fecha_hora_salida >= DATE '2027-03-01')),
( 2, 'corrida: programada con salida anterior al corte',
   (SELECT count(*) FROM corrida WHERE estado = 'programada' AND fecha_hora_salida <= TIMESTAMP '2026-12-14 18:00:00')),
( 3, 'corrida: finalizada/en_ruta con salida posterior al corte',
   (SELECT count(*) FROM corrida WHERE estado IN ('finalizada', 'en_ruta') AND fecha_hora_salida > TIMESTAMP '2026-12-14 18:00:00')),
( 4, 'corrida: abordando fuera de la ventana de abordaje (corte -30 min .. corte +30 min)',
   (SELECT count(*) FROM corrida WHERE estado = 'abordando'
      AND fecha_hora_salida NOT BETWEEN TIMESTAMP '2026-12-14 17:30:00' AND TIMESTAMP '2026-12-14 18:30:00')),
( 5, 'corrida: finalizada cuya llegada es posterior al corte',
   (SELECT count(*) FROM v_corrida_ventana WHERE estado = 'finalizada' AND llegada > TIMESTAMP '2026-12-14 18:00:00')),
( 6, 'corrida: en_ruta cuya llegada ya ocurrio al corte',
   (SELECT count(*) FROM v_corrida_ventana WHERE estado = 'en_ruta' AND llegada <= TIMESTAMP '2026-12-14 18:00:00')),
( 7, 'autobus: corridas activas traslapadas (duracion segun tramo)',
   (SELECT count(*) FROM v_corrida_ventana a JOIN v_corrida_ventana b
      ON a.autobus_id = b.autobus_id AND a.corrida_id < b.corrida_id
     WHERE a.estado <> 'cancelada' AND b.estado <> 'cancelada' AND a.ventana && b.ventana)),
( 8, 'corrida iniciada/finalizada sin conductor titular',
   (SELECT count(*) FROM corrida co WHERE co.estado IN ('finalizada', 'en_ruta', 'abordando')
      AND NOT EXISTS (SELECT 1 FROM corrida_conductor cc WHERE cc.corrida_id = co.corrida_id AND cc.rol = 'titular'))),
( 9, 'conductor: licencia vencida en la fecha de la corrida',
   (SELECT count(*) FROM corrida_conductor cc JOIN corrida co USING (corrida_id) JOIN conductor d USING (empleado_id)
     WHERE d.vencimiento_licencia < co.fecha_hora_salida::date)),
(10, 'conductor: asignado a corridas activas traslapadas',
   (SELECT count(*) FROM corrida_conductor x JOIN v_corrida_ventana a ON a.corrida_id = x.corrida_id
      JOIN corrida_conductor y ON y.empleado_id = x.empleado_id AND y.corrida_id > x.corrida_id
      JOIN v_corrida_ventana b ON b.corrida_id = y.corrida_id
     WHERE a.estado <> 'cancelada' AND b.estado <> 'cancelada' AND a.ventana && b.ventana)),
(11, 'categoria_pasajero: cupo_por_corrida excedido',
   (SELECT count(*) FROM (
        SELECT a.corrida_id, dc.categoria_id, count(DISTINCT dc.detalle_id) AS n
        FROM detalle_carrito dc JOIN detalle_disponibilidad dd USING (detalle_id)
        JOIN disponibilidad di USING (disponibilidad_id) JOIN asiento a USING (asiento_id)
        WHERE dc.estado IN ('pagado', 'pendiente') GROUP BY 1, 2) q
      JOIN categoria_pasajero cp USING (categoria_id)
     WHERE cp.cupo_por_corrida IS NOT NULL AND q.n > cp.cupo_por_corrida)),
-- ===================== Tarifas =====================
(12, 'tarifa: sub-tramo mas caro que la ruta completa',
   (SELECT count(DISTINCT t.tarifa_id)
      FROM (SELECT ruta_id, min(secuencia) AS mn, max(secuencia) AS mx FROM tramo GROUP BY ruta_id) rr
      JOIN tramo f0 ON f0.ruta_id = rr.ruta_id AND f0.secuencia = rr.mn
      JOIN tramo f1 ON f1.ruta_id = rr.ruta_id AND f1.secuencia = rr.mx
      JOIN tramo s  ON s.ruta_id = rr.ruta_id
      JOIN tramo e  ON e.ruta_id = rr.ruta_id AND e.secuencia >= s.secuencia
      JOIN tarifa t  ON t.terminal_origen_id = s.terminal_origen_id AND t.terminal_destino_id = e.terminal_destino_id
      JOIN tarifa tf ON tf.terminal_origen_id = f0.terminal_origen_id AND tf.terminal_destino_id = f1.terminal_destino_id
                    AND tf.marca_id = t.marca_id AND tf.vigencia_inicio = t.vigencia_inicio
     WHERE NOT (s.secuencia = rr.mn AND e.secuencia = rr.mx) AND t.precio_base > tf.precio_base)),
(13, 'tarifa: asimetria ida/vuelta mayor a 1.5x',
   (SELECT count(*) FROM tarifa a JOIN tarifa b
      ON a.terminal_origen_id = b.terminal_destino_id AND a.terminal_destino_id = b.terminal_origen_id
     AND a.marca_id = b.marca_id AND a.vigencia_inicio = b.vigencia_inicio
     WHERE a.precio_base > 1.5 * b.precio_base)),
-- ===================== Ventas, pagos y boletos =====================
(14, 'carrito: fecha_creacion fuera de la ventana de 90 dias previa al corte',
   (SELECT count(*) FROM carrito_reservacion
     WHERE fecha_creacion > TIMESTAMP '2026-12-14 18:00:00'
        OR fecha_creacion < TIMESTAMP '2026-12-14 18:00:00' - INTERVAL '90 days')),
(15, 'carrito: expirado con detalles en pendiente',
   (SELECT count(*) FROM carrito_reservacion cr JOIN detalle_carrito dc USING (reservacion_id)
     WHERE cr.estado = 'expirado' AND dc.estado = 'pendiente')),
(16, 'carrito: pendiente que ya habia expirado al corte',
   (SELECT count(*) FROM carrito_reservacion WHERE estado = 'pendiente' AND expira_en <= TIMESTAMP '2026-12-14 18:00:00')),
(17, 'carrito: total <> suma de detalles vigentes (excluye cambiados)',
   (SELECT count(*) FROM carrito_reservacion cr
     WHERE cr.total <> (SELECT coalesce(sum(dc.precio), 0) FROM detalle_carrito dc
                         WHERE dc.reservacion_id = cr.reservacion_id AND dc.estado <> 'cambiado'))),
(18, 'carrito pagado: pagos aprobados/reembolsados <> total',
   (SELECT count(*) FROM carrito_reservacion cr WHERE cr.estado = 'pagado'
      AND cr.total <> (SELECT coalesce(sum(p.monto), 0) FROM pago p
                        WHERE p.reservacion_id = cr.reservacion_id AND p.estado IN ('aprobado', 'reembolsado')))),
(19, 'pago: fecha fuera de la vigencia del carrito',
   (SELECT count(*) FROM pago p JOIN carrito_reservacion cr USING (reservacion_id)
     WHERE p.fecha_hora < cr.fecha_creacion OR p.fecha_hora > cr.expira_en)),
(20, 'boleto: emitido en carrito no pagado y no cancelado por completo',
   (SELECT count(*) FROM boleto b JOIN detalle_carrito dc USING (detalle_id) JOIN carrito_reservacion cr USING (reservacion_id)
     WHERE cr.estado <> 'pagado' AND NOT (cr.estado = 'cancelado' AND b.estado = 'cancelado'))),
(21, 'boleto vigente/usado sin disponibilidad vendida',
   (SELECT count(*) FROM boleto b JOIN detalle_disponibilidad dd USING (detalle_id) JOIN disponibilidad d USING (disponibilidad_id)
     WHERE b.estado IN ('vigente', 'usado') AND d.estado <> 'vendido')),
(22, 'disponibilidad vendida sin boleto vigente/usado',
   (SELECT count(*) FROM disponibilidad d WHERE d.estado = 'vendido'
      AND NOT EXISTS (SELECT 1 FROM detalle_disponibilidad dd JOIN boleto b USING (detalle_id)
                       WHERE dd.disponibilidad_id = d.disponibilidad_id AND b.estado IN ('vigente', 'usado')))),
(23, 'asiento-tramo vendido a mas de un boleto activo',
   (SELECT count(*) FROM (SELECT dd.disponibilidad_id FROM detalle_disponibilidad dd JOIN boleto b USING (detalle_id)
                           WHERE b.estado IN ('vigente', 'usado') GROUP BY 1 HAVING count(*) > 1) q)),
(24, 'boleto usado en corrida no iniciada',
   (SELECT count(*) FROM v_boleto_corrida WHERE estado_boleto = 'usado' AND estado_corrida NOT IN ('finalizada', 'en_ruta'))),
(25, 'boleto vigente en corrida finalizada',
   (SELECT count(*) FROM v_boleto_corrida WHERE estado_boleto = 'vigente' AND estado_corrida = 'finalizada')),
(26, 'boleto vigente/usado en corrida cancelada',
   (SELECT count(*) FROM v_boleto_corrida WHERE estado_boleto IN ('vigente', 'usado') AND estado_corrida = 'cancelada')),
(27, 'boleto: reemplazado por cambio sin estado cambiado',
   (SELECT count(*) FROM boleto b JOIN boleto o ON o.boleto_id = b.boleto_reemplazado_id WHERE o.estado <> 'cambiado')),
(28, 'carrito creado despues de la salida de su corrida',
   (SELECT count(*) FROM carrito_reservacion cr JOIN detalle_carrito dc USING (reservacion_id)
      JOIN detalle_disponibilidad dd USING (detalle_id) JOIN disponibilidad d USING (disponibilidad_id)
      JOIN asiento a USING (asiento_id) JOIN corrida co ON co.corrida_id = a.corrida_id
     WHERE cr.fecha_creacion > co.fecha_hora_salida)),
(29, 'detalle con seguro = TRUE sin costo',
   (SELECT count(*) FROM detalle_carrito WHERE seguro AND precio <= 0)),
-- ===================== Cancelaciones =====================
(30, 'boleto cancelado sin registro de cancelacion',
   (SELECT count(*) FROM boleto b WHERE b.estado = 'cancelado'
      AND NOT EXISTS (SELECT 1 FROM cancelacion c WHERE c.boleto_id = b.boleto_id))),
(31, 'cancelacion de boleto que no esta cancelado',
   (SELECT count(*) FROM cancelacion c JOIN boleto b USING (boleto_id) WHERE b.estado <> 'cancelado')),
(32, 'cancelacion posterior al corte',
   (SELECT count(*) FROM cancelacion WHERE fecha_cancelacion > TIMESTAMP '2026-12-14 18:00:00')),
(33, 'cancelacion: reembolso mayor al precio pagado',
   (SELECT count(*) FROM cancelacion c JOIN boleto b USING (boleto_id) JOIN detalle_carrito dc USING (detalle_id)
     WHERE c.monto_reembolso > dc.precio)),
-- ===================== Facturacion =====================
(34, 'factura: folios distintos de FAC-000001..FAC-002000',
   (SELECT count(*) FROM factura WHERE folio_factura !~ '^FAC-[0-9]{6}$'
       OR substr(folio_factura, 5)::int NOT BETWEEN 1 AND 2000)
   + abs(2000 - (SELECT count(*) FROM factura))),
(35, 'factura huerfana (sin boletos)',
   (SELECT count(*) FROM factura f WHERE NOT EXISTS (SELECT 1 FROM boleto b WHERE b.folio_factura = f.folio_factura))),
(36, 'factura cancelada con boletos vigentes/usados',
   (SELECT count(*) FROM factura f JOIN boleto b USING (folio_factura)
     WHERE f.estatus = 'cancelada' AND b.estado IN ('vigente', 'usado'))),
(37, 'factura vigente sin uuid_sat',
   (SELECT count(*) FROM factura WHERE estatus = 'vigente' AND uuid_sat IS NULL)),
(38, 'factura: RFC distinto al del contribuyente',
   (SELECT count(*) FROM factura f JOIN contribuyente co USING (contribuyente_id) WHERE f.rfc <> co.rfc)),
(39, 'factura: boletos de un cliente distinto al del contribuyente',
   (SELECT count(*) FROM boleto b JOIN factura f USING (folio_factura) JOIN contribuyente co USING (contribuyente_id)
      JOIN cuenta cu ON cu.cuenta_id = co.cuenta_id
      JOIN detalle_carrito dc ON dc.detalle_id = b.detalle_id JOIN carrito_reservacion cr ON cr.reservacion_id = dc.reservacion_id
     WHERE cr.cliente_id <> cu.cliente_id)),
(40, 'factura: total <> suma de precios de sus boletos',
   (SELECT count(*) FROM factura f
     WHERE f.total <> (SELECT sum(dc.precio) FROM boleto b JOIN detalle_carrito dc USING (detalle_id)
                        WHERE b.folio_factura = f.folio_factura))),
(41, 'factura emitida antes del primer pago',
   (SELECT count(*) FROM factura f
     WHERE f.fecha < (SELECT min(p.fecha_hora) FROM boleto b JOIN detalle_carrito dc USING (detalle_id)
                        JOIN pago p ON p.reservacion_id = dc.reservacion_id WHERE b.folio_factura = f.folio_factura))),
-- ===================== Monedero Saldo Max =====================
(42, 'cancelacion abonada sin movimiento abono por el mismo monto',
   (SELECT count(*) FROM cancelacion c WHERE c.estado_reembolso = 'abonado'
      AND NOT EXISTS (SELECT 1 FROM detalle_saldo_max m WHERE m.cancelacion_id = c.cancelacion_id AND m.monto = c.monto_reembolso))),
(43, 'abono ligado a cancelacion no abonada',
   (SELECT count(*) FROM detalle_saldo_max m JOIN cancelacion c USING (cancelacion_id) WHERE c.estado_reembolso <> 'abonado')),
(44, 'pago saldo_max aprobado sin cargo por el mismo monto',
   (SELECT count(*) FROM pago p WHERE p.metodo_pago = 'saldo_max' AND p.estado = 'aprobado'
      AND NOT EXISTS (SELECT 1 FROM detalle_saldo_max m WHERE m.pago_id = p.pago_id AND m.monto = p.monto))),
(45, 'cargo ligado a pago que no es saldo_max',
   (SELECT count(*) FROM detalle_saldo_max m JOIN pago p USING (pago_id) WHERE p.metodo_pago <> 'saldo_max')),
(46, 'cargo/abono en monedero de otro cliente',
   (SELECT count(*) FROM detalle_saldo_max m JOIN saldo_max s USING (saldo_max_id) JOIN cuenta cu ON cu.cuenta_id = s.cuenta_id
      LEFT JOIN pago p ON p.pago_id = m.pago_id
      LEFT JOIN cancelacion c ON c.cancelacion_id = m.cancelacion_id
      LEFT JOIN boleto b ON b.boleto_id = c.boleto_id
      LEFT JOIN detalle_carrito dc ON dc.detalle_id = b.detalle_id
      JOIN carrito_reservacion cr ON cr.reservacion_id = coalesce(p.reservacion_id, dc.reservacion_id)
     WHERE cr.cliente_id <> cu.cliente_id)),
(47, 'saldo_max: saldo inicial implicito negativo (saldo - abonos + cargos < 0)',
   (SELECT count(*) FROM saldo_max s
     WHERE s.saldo - (SELECT coalesce(sum(CASE m.tipo_movimiento WHEN 'abono' THEN m.monto ELSE -m.monto END), 0)
                        FROM detalle_saldo_max m WHERE m.saldo_max_id = s.saldo_max_id) < 0)),
(48, 'saldo_max: monedero vencido al corte',
   (SELECT count(*) FROM saldo_max WHERE fecha_vigencia < DATE '2026-12-14')),
-- ===================== Personal e identidades =====================
(49, 'terminal con rutas sin personal asignado',
   (SELECT count(*) FROM terminal te
     WHERE EXISTS (SELECT 1 FROM tramo t WHERE te.terminal_id IN (t.terminal_origen_id, t.terminal_destino_id))
       AND NOT EXISTS (SELECT 1 FROM empleado e WHERE e.terminal_id = te.terminal_id))),
(50, 'no existen empleados mecanicos',
   (SELECT CASE WHEN EXISTS (SELECT 1 FROM empleado WHERE tipo_empleado = 'mecanico') THEN 0 ELSE 1 END)),
(51, 'empleado conductor sin registro en conductor',
   (SELECT count(*) FROM empleado e WHERE e.tipo_empleado = 'conductor'
      AND NOT EXISTS (SELECT 1 FROM conductor d WHERE d.empleado_id = e.empleado_id))),
(52, 'contribuyente principal con correo distinto al del cliente',
   (SELECT count(*) FROM (SELECT cuenta_id, min(contribuyente_id) AS id FROM contribuyente GROUP BY cuenta_id) p
      JOIN contribuyente co ON co.contribuyente_id = p.id JOIN cuenta cu ON cu.cuenta_id = co.cuenta_id
      JOIN cliente cl ON cl.cliente_id = cu.cliente_id
     WHERE lower(co.correo) <> lower(cl.correo))),
(53, 'triggers definidos por el usuario en public',
   (SELECT count(*) FROM pg_trigger t JOIN pg_class c ON c.oid = t.tgrelid JOIN pg_namespace n ON n.oid = c.relnamespace
     WHERE n.nspname = 'public' AND NOT t.tgisinternal));

\echo '=== 99_verificacion.sql: reglas entre tablas (deben ser 0) ==='
SELECT n AS "#", regla AS "Regla", violaciones AS "Violaciones",
       CASE WHEN violaciones = 0 THEN 'OK' ELSE 'FALLA' END AS "Resultado"
FROM verificacion_resultado ORDER BY n;

DO $$
DECLARE
    v_fallas INTEGER;
    v_total  INTEGER;
BEGIN
    SELECT count(*) FILTER (WHERE violaciones <> 0), count(*) INTO v_fallas, v_total FROM verificacion_resultado;
    IF v_fallas > 0 THEN
        RAISE EXCEPTION '99_verificacion.sql: % de % reglas con violaciones', v_fallas, v_total;
    END IF;
    RAISE NOTICE '99_verificacion.sql: % de % reglas OK (0 violaciones)', v_total, v_total;
END
$$;

DROP VIEW pg_temp.v_boleto_corrida;
DROP VIEW pg_temp.v_corrida_ventana;
DROP TABLE pg_temp.verificacion_resultado;
