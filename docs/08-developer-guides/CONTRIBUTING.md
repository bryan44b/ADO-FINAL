# Contribuir — ADO-FINAL

## 1. Preparación

```bash
git clone https://github.com/bryan44b/ADO-FINAL.git
cd ADO-FINAL
git switch -c feature/mi-cambio
./scripts/setup-local.sh
./scripts/load_database.sh ado_final
```

## 2. Reglas del proyecto

1. **No** introducir triggers ni funciones PL/pgSQL sin un ADR aprobado.
2. **No** modificar las 30 tablas originales de forma incompatible.
3. Migraciones **aditivas** e idempotentes, registradas en `database/migrations/`.
4. Importes siempre `NUMERIC(10,2)`.
5. Consultas parametrizadas; nunca concatenar entrada de usuario.
6. Secretos fuera del repositorio (`~/.config/ado/ado.env`).
7. Las reglas multi-fila se implementan en transacción, no en `CHECK`.

## 3. Antes de abrir un pull request

```bash
./scripts/healthcheck.sh
./tests/run_tests.sh
cd backend && npm run typecheck
cd ../frontend && npx tsc --noEmit && npm run build
node database/scripts/generate_docs.mjs      # si cambió el esquema
git status                                    # sin secretos ni artefactos
```

Criterios: 53/53 de integridad, 23/23 HTTP, sin secretos, documentación actualizada.

## 4. Estilo de commits

```
feat(api): pago idempotente por referencia
fix(db): índice faltante en disponibilidad.tramo_id
test: concurrencia de dos compradores por asiento
docs: diccionario de datos generado del catálogo
```

Cuerpo del commit: **por qué** se hizo, no solo qué.

## 5. Reportar un problema

Incluye:

- Salida de `./scripts/status-database.sh`.
- Consulta o petición que falla.
- SQLSTATE / `code` de la respuesta.
- `request_id` de la API.
- Versión de PostgreSQL (`SHOW server_version;`).

## 6. No incluir

- Contraseñas, `.env`, `backups/*.dump`, `node_modules`.
- Datos personales reales.
- Cambios que rompan las 30 tablas sin migración documentada.
