# E2E Test Infra: ADO-FINAL

## Test Philosophy
- **Opaque-box, requirement-driven verification**: Every test case is derived from `ORIGINAL_REQUEST.md` (`R1`–`R5`), `REPORTE_CORROBORACION_WEB.md`, `PROJECT.md` (`F1`–`F14`), and the native DDL contract in `00_ado_database.sql`. Tests assert externally observable database invariants, transactional state transitions, and constraint rejection diagnostics without relying on internal script structure or helper triggers.
- **Zero-trigger enforcement**: PostgreSQL 18.6 native constraints (`CHECK`, `UNIQUE`, `FOREIGN KEY`, partial unique indexes, `EXCLUDE USING gist`, and composite subtype foreign keys) enforce integrity natively. The suite verifies `0` non-internal triggers (`pg_trigger`) and `0` user trigger functions (`pg_proc`) in `public`, and never creates any persistent functions or triggers.
- **Fail-loud assertions (`ON_ERROR_STOP=1`)**: Every operational and transactional check executes inside `DO $$ ... IF <violation> THEN RAISE EXCEPTION ... END IF; END $$;` blocks so any invariant violation immediately aborts execution and returns a non-zero exit code to `run_tests.ps1`.
- **Exact negative diagnostics (`GET STACKED DIAGNOSTICS`)**: Negative tests execute inside nested PL/pgSQL `BEGIN ... EXCEPTION` subtransactions and verify both `RETURNED_SQLSTATE` and `CONSTRAINT_NAME` (or `TABLE_NAME` + `COLUMN_NAME` for `23502` `NOT NULL`, and `RETURNED_SQLSTATE = '428C9'` for `GENERATED ALWAYS` columns per PG 18.6 behavior), preventing false passes from catch-all handlers or constraint masking traps.
- **Zero persistent mutation (`ROLLBACK` + pre/post count audit)**: All test scripts wrap DML inside `BEGIN; ... ROLLBACK;` (with `SAVEPOINT`s where needed), and `tests/run_tests.ps1` compares pre-test and post-test row counts across 14 core tables to guarantee zero persistent side effects.
- **Dual-mode operability (`PRE_M4` vs `FULL`)**:
  - `PRE_M4` mode (`ado_test_e2e` loaded through Stage 5 `contribuyente.sql`): validates all real Stage 1–5 data (`F1`–`F7`, `F9`) and seeds a `ROLLBACK`-scoped synthetic Stage 6 + cutoff + clean-window (`2027-03-01..2027-03-31`) tariff fixture inside `01_e2e_operativo.sql` so operational queries run genuinely against realistic rows without modifying the database.
  - `FULL` mode (`ado_final` loaded through Stage 6/7): strictly rejects empty Stage 6 / `factura` tables, inserts **zero** synthetic rows in `01_e2e_operativo.sql`, and asserts every business rule across the complete production dataset (`2,000` invoices, `93,947+` runs, `25,200` tariffs, `840` wallets, `394` terminals).

## Feature Inventory
Every feature `F1`–`F14` from `PROJECT.md` (and `F1`–`F7` from `SCOPE.md`) is mapped across 4 tiers + negative matrix (`203` documented test cases, exceeding the minimum `11 * 14 + max(5, 14/2) = 161` threshold):

