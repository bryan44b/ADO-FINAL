# Guía del desarrollador — ADO-FINAL

## 1. Estructura del repositorio

```
ADO-FINAL/
├── 00_ado_database.sql        # esquema (30 tablas) + 0 triggers
├── 99_verificacion.sql        # 53 reglas cruzadas de integridad
├── cargar_ado.sql             # carga en 7 etapas
├── cargar_ado.ps1             # equivalente PowerShell
├── *.sql                      # 30 scripts de población
├── database/
│   ├── migrations/            # 001 índices · 002 vistas · 003 folios
│   ├── init/                  # creación de bases y extensiones
│   ├── security/roles.sql     # mínimo privilegio
│   ├── scripts/               # introspección y generadores
│   └── queries/               # consultas funcionales por módulo
├── backend/                   # Fastify + TypeScript + pg
│   ├── src/{routes,services}/
│   ├── public/erd.json        # esquema para React Flow
│   └── web/                   # build del frontend (servido en /app)
├── frontend/                  # React 19 + Vite + @xyflow/react
├── scripts/                   # ciclo de vida, carga, respaldo, DBeaver
├── tests/                     # SQL + API + rendimiento
├── docs/                      # documentación y diagramas
└── docker-compose.yml
```

## 2. Puesta en marcha

```bash
./scripts/setup-local.sh
./scripts/load_database.sh ado_final
./scripts/migrate.sh
cd backend && npm install && npm run dev
cd ../frontend && npm install && npm run dev   # proxy a :8090
```

## 3. Convenciones SQL del proyecto

- Nombres en `snake_case`; PK `<tabla>_id`; FK `<tabla>_id` o `<rol>_id`.
- Restricciones prefijadas: `pk_`, `fk_`, `uq_`, `ck_`, `ex_`.
- Importes siempre `NUMERIC(10,2)`; nunca `float`.
- Toda regla multi-fila va en transacción del backend, **nunca** en trigger.
- `ON_ERROR_STOP=1` en todos los scripts.
- Los scripts de datos usan transacción propia y `setval` al final si insertan IDs.

## 4. Cómo añadir una regla de negocio

1. ¿Afecta **una fila**? → `CHECK` en la tabla, con nombre `ck_<tabla>_<regla>`.
2. ¿Afecta **unicidad**? → `UNIQUE` o índice único parcial.
3. ¿Afecta **varias filas/tablas**? → transacción en `backend/src/services/`:
   - bloquear filas con `FOR UPDATE` en orden determinista,
   - validar, escribir, `COMMIT`,
   - devolver `HttpError(status, CODE, mensaje)`.
4. Añade el caso a `tests/api/run.mjs` o a `tests/0*.sql`.
5. Actualiza `99_verificacion.sql` si es una regla auditable.

## 5. Cómo crear una migración

```bash
cat > database/migrations/004_mi_cambio.sql <<'SQL'
BEGIN;
CREATE INDEX IF NOT EXISTS ix_… ON … (…);
COMMIT;
SQL
./scripts/migrate.sh
```

Reglas:

- **Aditiva** siempre que sea posible; nunca `DROP` de datos.
- Registrada automáticamente en `ado_meta.schema_migrations`.
- Idempotente (`IF NOT EXISTS`) para poder reaplicarse tras un fallo.

## 6. Frontend

- `frontend/src/components/Diagram.tsx` — React Flow, filtros y panel de detalle.
- `TableNode.tsx` — tarjeta de tabla con PK/FK.
- `Sale.tsx` — flujo reserva → pago.
- `Explorer.tsx`, `Reports.tsx`, `SqlConsole.tsx`.
- `npm run build` escribe en `backend/web` (servido por Fastify en `/app/`).
- Rutas con hash (`#reportes`) para enlazar vistas.

## 7. Backend

- `src/app.ts`: plugins (CORS, rate limit, Swagger, estáticos), manejo de errores y API key opcional.
- `src/db.ts`: pool, `withTransaction`, parser de fechas como texto.
- `src/services/booking.ts`: toda la lógica transaccional.
- `src/routes/*.ts`: validación Zod y consultas de lectura.
- Errores PostgreSQL se traducen: `23505 → 409 DUPLICADO`, `23P01 → 409 TRASLAPE`, etc.

## 8. Pruebas

```bash
./tests/run_tests.sh              # todo (recrea ado_final_test)
node tests/api/run.mjs http://127.0.0.1:8091
psql -d ado_final -f 99_verificacion.sql
psql -d ado_final -f tests/performance/explain.sql
```

## 9. Regenerar diagramas y documentación derivada

```bash
psql -X -tA -f database/scripts/introspect.sql > database/schema_snapshot.json
node database/scripts/generate_erd.mjs
node database/scripts/generate_docs.mjs
```

## 10. Flujo Git sugerido

```
main ← feature/postgresql-production
  feat(db): índices de integridad y rendimiento
  feat(api): reserva/pago idempotente
  feat(web): diagrama React Flow
  test: suites positivas, negativas y concurrencia
  docs: diccionario y arquitectura
```

Commits en imperativo, alcance entre paréntesis y cuerpo con el *porqué*. No se versionan secretos.

## 11. Deuda técnica conocida

| Tema | Impacto | Propuesta |
|---|---|---|
| `TIMESTAMP` sin zona | Ambigüedad si se opera en varias zonas | Migrar a `TIMESTAMPTZ` con ventana de mantenimiento |
| Sin autenticación de clientes | API local sin identidad | Argon2id + sesiones/JWT |
| Sin job de expiración | Asientos bloqueados hasta el siguiente pago | `systemd timer` + `scripts/expire_reservations.sh` |
| Facturación simulada | No válida fiscalmente | Integrar PAC |
| `99_verificacion.sql` no es una restricción | Detecta, no impide | Mantener como auditoría periódica |
