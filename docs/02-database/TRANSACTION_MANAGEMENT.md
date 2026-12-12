# Transacciones y concurrencia — ADO-FINAL

> Todas las afirmaciones de este documento se probaron contra `ado_final` y `ado_final_test`.
> Las restricciones declarativas impiden estados inválidos de **una fila**; las reglas que cruzan
> filas o tablas se garantizan con transacciones del backend.

## 1. Qué garantiza el motor y qué no

| Mecanismo | Garantiza | No garantiza |
|---|---|---|
| `PRIMARY KEY` / `UNIQUE` | Unicidad de la clave | Reglas de negocio compuestas |
| `FOREIGN KEY` | Existencia del referente | Que el estado del referente sea válido |
| `CHECK` | Predicado sobre la fila | Comparaciones entre filas o tablas |
| `EXCLUDE` | No solapamiento entre filas de la misma tabla | Solapamientos entre tablas |
| Índice único parcial | Unicidad condicionada | Consistencia de importes |
| Transacción del backend | Atomicidad de un flujo multi-tabla | Escrituras hechas fuera de la API |

Una `CHECK` **no** puede ver otras filas. Por eso la sobreventa y el saldo se resuelven con
`SELECT … FOR UPDATE` + transacción, no con una restricción.

## 2. Flujo de reservación (atómico)

```sql
BEGIN;
-- 1) Bloqueo determinista por disponibilidad_id (evita deadlocks)
SELECT d.disponibilidad_id, d.estado, d.bloqueo_expira
  FROM disponibilidad d
  JOIN asiento s ON s.asiento_id = d.asiento_id
 WHERE s.corrida_id = $1 AND d.asiento_id = ANY($2) AND d.tramo_id = ANY($3)
 ORDER BY d.disponibilidad_id
 FOR UPDATE OF d;
-- 2) Verificar que todos los tramos estén libres
-- 3) Congelar tarifa vigente
SELECT tarifa_id, precio_base FROM tarifa
 WHERE terminal_origen_id=$4 AND terminal_destino_id=$5 AND marca_id=$6
   AND $7::date BETWEEN vigencia_inicio AND vigencia_fin
 ORDER BY vigencia_inicio DESC LIMIT 1 FOR SHARE;
-- 4) Insertar carrito, detalles y detalle_disponibilidad
-- 5) Marcar disponibilidad 'bloqueado' con bloqueo_expira
COMMIT;
```

## 3. Escenarios concurrentes probados

### 3.1 Dos clientes por el mismo asiento

```
TC-023 · PASS
Estados obtenidos: [201, 409]
Resultado: 1 reservación creada, 1 conflicto ASIENTO_OCUPADO
```

El segundo hilo espera el `FOR UPDATE`, ve el estado `bloqueado` vigente y recibe `409`.
**Cero sobreventa.**

### 3.2 Pago duplicado (misma referencia)

`uq_pago_idempotencia` sobre `(reservacion_id, referencia)` + lectura previa. El segundo intento
devuelve `idempotente: true` con el mismo pago y los mismos boletos. Probado en `TC-011`.

### 3.3 Pago sobre reservación expirada

Al pagar, si `expira_en < now()`: se liberan los asientos bloqueados, el carrito pasa a `expirado`
y se devuelve `409 RESERVACION_EXPIRADA`. La operación completa hace `ROLLBACK` del pago.

### 3.4 Saldo insuficiente en monedero

`SELECT … FOR UPDATE` sobre `saldo_max`, comparación y descuento en la misma transacción.
Dos cargos simultáneos no pueden dejar el saldo negativo (`ck_saldo_max_saldo CHECK (saldo >= 0)`).

### 3.5 Doble reembolso

`uq_cancelacion_boleto` (una cancelación por boleto) + `uq_detalle_saldo_max_cancelacion`
(un abono por cancelación). El segundo intento recibe `409 BOLETO_NO_CANCELABLE`. Probado en `TC-013`.

### 3.6 Cambio de tarifa durante la compra

`detalle_carrito.precio` se congela al reservar y `tarifa_id` queda referenciada. Una tarifa nueva
no altera boletos existentes; la restricción `EXCLUDE` impide vigencias traslapadas.

## 4. Niveles de aislamiento

| Operación | Nivel usado | Motivo |
|---|---|---|
| Reserva, pago, cancelación | `READ COMMITTED` (default) | `FOR UPDATE` ya serializa las filas críticas |
| Reportes y consola SQL | `READ ONLY` + `statement_timeout=5s` | Evitar bloqueos y escrituras accidentales |
| Pruebas SQL | `BEGIN … ROLLBACK` | No dejar residuos |

No se usa `SERIALIZABLE` porque introduce abortos por conflicto sin aportar garantías adicionales
para estos flujos, que ya bloquean las filas relevantes.

## 5. Prevención de deadlocks

- Orden determinista: los asientos se bloquean ordenados por `disponibilidad_id`.
- Transacciones cortas: no se hacen llamadas externas dentro de la transacción.
- Reintentos: el backend no reintenta automáticamente; devuelve `409`/`503` y el cliente puede repetir
  con la misma referencia (idempotente).

## 6. Reglas pendientes de implementación

| Regla | Estado | Por qué |
|---|---|---|
| Cupo por categoría (`cupo_por_corrida`) | **NO IMPLEMENTADO** | Requiere conteo por corrida + bloqueo, no cabe en una CHECK |
| Liberación programada de expirados | **PARCIAL** | Se libera al pagar; falta job periódico |
| Reembolso a medio de pago original | **NO IMPLEMENTADO** | Requiere integración con pasarela |

## 7. Evidencia

- `evidencia/local/test_report.json` (23 casos, incluido `TC-023` de concurrencia).
- `evidencia/local/http_tests.log`.
- `99_verificacion.sql`: 53 reglas cruzadas en 0 violaciones.