| Feature | Requirement | Tier 1 (Functional >=5) | Tier 2 (BVA / Edge >=5) | Tier 3 (Pairwise Cross-Feature) | Tier 4 / Negative Coverage | Script(s) |
|---|---|---|---|---|---|---|
| `F1` (`R5-Web`) | Web catalog corroboration (4 brands, 18 amenities, 33 links, 9 passenger categories, 6 tariff types, 5 payment methods) | `T1-F1-01..05` (5) | `T2-F1-01..05` (5) | `T3-02`, `T3-09` | `T4-02`, `NEG-02` | `01`, `02`, `03` |
| `F2` (`R4-DDL`) | Native PostgreSQL constraints #1–#14, `btree_gist`, 30 tables, 0 triggers | `T1-F2-01..05` (5) | `T2-F2-01..05` (5) | `T3-08` | `NEG-01..NEG-32` | `01`, `03` |
| `F3` (`R2-IDs`) | Explicit PK IDs & `setval` sync (`marca`, `amenidad`, `autobus`, all 24 `IDENTITY` tables) | `T1-F3-01..05` (5) | `T2-F3-01..05` (5) | `T3-08` | `T4-05`, `T4-06` | `01`, `02` |
| `F4` (`R2-LoadOrder`) | Table 22 (`carrito_reservacion`) vs Table 27 (`factura`) load order & FK integrity | `T1-F4-01..05` (5) | `T2-F4-01..05` (5) | `T3-05` | `T4-01`, `NEG-33..37` | `01`, `02`, `03` |
| `F5` (`R3-Wallet`) | `saldo_max` vigencias, `detalle_saldo_max` `abono`/`cargo` ledger, `'saldo_max'` payment, `'abonado'` refund | `T1-F5-01..05` (5) | `T2-F5-01..05` (5) | `T3-03`, `T3-04` | `T4-01`, `T4-06`, `NEG-17`, `NEG-26..28` | `01`, `02`, `03` |
| `F6` (`R3-Staff`) | `'mecanico'` staffing, proportional 394-terminal distribution, synced `conductor`, NOM-087 (`>300` min `relevo`, rest) | `T1-F6-01..05` (5) | `T2-F6-01..05` (5) | `T3-01`, `T3-07`, `T3-08` | `T4-03`, `NEG-08`, `NEG-29..31` | `01`, `02`, `03` |
| `F7` (`R3-Identity`) | Alignment across `cliente` (2,000), `cuenta` (1,400), `contribuyente` (50: 45 PF / 5 PM) | `T1-F7-01..05` (5) | `T2-F7-01..05` (5) | `T3-05` | `T4-01`, `T4-06`, `NEG-13..16`, `NEG-20..22` | `01`, `02`, `03` |
| `F8` (`R1-Cutoff`) | Cutoff `2026-12-14 18:00:00`, `corrida` range `2026-12-14..2027-02-28`, all states & `100%/80%/50%` refund tiers | `T1-F8-01..05` (5) | `T2-F8-01..05` (5) | `T3-01`, `T3-04` | `T4-03`, `T4-06`, `NEG-39` | `01`, `02`, `03` |
| `F9` (`R1-48Terms`) | 394 terminals: 346 active vs 48 unverified terminals with `0` routes, `0` tramos, `0` runs, `0` staff | `T1-F9-01..05` (5) | `T2-F9-01..05` (5) | `T3-07` | `T4-06` | `01` |
| `F10` (`R2-Tariffs`) | `25,200` tariffs, `0` sub-tramos `>` full route, `0` `A->B`/`B->A` asymmetries `>1.5x`, brand hierarchy, GiST no-overlap | `T1-F10-01..05` (5) | `T2-F10-01..05` (5) | `T3-02`, `T3-09` | `T4-06`, `NEG-09..12` | `01`, `02`, `03` |
| `F11` (`R2-Sales`) | `FAC-000001..FAC-002000`, `0` orphans, 90-day window, `uuid_sat`, `seguro=TRUE` surcharge, expired carts, `'cambiado'` | `T1-F11-01..05` (5) | `T2-F11-01..05` (5) | `T3-02`, `T3-03`, `T3-05`, `T3-06`, `T3-10` | `T4-01`, `T4-02`, `T4-04`, `NEG-18..19`, `NEG-23..25` | `01`, `02`, `03` |
| `F12` (`R4-Verify`) | Bus 1h cleaning & `anden` 30m non-overlap, seat count match, `de_paso` zero oversell, `cupo`, totals match | `T1-F12-01..05` (5) | `T2-F12-01..05` (5) | `T3-06`, `T3-10` | `T4-02`, `T4-04`, `NEG-01`, `NEG-06..07` | `01`, `02`, `03` |
| `F13` (`R5-TestSuite`) | E2E suite structure (`01`, `02`, `03`), `PRE_M4` vs `FULL` guard, exact SQLSTATE+constraint checks, `ROLLBACK` isolation | `T1-F13-01..05` (5) | `T2-F13-01..05` (5) | `T3-11` | `NEG-01..NEG-45` | `01`, `02`, `03`, `run_tests.ps1` |
| `F14` (`R5-ExecPub`) | Runner (`run_tests.ps1`): `0` trigger gate, ordered run, pre/post row-count diff, `ON_ERROR_STOP=1`, `-Mode` enforcement | `T1-F14-01..05` (5) | `T2-F14-01..05` (5) | `T3-12` | Exit-code & mutation checks | `run_tests.ps1` |

