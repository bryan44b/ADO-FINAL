# Atlas de diagramas — ADO-FINAL

Todos los diagramas se generan desde `pg_catalog` con
`node database/scripts/generate_erd.mjs`. No hay relaciones dibujadas a mano.

## Global

| Formato | Archivo |
|---|---|
| SVG (vectorial) | [`ado_full.svg`](../erd/ado_full.svg) |
| PNG | [`ado_full.png`](../erd/ado_full.png) |
| PDF | [`ado_full.pdf`](../erd/ado_full.pdf) |
| Mermaid | [`ado_full.mermaid`](../erd/ado_full.mermaid) |
| DBML | [`ado_full.dbml`](../erd/ado_full.dbml) |

## Por módulo

| Módulo | Mermaid | SVG |
|---|---|---|
| 01 Geografía, rutas y terminales | [`m1.mermaid`](../erd/modules/m1.mermaid) | [`m1.svg`](../erd/modules/m1.svg) |
| 02 Flota, corridas y asientos | [`m2.mermaid`](../erd/modules/m2.mermaid) | [`m2.svg`](../erd/modules/m2.svg) |
| 03 Personal y conductores | [`m3.mermaid`](../erd/modules/m3.mermaid) | [`m3.svg`](../erd/modules/m3.svg) |
| 04 Tarifas y descuentos | [`m4.mermaid`](../erd/modules/m4.mermaid) | [`m4.svg`](../erd/modules/m4.svg) |
| 05 Clientes y monedero | [`m5.mermaid`](../erd/modules/m5.mermaid) | [`m5.svg`](../erd/modules/m5.svg) |
| 06 Facturación | [`m6.mermaid`](../erd/modules/m6.mermaid) | [`m6.svg`](../erd/modules/m6.svg) |
| 07 Venta, boletos y ledger | [`m7.mermaid`](../erd/modules/m7.mermaid) | [`m7.svg`](../erd/modules/m7.svg) |

## Interactivo

La consola web (`/app/#diagrama`) carga `backend/public/erd.json` en React Flow:
nodos posicionados por módulo, aristas desde FKs reales, panel de detalle con restricciones e índices.

## Regenerar

```bash
psql -X -tA -f database/scripts/introspect.sql > database/schema_snapshot.json
node database/scripts/generate_erd.mjs
```
