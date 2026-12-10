# Reporte de pruebas — ADO-FINAL

**Motor:** PostgreSQL 18.6 (x86_64-windows), base nueva `ado_final` (UTF8, `template0`)
**Corte operativo:** `2026-12-14 18:00:00`
**Fecha de ejecución:** 2026-12-10
**Triggers:** 0 (solo restricciones nativas)

Las pruebas se ejecutaron **después** de la corroboración contra `ado.com.mx` (ver `REPORTE_CORROBORACION_WEB.md`).

## 1. Carga limpia desde cero

```powershell
psql -U postgres -d postgres -c "DROP DATABASE ado_final WITH (FORCE);"
powershell -ExecutionPolicy Bypass -File .\cargar_ado.ps1 -CreateDatabase -Password <tu_contraseña>
```

Resultado: **éxito**, código de salida 0, **0 errores de SQL o de restricciones**, ~3.5 minutos. Bitácora completa: `evidencia/carga_ado_final.log`.

| Tabla | Filas | Tabla | Filas |
|---|---:|---|---:|
| estado | 16 | tipo_tarifa | 6 |
| ciudad | 310 | categoria_pasajero | 9 |
| terminal | 394 | tarifa | 25,200 |
| ruta | 5,516 | cliente | 2,000 |
| tramo | 5,890 | cuenta | 1,400 |
| marca | 4 | saldo_max | 840 |
| amenidad | 18 | contribuyente | 50 |
| marca_amenidad | 33 | factura | 2,000 |
| autobus | 8,500 | carrito_reservacion | 2,500 |
| corrida | 93,947 | detalle_carrito | 4,316 |
| asiento | 3,618,441 | detalle_disponibilidad | 5,271 |
| disponibilidad | 3,969,407 | pago | 2,621 |
| empleado | 11,392 | boleto | 4,180 |
| conductor | 6,915 | cancelacion | 412 |
| corrida_conductor | 142,135 | detalle_saldo_max | 428 |

Restricciones nativas en el esquema `public`: 30 PK, 40 FK, 26 UNIQUE, 57 CHECK, 1 EXCLUDE (más los NOT NULL), además de índices únicos parciales. **0 triggers y 0 funciones trigger.**

## 2. `99_verificacion.sql` — reglas entre tablas

53 reglas de negocio que cruzan tablas (las que, sin triggers, no pueden expresarse como `CHECK`). **Resultado: 53 de 53 reglas con 0 violaciones.**

| Grupo | Reglas |
|---|---|
| Operación y corte | rango 2026-12-14..2027-02-28; estados coherentes con el corte (`programada`, `abordando`, `en_ruta`, `finalizada`); sin traslape de autobús ni de conductor usando la duración de `tramo`; titular en toda corrida iniciada; licencias vigentes; `cupo_por_corrida` respetado |
| Tarifas | 0 sub-tramos más caros que la ruta completa; 0 asimetrías ida/vuelta > 1.5x |
| Ventas | carritos dentro de la ventana de 90 días; 0 carritos expirados con detalles `pendiente`; totales = suma de detalles; pagos = total; boletos ↔ disponibilidad `vendido` sin doble venta; boletos `usado`/`vigente` coherentes con el estado de su corrida; cambios marcados como `cambiado`; seguro con costo |
| Cancelaciones | todo boleto cancelado tiene cancelación y viceversa; ninguna posterior al corte; reembolso ≤ precio |
| Facturación | exactamente `FAC-000001`..`FAC-002000`; 0 huérfanas; 0 canceladas con boletos activos; `uuid_sat` en vigentes; RFC, cliente y total coherentes; factura posterior al pago |
| Saldo Max | cada `abonado` ↔ abono por el mismo monto; cada pago `saldo_max` aprobado ↔ cargo por el mismo monto; movimientos solo en el monedero del mismo cliente; saldo inicial implícito ≥ 0; monederos vigentes al corte |
| Personal e identidades | toda terminal con rutas tiene personal; existen mecánicos; todo empleado conductor tiene registro en `conductor`; correo del contribuyente principal = correo del cliente |

**Control de la prueba:** dentro de una transacción con `ROLLBACK` se inyectaron dos incoherencias (una corrida posterior al corte marcada `finalizada` y una factura cancelada con boletos vigentes). El script detectó 4 reglas en `FALLA` y abortó con `ERROR: 4 de 53 reglas con violaciones`, lo que confirma que la verificación no da falsos positivos de “OK”.

## 3. Suite de pruebas (`tests/run_tests.ps1 -Mode Full`)

```powershell
powershell -ExecutionPolicy Bypass -File .\tests\run_tests.ps1 -Database ado_final -Mode Full -Password <tu_contraseña>
```

| Paso | Resultado | Detalle |
|---|---|---|
| `00_precheck_zero_triggers` | PASS | 0 triggers / 0 funciones trigger |
| `01_e2e_operativo.sql` | PASS | invariantes operativas y entre tablas sobre el dataset completo |
| `02_e2e_transaccional.sql` | PASS | 5 flujos: compra con seguro; reembolsos 100/80/50 %; reutilización de asiento en tramos disjuntos (`de_paso`); expiración exacta de carrito a +2 h; NOM-087 y `setval` |
| `03_pruebas_negativas.sql` | PASS | 65 pruebas negativas: cada restricción nativa rechaza datos inválidos con el `SQLSTATE` y nombre de restricción esperados |
| `99_postcheck_zero_mutations` | PASS | 14/14 tablas sin cambios (todo corre en `ROLLBACK`) |

Bitácora completa: `evidencia/run_tests_full.log`.

## 4. Observaciones

- **Terminales sin corridas:** las 48 terminales sin rutas siguen sin corridas porque ninguna mostró corridas públicas verificables para 2026-12-14..2027-02-28 en `ado.com.mx` (ver reporte de corroboración). Como no tienen operación, tampoco tienen personal asignado; las 346 terminales con rutas sí tienen dotación proporcional.
- **Correos de contribuyentes:** 5 cuentas tienen un segundo contribuyente con correo corporativo de facturación distinto al del cliente (documentado en `contribuyente.sql`); el contribuyente principal de cada cuenta coincide con el cliente.
- **Saldo Max:** `saldo_max.saldo` = saldo inicial + abonos − cargos; el saldo inicial implícito es ≥ 0 en los 840 monederos.