### Case Totals
- **Tier 1 (Category-Partition Functional)**: `14 features x 5 = 70` test cases (`T1-F1-01`..`T1-F14-05`).
- **Tier 2 (Boundary Value Analysis & Edge Cases)**: `14 features x 5 = 70` test cases (`T2-F1-01`..`T2-F14-05`).
- **Tier 3 (Pairwise Cross-Feature Combinations)**: `12` cross-module test cases (`T3-01`..`T3-12`).
- **Tier 4 (Real-World ADO Bus Domain Scenarios)**: `6` end-to-end scenarios (`T4-01`..`T4-06`).
- **Negative Constraint & Integrity Matrix**: `45` targeted negative probes (`NEG-01`..`NEG-45`, covering all 14 R4 rules + core FK/NOT NULL/CHECK + `0`-trigger / `0`-function gate).
- **Grand Total**: **203** documented test cases (`>= 161` required).

## Test Architecture
1. **`tests/01_e2e_operativo.sql`** — Operational & cross-table invariant verification (`BEGIN; ... ROLLBACK;`).
   - Reads `:e2e_mode` (`'auto'`, `'full'`, `'pre_m4'`; defaults to `'auto'`).
   - Detects whether `factura` and Stage 6 (`carrito_reservacion`..`detalle_saldo_max`) are empty.
   - Fails immediately if `e2e_mode = 'full'` and Stage 6/`factura` are empty.
   - In `PRE_M4` (`auto`/`pre_m4` with empty Stage 6), seeds a `ROLLBACK`-scoped synthetic fixture (`5` runs across cutoff `2026-12-14 18:00:00`, clean-window `2027-03-01..2027-03-31` tariffs, `factura`, `carrito_reservacion`..`detalle_saldo_max`) so every operational query executes genuinely.
   - In `FULL` (`ado_final`), inserts **zero** synthetic rows and asserts all invariants across the complete production dataset.
   - Uses performance-safe queries (`JOIN LATERAL` / targeted aggregates) over `disponibilidad` (~3.97M rows).
2. **`tests/02_e2e_transaccional.sql`** — Live transactional workflows (`BEGIN; ... ROLLBACK;` with `SAVEPOINT`s).
   - Works identically on both `ado_test_e2e` (Stage 1–5) and `ado_final` (M5) with zero hardcoded brittle PKs.
   - Selects valid parent rows dynamically via CTEs, uses `DEFAULT`/`RETURNING` for `IDENTITY` PKs and `'FAC-E2E-...'`/`'BOL-E2E-...'` keys, and validates every post-DML invariant via `DO $$ ... RAISE EXCEPTION`.
3. **`tests/03_pruebas_negativas.sql`** — Negative constraint & schema verification (`BEGIN; ... ROLLBACK;`).
   - Confirms `0` non-internal triggers (`pg_trigger`), `0` user trigger functions (`pg_proc`), and `btree_gist` extension installed.
   - Executes 45 negative probes inside PL/pgSQL `BEGIN ... EXCEPTION` subtransactions with `GET STACKED DIAGNOSTICS` validating exact `RETURNED_SQLSTATE` and `CONSTRAINT_NAME` (or `TABLE_NAME`/`COLUMN_NAME` for `23502`, and `428C9` for `conductor.tipo_empleado` generated column), plus boundary-pass confirmations.
4. **`tests/run_tests.ps1`** — Automated PowerShell runner (`-Database`, `-HostName` / `[Alias('DbHost')]`, `-Port`, `-User`, `-Password`, `-Mode Auto|Full|PreM4`, `-PsqlPath`).
   - Enforces `-Mode Full` automatically when `-Database ado_final` and `-Mode Auto`.
   - Pre-check: verifies `0` non-internal triggers and `0` trigger functions in `public`.
   - Captures pre-test row counts across 14 core tables (`corrida`, `disponibilidad`, `carrito_reservacion`, `detalle_carrito`, `pago`, `factura`, `boleto`, `cancelacion`, `saldo_max`, `detalle_saldo_max`, `empleado`, `conductor`, `cliente`, `tarifa`).
   - Executes `01_e2e_operativo.sql`, `02_e2e_transaccional.sql`, `03_pruebas_negativas.sql` with `psql -X -v ON_ERROR_STOP=1`.
   - Captures post-test row counts and fails if any table differs by even 1 row.
   - Restores `$env:PGPASSWORD` and `$env:PGCLIENTENCODING` in `finally`.

