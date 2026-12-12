-- =====================================================================
-- Mediciones de rendimiento — ADO-FINAL
-- Ejecutar: psql -f tests/performance/explain.sql
-- Compara cada consulta crítica CON los índices de la migración 001 y
-- SIN acceso por índice (enable_indexscan/enable_bitmapscan off), para
-- evidenciar el efecto medido de los índices añadidos.
-- =====================================================================
\timing off
\pset pager off
SET client_encoding = 'UTF8';

\echo '#### 1. Búsqueda de corridas por origen/destino (API /api/corridas)'
EXPLAIN (ANALYZE, BUFFERS, SUMMARY)
SELECT o.corrida_id, o.fecha_hora_salida, o.ruta, o.numero_asientos
FROM vw_oferta o
WHERE o.estado_corrida IN ('programada','abordando')
  AND o.fecha_hora_salida > now()
  AND o.origen_id = 159 AND o.destino_id = 147
ORDER BY o.fecha_hora_salida LIMIT 50;

\echo '#### 2. Disponibilidad de asientos de una corrida (mapa de asientos)'
EXPLAIN (ANALYZE, BUFFERS, SUMMARY)
SELECT s.asiento_id, s.numero_asiento,
       bool_and(d.estado = 'libre') AS libre
FROM asiento s
JOIN disponibilidad d ON d.asiento_id = s.asiento_id AND d.tramo_id = ANY(ARRAY[14]::int[])
WHERE s.corrida_id = 792
GROUP BY s.asiento_id, s.numero_asiento
HAVING count(d.*) = 1;

\echo '#### 3. Tarifa vigente por par y marca'
EXPLAIN (ANALYZE, BUFFERS, SUMMARY)
SELECT tarifa_id, precio_base FROM tarifa
WHERE terminal_origen_id = 159 AND terminal_destino_id = 147 AND marca_id = 2
  AND current_date BETWEEN vigencia_inicio AND vigencia_fin
ORDER BY vigencia_inicio DESC LIMIT 1;

\echo '#### 4. Historial de boletos de un cliente'
EXPLAIN (ANALYZE, BUFFERS, SUMMARY)
SELECT b.boleto_id, b.estado, b.fecha_emision, dc.precio
FROM boleto b
JOIN detalle_carrito dc ON dc.detalle_id = b.detalle_id
JOIN carrito_reservacion r ON r.reservacion_id = dc.reservacion_id
WHERE r.cliente_id = 1
ORDER BY b.fecha_emision DESC LIMIT 100;

\echo '#### 5. Ingresos por día (reporte administrativo)'
EXPLAIN (ANALYZE, BUFFERS, SUMMARY)
SELECT dia, sum(monto) FROM vw_ingresos_diarios
WHERE dia >= current_date - 30 GROUP BY dia ORDER BY dia;

\echo '#### 6. Búsqueda de cliente por correo (normalizado)'
EXPLAIN (ANALYZE, BUFFERS, SUMMARY)
SELECT cliente_id FROM cliente WHERE lower(correo) = 'cliente0001@example.com';

\echo '#### 7. Reservaciones pendientes por expirar (job de liberación)'
EXPLAIN (ANALYZE, BUFFERS, SUMMARY)
SELECT reservacion_id, expira_en FROM carrito_reservacion
WHERE estado = 'pendiente' AND expira_en < now() + interval '5 minutes';

\echo '================= MISMO PLAN SIN ÍNDICES ================='
BEGIN;
SET LOCAL enable_indexscan = off;
SET LOCAL enable_bitmapscan = off;
SET LOCAL enable_indexonlyscan = off;

\echo '#### 1b. Corridas por origen/destino sin índices'
EXPLAIN (ANALYZE, BUFFERS, SUMMARY)
SELECT o.corrida_id, o.fecha_hora_salida, o.ruta, o.numero_asientos
FROM vw_oferta o
WHERE o.estado_corrida IN ('programada','abordando')
  AND o.fecha_hora_salida > now()
  AND o.origen_id = 159 AND o.destino_id = 147
ORDER BY o.fecha_hora_salida LIMIT 50;

\echo '#### 3b. Tarifa vigente sin índices'
EXPLAIN (ANALYZE, BUFFERS, SUMMARY)
SELECT tarifa_id, precio_base FROM tarifa
WHERE terminal_origen_id = 159 AND terminal_destino_id = 147 AND marca_id = 2
  AND current_date BETWEEN vigencia_inicio AND vigencia_fin
ORDER BY vigencia_inicio DESC LIMIT 1;

\echo '#### 4b. Historial de boletos sin índices'
EXPLAIN (ANALYZE, BUFFERS, SUMMARY)
SELECT b.boleto_id, b.estado, b.fecha_emision, dc.precio
FROM boleto b
JOIN detalle_carrito dc ON dc.detalle_id = b.detalle_id
JOIN carrito_reservacion r ON r.reservacion_id = dc.reservacion_id
WHERE r.cliente_id = 1
ORDER BY b.fecha_emision DESC LIMIT 100;

\echo '#### 6b. Cliente por correo sin índices'
EXPLAIN (ANALYZE, BUFFERS, SUMMARY)
SELECT cliente_id FROM cliente WHERE lower(correo) = 'cliente0001@example.com';

ROLLBACK;
