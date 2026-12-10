# Test Readiness Report: ADO-FINAL (`M_E2E`)

**Status:** READY FOR M5 EXECUTION  
**Scope:** Milestone `M_E2E` — Independent Opaque-Box E2E & Negative Test Suite (`R1`–`R5`)  
**Target Engine:** PostgreSQL 18.6 (`host=localhost`, `port=5432`, `user=postgres`, `btree_gist`)

---

## 1. Suite Artifacts Delivered

| Artifact | Purpose | Isolation / Safety |
|---|---|---|
| `TEST_INFRA.md` | 4-Tier E2E test infrastructure & 203-case traceability matrix (`F1`–`F14`) | Documentation only |
| `tests/01_e2e_operativo.sql` | Operational & cross-table invariant verification (`R1`–`R4`) with `auto`/`full`/`pre_m4` mode guard | `BEGIN; ... ROLLBACK;` (0 persistent rows) |
| `tests/02_e2e_transaccional.sql` | 5 end-to-end transactional workflows (booking, split payment, CFDI, refund tiers, `de_paso` reuse, exchange, cart expiry, NOM-087, `setval`) | `BEGIN; ... ROLLBACK;` + `SAVEPOINT`s |
| `tests/03_pruebas_negativas.sql` | 65 negative probes & diagnostic checks (0 triggers gate + all 14 R4 rules + core FK/NOT NULL/CHECK) using `GET STACKED DIAGNOSTICS` | `BEGIN; ... ROLLBACK;` + PL/pgSQL subtransactions |
| `tests/run_tests.ps1` | PowerShell runner with 0-trigger pre-check, pre/post 14-table row-count snapshot, `ON_ERROR_STOP=1`, `-Mode Auto|Full|PreM4` | Enforces 0 mutations & restores `PGPASSWORD` |
| `TEST_READY.md` | Readiness & verification summary | Documentation only |

---

## 2. How to Run

### Against Pre-M4 Stage 1–5 Database (`ado_test_e2e` through `contribuyente.sql`)
```powershell
powershell -ExecutionPolicy Bypass -File .\tests\run_tests.ps1 -Database ado_test_e2e -Mode PreM4 -Password <tu_contraseña>
```

### Against Full M5 Production Database (`ado_final`, all 30 tables loaded)
```powershell
powershell -ExecutionPolicy Bypass -File .\tests\run_tests.ps1 -Database ado_final -Mode Full -Password <tu_contraseña>
```
*(Note: When `-Database ado_final` and `-Mode Auto`, `run_tests.ps1` automatically enforces `EffectiveMode: full` and rejects empty Stage 6 / `factura` tables.)*

---

## 3. Verified Execution Evidence (Isolated `ado_test_e2e`, Stage 1–5)

1. **PowerShell AST Parse (`tests/run_tests.ps1`)**: `0` syntax/parse errors.
2. **Zero Trigger / Function Gate**: `0` `CREATE TRIGGER` / `CREATE FUNCTION` statements across `C:\Users\52922\ADO-FINAL`; `0` triggers and `0` trigger functions in PostgreSQL `public` schema.
3. **`-Mode PreM4` Execution (`ado_test_e2e`)**: **PASS** (`EXIT_CODE=0`):
   - `00_precheck_zero_triggers`: **PASS** (`0 triggers / 0 funciones trigger`)
   - `01_e2e_operativo.sql`: **PASS** (`E2E_MODE=PRE_M4`, all operational & catalog assertions passed inside `ROLLBACK`)
   - `02_e2e_transaccional.sql`: **PASS** (Workflows 1–5 all passed inside `ROLLBACK`)
   - `03_pruebas_negativas.sql`: **PASS** (`65` negative probes & diagnostic checks verified with exact `RETURNED_SQLSTATE`, `CONSTRAINT_NAME`, `TABLE_NAME`, and `COLUMN_NAME`)
   - `99_postcheck_zero_mutations`: **PASS** (`14/14` monitored tables unchanged: `boleto=0`, `cancelacion=0`, `carrito_reservacion=0`, `cliente=2000`, `conductor=6915`, `corrida=93947`, `detalle_carrito=0`, `detalle_saldo_max=0`, `disponibilidad=3969413`, `empleado=11392`, `factura=0`, `pago=0`, `saldo_max=840`, `tarifa=25200`)
4. **`-Mode Full` Negative Mode-Guard Check (`ado_test_e2e`)**: **PASS** (correctly aborted with `EXIT_CODE=1`: `ERROR: FULL mode requested, but factura and Stage 6 tables are empty!`).
5. **Cleanup**: Scratch database `ado_test_e2e` dropped cleanly after verification.

---

## 4. Coverage Summary & M5 Handoff Notes

- **Documented Test Cases (`TEST_INFRA.md`)**: `203` total cases (`70` Tier 1 + `70` Tier 2 + `12` Tier 3 + `6` Tier 4 + `45` Negative matrix entries -> `65` runtime negative probes in `03_pruebas_negativas.sql`), covering `100%` of `F1`–`F14` and all `14` R4 native constraints.
- **Unchallenged Until M5 (`ado_final`)**: Full-dataset assertions in `01_e2e_operativo.sql` (`FULL` mode, `is_pre_m4 = FALSE`) covering M4's updated `2,000` real invoices (`FAC-000001..FAC-002000`), `93,947+` `corrida` cutoff states (`2026-12-14 18:00:00`), `25,200` corrected `tarifa` rows, and real `detalle_saldo_max` balances were validated structurally via `PRE_M4` synthetic fixtures and must be executed directly against `ado_final` in M5 (`-Mode Full`).
