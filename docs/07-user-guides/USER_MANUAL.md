# Manual de usuario — Consola de datos ADO-FINAL

La consola web (`http://127.0.0.1:8090/app/`) permite explorar la base real sin escribir SQL.
Está pensada para demostración y operación local; **no** sustituye a DBeaver para administración.

## 1. Encabezado

Muestra en vivo, tomados de `/api/meta`:

- 30 tablas, 80 índices, 2,000 clientes, 93,947 corridas, 3,618,441 asientos, 4,181 boletos.
- Ingresos aprobados ($3,540,275.01 en los datos sintéticos), tamaño de la base y zona horaria.

## 2. Diagrama ER

- Cada tarjeta es una tabla con sus columnas y marcas `PK` / `FK`; el color identifica el módulo.
- **Buscar**: filtra por nombre de tabla o columna.
- **Chips 01…07**: aíslan un módulo.
- **Mostrar columnas de relación**: rotula las aristas con `columna → columna`.
- **Clic en una tabla**: abre el panel con columnas, llaves foráneas, CHECK, UNIQUE, EXCLUDE e índices.
- Controles: zoom, minimapa, arrastrar nodos, *fit view*.

El diagrama se genera desde `pg_catalog` (`database/scripts/introspect.sql` → `generate_erd.mjs`).
No hay relaciones dibujadas “a mano”.

## 3. Venta (flujo completo)

1. Elige un **trayecto** (pares con corridas futuras reales).
2. Elige **corrida** (marca, clase, asientos libres).
3. Pulsa un **asiento** verde.
4. **Reservar** → crea carrito, bloquea el asiento 15 minutos y congela el precio.
5. **Pagar** → emite el boleto y marca el asiento como vendido.
6. El enlace del boleto abre su JSON (`/api/boletos/…`).

Los asientos se colorean: verde libre, ámbar bloqueado, rojo vendido.

> El campo **Cliente** usa un `cliente_id` existente. En los datos sintéticos, el cliente 1 tiene
> cuenta y monedero, útil para probar cancelaciones con abono.

## 4. Explorador

- Lista de las 30 tablas con filas y tamaño.
- Tabla paginada de 50 filas por página, ordenada por PK.
- `NULL` se muestra en gris; los booleanos en verde/rojo.

## 5. Reportes

KPIs: ingresos, pagos, boletos vigentes, cancelaciones, reembolsos, saldo en monederos.
Gráficas: ingresos por día (30 días) y por método de pago. Tablas: rutas con más ingresos,
ocupación próxima por corrida y cancelaciones por mes.

## 6. Consola SQL

- Solo `SELECT` / `WITH`, una sentencia.
- Transacción `READ ONLY`, `statement_timeout=5s`, máximo 500 filas devueltas.
- Rechaza `INSERT/UPDATE/DELETE/DDL`, comentarios con `;` múltiple y funciones de escritura.
- Ejemplos precargados: corridas, ingresos, monederos, tarifas.

## 7. Enlaces útiles

| Recurso | URL |
|---|---|
| Consola | `/app/` |
| Swagger UI | `/docs` |
| Estado | `/api/health` |
| Metadatos | `/api/meta` |
| Esquema para React Flow | `/erd.json` |

## 8. Limitaciones

- No hay login de usuarios: la consola es de uso local y no debe exponerse a Internet.
- No permite editar ni borrar registros: para escritura se usa la API o DBeaver.
- La facturación mostrada es simulada.
