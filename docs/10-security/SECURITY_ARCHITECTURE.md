# Arquitectura de seguridad — ADO-FINAL

> Estado real del entorno local verificado. Lo no implementado se declara como tal.

## 1. Superficie expuesta

| Componente | Escucha | Exposición |
|---|---|---|
| PostgreSQL | `127.0.0.1:5435` | Solo loopback |
| API | `127.0.0.1:8090` | Solo loopback |
| Consola web | `/app/` (mismo puerto) | Solo loopback |
| DBeaver | Cliente local | — |

No hay ningún puerto publicado en `0.0.0.0`. Verificado con `ss -ltnp`.

## 2. Autenticación de base de datos

- `password_encryption = scram-sha-256` (verificado).
- `pg_hba.conf`: `host all all all scram-sha-256`; no hay `trust` para TCP.
- Contraseña generada con `openssl rand` (28 caracteres) en `~/.config/ado/ado.env` (`600`).
- **No** se guardan credenciales en el repositorio ni en `docker-compose.yml` (usa `${POSTGRES_PASSWORD}`).

## 3. Roles de mínimo privilegio

Creados por `database/security/roles.sql`:

| Rol | Atributos | Privilegios |
|---|---|---|
| `ado_owner` | NOLOGIN | Dueño del esquema `public` |
| `ado_migrator` | NOLOGIN | `CREATE` en `public` (DDL) |
| `ado_backend` | NOLOGIN | `SELECT/INSERT/UPDATE/DELETE`; sin DDL; `DELETE` revocado en tablas financieras |
| `ado_readonly` | LOGIN | Solo `SELECT` |
| `ado_auditor` | NOLOGIN | Lectura de `ado_meta` y vistas |
| `ado_backup` | NOLOGIN | Lectura para `pg_dump` |

Comprobado:

```
$ psql -U ado_readonly -c "SELECT count(*) FROM cliente;"     → 2000
$ psql -U ado_readonly -c "INSERT INTO estado …"              → ERROR: permission denied for table estado
```

Además se revocó `UPDATE (uuid_sat, folio_factura, total)` y `DELETE` sobre
`factura`, `boleto`, `pago`, `cancelacion`, `detalle_saldo_max` al rol `ado_backend`
(defensa en profundidad; el rol de la API en local es `ado_admin`).

## 4. Seguridad de la API

| Control | Implementación |
|---|---|
| Inyección SQL | Consultas parametrizadas `$1…$n`; identificadores validados contra `pg_catalog` y entrecomillados |
| Validación de entrada | Zod en todas las rutas; rechazo con 400 y detalle por campo |
| Autorización opcional | `X-API-Key` cuando `ADO_API_KEY` está definida (no definida en local) |
| Consola SQL | Solo `SELECT`/`WITH`, una sentencia, `READ ONLY`, timeout 5 s, 500 filas |
| Rate limiting | 120 req/min global |
| CORS | Solo `127.0.0.1:5173` / `localhost:5173` |
| Trazabilidad | `request_id` en respuesta y logs |
| Errores | No se filtran planes SQL ni rutas internas; SQLSTATE traducido |
| Secretos | El backend no devuelve hashes ni credenciales |

Pruebas: `TC-018` (inyección en query string), `TC-019`, `TC-020` (consola SQL).

## 5. Datos personales y secretos

| Dato | Tabla | Clasificación | Control actual |
|---|---|---|---|
| Correo, celular | `cliente` | Personal | Acceso restringido por rol; no se expone en reportes agregados |
| Nombre, apellidos | `cuenta`, `detalle_carrito` | Personal | Igual |
| `password_hash`, `nip_hash` | `cuenta`, `saldo_max` | Secreto | Nunca se seleccionan en la API |
| RFC, razón social | `contribuyente`, `factura` | Fiscal | Solo en endpoints de facturación |
| Número de tarjeta / CVV | — | **No almacenado** | No existe columna; el pago es simulado |

## 6. Lo que **no** está implementado

| Control | Estado | Riesgo |
|---|---|---|
| TLS en PostgreSQL | **NO** (`ssl=off`) | Aceptable en loopback; obligatorio si se expone |
| TLS en la API | **NO** | Igual |
| Autenticación de clientes (login) | **NO** | La API no distingue identidad de cliente |
| MFA / rotación de secretos | **NO** | Operación manual |
| Auditoría de accesos (`pgaudit`) | **NO** | Solo `pg_stat_activity` y logs |
| Cifrado en reposo | **NO** | Depende del cifrado de disco del host |
| RLS (Row Level Security) | **NO** | No hay multi-tenant que lo justifique |

## 7. Recomendaciones para producción

1. `ssl=on` con certificados válidos y `hostssl` en `pg_hba.conf`.
2. API detrás de reverse proxy con TLS y autenticación JWT/Argon2id.
3. `pgaudit` para operaciones sobre `factura`, `pago` y `detalle_saldo_max`.
4. Rotación de contraseñas y uso de un gestor de secretos (Vault/SOPS).
5. Backups cifrados (`gpg`/`age`) y almacenados fuera del host.
6. Alertas sobre `pg_stat_activity` y `pg_blocking_pids`.

## 8. Cumplimiento

No se declara cumplimiento de ISO 27001, PCI-DSS ni LFPDPPP: no hubo auditoría formal.
Lo documentado es un conjunto de **controles técnicos razonables**, no una certificación.
