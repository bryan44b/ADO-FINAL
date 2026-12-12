# Catálogo de reglas de negocio — ADO-FINAL

> 14 agrupaciones de restricciones nativas. Cada regla indica **qué garantiza** y **qué no**.
> Los IDs coinciden con el catálogo generado en `DATABASE_CONSTRAINTS.md`.

| ID | Regla | Tabla(s) | Mecanismo | Garantiza | No garantiza |
|---|---|---|---|---|---|
| RN-001 | Identidad única de entidades | Todas | `PRIMARY KEY` | Una fila por clave | Que el negocio no duplique datos con otra clave |
| RN-002 | Integridad referencial | Todas con FK | `FOREIGN KEY` | El referente existe | Que su estado sea válido |
| RN-003 | Unicidad de negocio | `cliente.correo`, `autobus.matricula`, `boleto.detalle_id` | `UNIQUE` | Sin duplicados | Unicidad semántica difusa (p. ej. mismo RFC con distinto formato) |
| RN-004 | Dominio de estados | `disponibilidad`, `pago`, `boleto`, `cancelacion`, `corrida`, `empleado` | `CHECK IN (…)` | Solo valores permitidos | Transiciones válidas entre estados |
| RN-005 | Dominio de formatos | `cliente`, `contribuyente`, `factura`, `autobus` | `CHECK` regex | Forma válida de correo, celular, RFC, CP, matrícula | Que el dato exista realmente (correo entregable, RFC activo) |
| RN-006 | Importes no negativos | `carrito`, `detalle_carrito`, `pago`, `tarifa`, `factura`, `saldo_max` | `CHECK` | Sin importes negativos | Que el importe sea el correcto |
| RN-007 | Consistencia aritmética de factura | `factura` | `CHECK total = subtotal + impuestos` | Suma exacta | Que la tasa de IVA aplicada sea la legal |
| RN-008 | Vigencia de tarifas sin traslape | `tarifa` | `EXCLUDE USING gist` + `daterange` | Dos precios no coexisten para el mismo par/marca/día | Que exista tarifa para todos los pares |
| RN-009 | Un solo titular por corrida | `corrida_conductor` | Índice único parcial `WHERE rol='titular'` | Máximo un titular | Que no haya dos corridas simultáneas para el mismo conductor |
| RN-010 | Subtipo conductor válido | `empleado`, `conductor` | Columna generada + FK compuesta | Solo un empleado `conductor` puede estar en `conductor` | Que la licencia esté vigente |
| RN-011 | Ventana de reservación | `carrito_reservacion` | `CHECK expira_en > fecha_creacion AND <= +2h` | Ventana máxima de 2 h | Que el job de liberación se ejecute |
| RN-012 | Pago con referencia coherente | `pago` | `CHECK (estado='rechazado' AND ref IS NULL) OR (estado<>'rechazado' AND ref IS NOT NULL)` | Un pago aprobado siempre tiene referencia | Que la referencia sea única (lo aporta el índice parcial de idempotencia) |
| RN-013 | Ledger con origen exclusivo | `detalle_saldo_max` | `CHECK` + dos índices únicos parciales | Un abono viene de una cancelación; un cargo, de un pago; uno de cada | Que el monto coincida con el pago/cancelación |
| RN-014 | Disponibilidad coherente con bloqueo | `disponibilidad` | `CHECK` | `bloqueado` ⇔ `bloqueo_expira NOT NULL` | Que el bloqueo se libere a tiempo |

## Ejemplos positivos y negativos

### RN-008 — Traslape de tarifas

```sql
-- Válido: vigencias consecutivas
INSERT INTO tarifa (terminal_origen_id, terminal_destino_id, marca_id, precio_base, vigencia_inicio, vigencia_fin)
VALUES (1, 5, 1, 300, '2027-03-01', '2027-12-31');
-- Válido (mismo par, otra marca)
INSERT INTO tarifa (terminal_origen_id, terminal_destino_id, marca_id, precio_base, vigencia_inicio, vigencia_fin)
VALUES (1, 5, 2, 250, '2027-03-01', '2027-12-31');
-- Inválido: se cruza con una vigencia existente → SQLSTATE 23P01
INSERT INTO tarifa (terminal_origen_id, terminal_destino_id, marca_id, precio_base, vigencia_inicio, vigencia_fin)
VALUES (1, 5, 1, 280, '2027-06-01', '2027-08-31');
```

### RN-010 — Empleado no conductor

```sql
-- Inválido: el empleado 1 es 'taquillero'
INSERT INTO conductor (empleado_id, numero_licencia, vencimiento_licencia)
VALUES (1, 'LIC-999999', '2028-01-01');
-- ERROR 23503: la FK compuesta (empleado_id, 'conductor') no existe en empleado
```

### RN-012 / RN-013 — Pago y movimiento

```sql
-- Inválido: pago aprobado sin referencia → SQLSTATE 23514
UPDATE pago SET estado='aprobado', referencia=NULL WHERE pago_id=1;
-- Inválido: abono sin cancelación → SQLSTATE 23514
INSERT INTO detalle_saldo_max (saldo_max_id, tipo_movimiento, monto)
VALUES (1, 'abono', 100);
```

## Reglas que el esquema no puede imponer

| Regla | Dónde se resuelve | Estado |
|---|---|---|
| Sobreventa de un asiento | `FOR UPDATE` + transacción | **IMPLEMENTADO** y probado (`TC-023`) |
| Idempotencia de pagos | Índice único parcial + lectura previa | **IMPLEMENTADO** (`TC-011`) |
| Saldo suficiente | Bloqueo de `saldo_max` + `CHECK saldo >= 0` | **IMPLEMENTADO** |
| Doble reembolso | `uq_cancelacion_boleto` + `uq_detalle_saldo_max_cancelacion` | **IMPLEMENTADO** (`TC-013`) |
| Cupo por categoría | Lógica por corrida | **NO IMPLEMENTADO** |
| Tarifa existe para cada par | Catálogo de tarifas | **PARCIAL** (cobertura de datos, no garantía) |
| Licencia vigente al asignar | Backend | **NO IMPLEMENTADO** |
| Cadena continua de tramos | Auditoría `99_verificacion.sql` | **AUDITADO**, no impuesto |