## Real-World Application Scenarios (Tier 4)
1. **`T4-01` — Web Multi-Passenger Purchase, `seguro=TRUE`, `INAPAM` Cupo, `saldo_max` Split Payment, CFDI `factura` & Partial Cancellation**: Customer with `cuenta` + active `saldo_max` + `contribuyente` locks 2 seats (`Adulto` with `seguro=TRUE`, `INAPAM` within `cupo_por_corrida=2`) + `Infante` (`ocupa_asiento=FALSE`), recovers from a `'rechazado'` card attempt (`referencia IS NULL`), completes split `'saldo_max'` + `'tarjeta_debito'` payment, generates CFDI `factura` (`subtotal + impuestos = total`, `uuid_sat`), issues 3 tickets, reconciles `'cargo'` in `detalle_saldo_max`, then cancels 1 eligible `Tarifa Regular` ticket (`>=24h` -> `100%`, `'abonado'`), releasing the seat to `'libre'` and crediting `'abono'` to `saldo_max.saldo`.
2. **`T4-02` — Multi-Tramo `de_paso` Disjoint Segment Reuse (`A->B` + `B->C`, `A->C` Blocked) & Taquilla Split Payment**: On a `de_paso` 2-tramo route (`A->B->C`), Passenger 1 books `A->B` on Seat 1 and Passenger 2 books `B->C` on the exact same Seat 1 via taquilla split payment (`efectivo` + `tarjeta_debito`), while verifying `A->C` on Seat 1 is unavailable because tramo 1 is `'vendido'`.
3. **`T4-03` — Long-Haul NOM-087 Run Dispatch & Cutoff Lifecycle (`2026-12-14 18:00:00`)**: Schedules a `>300`-minute run (`puerta = (anden+3)/4`), assigns `'titular'` + `'relevo'` active drivers (`conductor.estado_actual`), verifies bus cleaning gap and driver rest gap (`dur + 8h`), and verifies state consistency across `finalizada`, `en_ruta`, `abordando`, `programada`, and `cancelada`.
4. **`T4-04` — Ticket Exchange (`cambiado` -> `boleto_reemplazado_id`) & Cart Expiration Cleanup**: Exchanges a `Tarifa Regular` ticket from a `de_paso` run to a second run (releasing the original tramo seat to `'libre'`, linking `boleto_reemplazado_id`, excluding `'cambiado'` price from `carrito.total`), while a second pending cart hits `expira_en = fecha_creacion + 2 hours` and transitions to `'expirado'` with `'cancelado'` details and released `'libre'` seats (`bloqueo_expira = NULL`).
5. **`T4-05` — New Customer Registration, Wallet Boundary & Sequence Synchronization (`setval`)**: Registers a brand-new `cliente`, `cuenta`, `saldo_max` (`fecha_vigencia = fecha_creacion::date` boundary), and `contribuyente` using `DEFAULT`/`RETURNING`, verifying `nextval` advances cleanly above prior `MAX(id)` across `marca`, `amenidad`, `autobus`, `cliente`, `cuenta`, `saldo_max`, and `contribuyente`.
6. **`T4-06` — Fleet, 48 Unused Terminals, Tariff Integrity & Saldo Max Audit Dashboard**: Single-pass operational audit verifying 394 terminals (`346` active / `48` zero-tramo/zero-run/zero-staff), proportional `mecanico` + `conductor` staffing, `2,000` non-orphan CFDI invoices in the 90-day window (`FULL` mode), `0` sub-tramo/asymmetry tariff anomalies, and `100%` `saldo_max` ledger reconciliation.

## Coverage Thresholds
- **Feature Coverage**: `100%` of `PROJECT.md` `F1`–`F14` and `SCOPE.md` `F1`–`F7` (`>= 5` Tier 1 + `>= 5` Tier 2 cases per feature, `>= 10` Tier 3 pairwise, `>= 5` Tier 4 scenarios, `>= 161` total cases).
- **Constraint Coverage**: `100%` of R4 native constraints `#1`–`#14` plus core FK (`23503`), NOT NULL (`23502`), and CHECK (`23514`) invariants verified by exact SQLSTATE and diagnostic metadata.
- **Trigger Prohibition**: `0` `CREATE TRIGGER` statements and `0` user trigger functions in PostgreSQL `public` schema.
- **Data Safety**: `0` persistent row count changes across all 30 tables after running the complete suite.
