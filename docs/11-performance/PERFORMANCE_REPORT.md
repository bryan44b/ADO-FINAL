# Reporte de rendimiento — ADO-FINAL

> Medido en el entorno local: Arch Linux, Docker, PostgreSQL 18.7, 859 MB de base,
> `shared_buffers=256MB`, `work_mem=16MB`. Planes completos en [`measurements.txt`](measurements.txt).

## 1. Metodología

- Se ejecutó `EXPLAIN (ANALYZE, BUFFERS, SUMMARY)` sobre 7 consultas críticas.
- Después se repitieron las consultas comparables dentro de una transacción con
  `enable_indexscan=off`, `enable_bitmapscan=off`, `enable_indexonlyscan=off`
  para medir el efecto real de los índices añadidos en la migración 001.
- Los tiempos incluyen caché caliente; no representan un benchmark de carga sostenida.

## 2. Resultados

| # | Consulta | Con índices | Sin acceso por índice | Mejora |
|---|---|---|---|---|
| 1 | Búsqueda de corridas por origen/destino | **2.423 ms** | 19.735 ms | 8.1× |
| 2 | Mapa de asientos de una corrida | **0.210 ms** | — | — |
| 3 | Tarifa vigente por par y marca | **0.035 ms** | 5.746 ms | 164× |
| 4 | Historial de boletos de un cliente | **1.001 ms** | 2.187 ms | 2.2× |
| 5 | Ingresos por día (30 días) | **1.485 ms** | — | — |
| 6 | Cliente por correo (normalizado) | **0.023 ms** | 0.638 ms | 27.7× |
| 7 | Reservaciones pendientes por expirar | **0.018 ms** | — | — |

## 3. Planes destacados

**Tarifa vigente** — usa el índice único de negocio en orden inverso:

```
Limit  (actual time=0.031..0.031 rows=1)
  ->  Index Scan Backward using uq_tarifa_tramo_vigencia on tarifa
        (actual time=0.030..0.030 rows=1)
        Buffers: shared read=3
Execution Time: 0.035 ms
```

**Mapa de asientos** — recorrido por `ix_asiento_corrida` y búsqueda por
`uq_disponibilidad_asiento_tramo`:

```
Nested Loop  (actual time=0.069..6.202 rows=27)
  ->  Index Scan using ix_asiento_corrida on asiento s
  ->  Index Scan using uq_disponibilidad_asiento_tramo on disponibilidad d
Execution Time: 0.210 ms
```

**Búsqueda de corridas** — el filtro por `fecha_hora_salida` usa el índice parcial
`ix_corrida_salida_venta`; sin acceso por índice el plan degrada a `Seq Scan` sobre
93,947 corridas y `vw_oferta` (19.7 ms).

## 4. Índices añadidos y su justificación

| Índice | Motivo |
|---|---|
| `uq_pago_idempotencia` (parcial) | Evitar doble pago con la misma referencia |
| `ix_tramo_ruta`, `ix_corrida_ruta`, `ix_asiento_corrida` | JOINs de la oferta |
| `ix_disponibilidad_tramo`, `ix_disponibilidad_libre` | Disponibilidad por tramo |
| `ix_detalle_carrito_reserva`, `ix_detalle_disp_disp` | Flujo de venta |
| `ix_boleto_factura`, `ix_pago_reservacion` | Consultas de facturación e historial |
| `ix_corrida_salida_venta` (parcial) | Búsqueda de corridas futuras |
| `ix_carrito_pendiente_expira` (parcial) | Job de expiración |
| `ix_cliente_correo_lower` | Login por correo normalizado |

No se añadieron índices sobre columnas de baja selectividad ni duplicados de PK/UNIQUE.

## 5. Tamaño y crecimiento

| Objeto | Tamaño |
|---|---|
| Base completa | 859 MB |
| `asiento` | 333 MB (3.6 M filas) |
| `disponibilidad` | 476 MB (3.9 M filas) |
| `corrida` | 11 MB (93,947) |
| `tarifa` | 5.2 MB (25,200) |

`asiento` + `disponibilidad` representan ~94 % del volumen. Cualquier crecimiento debe planificarse
con particionamiento por fecha de corrida (propuesta, no implementada).

## 6. Recomendaciones

1. **Particionar `corrida`, `asiento` y `disponibilidad`** por año/rango de salida si el volumen
   supera decenas de millones de asientos.
2. **Job de expiración** con índice parcial ya creado: `ix_carrito_pendiente_expira`.
3. **Monitorear** `pg_stat_statements` (precargado) y `pg_stat_user_indexes.idx_scan` para detectar
   índices sin uso.
4. **`VACUUM (ANALYZE)`** periódico tras cargas masivas.
5. **Nunca** ejecutar reportes sin `LIMIT` sobre `disponibilidad`.

## 7. Reproducir

```bash
psql -d ado_final -f tests/performance/explain.sql
```
