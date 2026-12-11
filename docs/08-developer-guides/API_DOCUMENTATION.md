# Documentación de la API — ADO-FINAL

**Base URL:** `http://127.0.0.1:8090` · **OpenAPI interactivo:** `/docs`
**Formato:** JSON · **Autenticación:** opcional por `X-API-Key` si se define `ADO_API_KEY`.

Errores uniformes:

```json
{ "error": { "code": "ASIENTO_OCUPADO", "message": "…", "details": {}, "request_id": "…" } }
```

| HTTP | Código | Significado |
|---|---|---|
| 400 | `VALIDACION` | Parámetros inválidos (Zod) |
| 403 | `BOLETO_AJENO` | El recurso pertenece a otro cliente |
| 404 | `*_NO_EXISTE` | Recurso inexistente |
| 409 | `ASIENTO_OCUPADO` | Conflicto de disponibilidad |
| 409 | `RESERVACION_PAGADA` | Pago duplicado sobre reservación cerrada |
| 409 | `RESERVACION_EXPIRADA` | El bloqueo venció |
| 409 | `SALDO_INSUFICIENTE` | Monedero sin fondos |
| 409 | `BOLETO_NO_CANCELABLE` | Tarifa no cancelable o ya cancelado |
| 409 | `DUPLICADO` | Violación `23505` |
| 409 | `TRASLAPE` | Violación `23P01` (tarifas) |
| 422 | `RUTA_INVALIDA` | Origen/destino no pertenece a la ruta |
| 422 | `TARIFA_INEXISTENTE` | Sin tarifa vigente |
| 422 | `MONTO_NO_COINCIDE` | Importe distinto al total |
| 422 | `SOLO_LECTURA` | Consola SQL con escritura |

---

## Catálogo

### `GET /api/health`
```json
{ "status": "ok", "db": "up", "postgres": "18.7", "timestamp": "2026-12-11T10:33:04.045Z" }
```

### `GET /api/meta`
Conteos, tamaño, versión, triggers, zona horaria y totales de negocio.

### `GET /api/terminales`
Devuelve 394 terminales con ciudad y estado.

### `GET /api/pares`
Pares origen→destino con corridas futuras (para el selector de venta).

### `GET /api/rutas?origen=&destino=`
Rutas con número de tramos y extremos.

### `GET /api/corridas?origen=159&destino=147&fecha=2026-12-15&limite=50`
```json
{ "total": 3, "data": [{
  "corrida_id": 792, "fecha_hora_salida": "2026-12-14 22:30:00",
  "ruta": "CDMX - COATZACOALCOS", "marca": "ADO Platino", "clase_servicio": "Lujo",
  "matricula": "AD0837BLX", "numero_asientos": 27, "origen": "Minatitlán",
  "destino": "Coatzacoalcos", "minutos_viaje": 35, "asientos": 27, "asientos_libres": 24
}]}
```

### `GET /api/corridas/:id/asientos?origen=&destino=`
Devuelve los tramos involucrados y cada asiento con `libre`, `estado` y `bloqueo_expira`.

### `GET /api/tarifas?origen=&destino=&marca_id=`
Tarifas vigentes con `precio_base` y `precio_con_iva` (informativo).

### `GET /api/tipos-tarifa`, `GET /api/categorias`, `GET /api/marcas`

---

## Venta

### `POST /api/reservaciones`
```json
{
  "cliente_id": 1, "corrida_id": 792, "origen_id": 159, "destino_id": 147,
  "canal_venta": "web",
  "pasajeros": [{ "nombre": "Ana", "apellidos": "Prueba", "tipo_tarifa_id": 1,
                  "categoria_id": 1, "asiento_id": 30277, "seguro": false }]
}
```
`201`:
```json
{ "reservacion_id": 2501, "clave_reservacion": "A6E135158C",
  "expira_en": "2026-12-11 04:49:11", "total": 224, "tarifa_id": 16393,
  "tramos": [14], "detalles": [{ "detalle_id": 4317, "precio": 224, "asiento_id": 30277 }],
  "estado": "pendiente" }
```
El servidor calcula el precio; el cliente no lo envía.

### `GET /api/reservaciones/:id`
Reservación con detalles, asientos y pagos.

### `POST /api/pagos`
```json
{ "reservacion_id": 2501, "metodo_pago": "efectivo", "referencia": "WEB-2501" }
```
`200`: `{ "idempotente": false, "pago_id": 2622, "monto": 224, "boletos": ["BOL-20260004181"], "total": 224 }`
Repetir con la misma `referencia` devuelve `idempotente: true` y **no** duplica boletos.

### `GET /api/boletos/:id`
Boleto con pasajero, tarifa, categoría, corrida, ruta, marca, asientos y cancelación.

### `POST /api/cancelaciones`
```json
{ "boleto_id": "BOL-20260004181", "motivo": "cliente", "abonar_monedero": true }
```
`201`: `{ "cancelacion_id": 413, "monto_reembolso": 224, "estado_reembolso": "abonado" }`

Reglas: tarifa cancelable, dentro del plazo `min_limite_cambio`, boleto `vigente`, sin cancelación previa.

### `GET /api/boletos?estado=&limite=&offset=`

---

## Cuenta

### `GET /api/clientes/:id/historial`
Cliente, reservaciones, boletos y pagos.

### `GET /api/monedero?cliente_id=1`
Saldo, totales y movimientos del ledger.

### `POST /api/facturas` — **SIMULADA**
```json
{ "cuenta_id": 1, "rfc": "XAXX010101000", "razon_social": "Cliente Ejemplo SA de CV",
  "regimen_fiscal": "601", "uso_cfdi": "G03", "codigo_postal": "01000",
  "correo": "cliente@example.com", "boletos": ["BOL-20260004181"] }
```
`201` incluye `timbrado: false`, `uuid_simulado` y una advertencia. **No es un CFDI válido.**

---

## Administración

### `GET /api/admin/reportes`
`resumen`, `ventas_por_dia`, `por_metodo`, `top_rutas`, `ocupacion`, `cancelaciones`.

### `GET /api/admin/actividad`
Sesiones activas y bloqueos (`pg_stat_activity`, `pg_blocking_pids`).

### `GET /api/tablas` · `GET /api/tablas/:tabla?limite&offset`
Explorador de solo lectura con lista blanca del catálogo.

### `POST /api/sql`
```json
{ "sql": "SELECT * FROM terminal LIMIT 5" }
```
Solo `SELECT`/`WITH`, una sentencia, `READ ONLY`, timeout 5 s, máx. 500 filas.

---

## Seguridad de la API

- Consultas siempre parametrizadas (`$1`, `$2`), nunca interpolación de cadenas.
- Validación de entrada con Zod; los identificadores de tabla se validan contra el catálogo.
- Rate limit global: 120 req/min.
- `request_id` en cada respuesta y en los logs.
- CORS restringido a `localhost:5173` (Vite).
