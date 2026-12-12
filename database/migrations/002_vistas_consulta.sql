-- =====================================================================
-- Migración 002 — Vistas de consulta (solo lectura)
-- =====================================================================
BEGIN;

-- Oferta comercial: cada corrida con sus pares origen→destino vendibles.
CREATE OR REPLACE VIEW vw_oferta AS
SELECT c.corrida_id,
       c.fecha_hora_salida,
       c.estado                AS estado_corrida,
       c.tipo_corrida,
       r.ruta_id,
       r.nombre                AS ruta,
       m.marca_id,
       m.nombre                AS marca,
       m.clase_servicio,
       a.autobus_id,
       a.matricula,
       a.numero_asientos,
       to_.tramo_id            AS tramo_origen_id,
       to_.terminal_origen_id  AS origen_id,
       t_dest.nombre           AS origen,
       to_.secuencia           AS sec_origen,
       td.tramo_id             AS tramo_destino_id,
       td.terminal_destino_id  AS destino_id,
       tdes.nombre             AS destino,
       td.secuencia            AS sec_destino,
       (td.min_llegada - to_.min_salida) AS minutos_viaje
FROM corrida c
JOIN ruta r     ON r.ruta_id = c.ruta_id
JOIN autobus a  ON a.autobus_id = c.autobus_id
JOIN marca m    ON m.marca_id = a.marca_id
JOIN tramo to_  ON to_.ruta_id = r.ruta_id
JOIN tramo td   ON td.ruta_id = r.ruta_id AND td.secuencia >= to_.secuencia
JOIN terminal t_dest ON t_dest.terminal_id = to_.terminal_origen_id
JOIN terminal tdes   ON tdes.terminal_id  = td.terminal_destino_id;

-- Ocupación por corrida (asientos vendidos / bloqueados / libres).
CREATE OR REPLACE VIEW vw_ocupacion AS
SELECT c.corrida_id,
       c.fecha_hora_salida,
       r.nombre AS ruta,
       count(DISTINCT s.asiento_id) FILTER (WHERE d.estado = 'vendido')  AS asientos_vendidos,
       count(DISTINCT s.asiento_id) FILTER (WHERE d.estado = 'bloqueado') AS asientos_bloqueados,
       count(DISTINCT s.asiento_id) FILTER (WHERE d.estado = 'libre')    AS asientos_libres,
       count(DISTINCT s.asiento_id)                                      AS asientos_total
FROM corrida c
JOIN ruta r ON r.ruta_id = c.ruta_id
JOIN asiento s ON s.corrida_id = c.corrida_id
JOIN disponibilidad d ON d.asiento_id = s.asiento_id
GROUP BY c.corrida_id, c.fecha_hora_salida, r.nombre;

-- Ingresos diarios por método de pago.
CREATE OR REPLACE VIEW vw_ingresos_diarios AS
SELECT date_trunc('day', p.fecha_hora)::date AS dia,
       p.metodo_pago,
       count(*)          AS pagos,
       sum(p.monto)      AS monto
FROM pago p
WHERE p.estado = 'aprobado'
GROUP BY 1, 2;

-- Estado del monedero por cliente con saldo calculado desde el ledger.
CREATE OR REPLACE VIEW vw_monedero AS
SELECT cu.cliente_id,
       sm.saldo_max_id,
       sm.saldo                                       AS saldo_actual,
       COALESCE(sum(dsm.monto) FILTER (WHERE dsm.tipo_movimiento = 'abono'), 0) AS abonos,
       COALESCE(sum(dsm.monto) FILTER (WHERE dsm.tipo_movimiento = 'cargo'), 0) AS cargos,
       sm.fecha_vigencia
FROM saldo_max sm
JOIN cuenta cu ON cu.cuenta_id = sm.cuenta_id
LEFT JOIN detalle_saldo_max dsm ON dsm.saldo_max_id = sm.saldo_max_id
GROUP BY cu.cliente_id, sm.saldo_max_id, sm.saldo, sm.fecha_vigencia;

COMMIT;
