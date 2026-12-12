<div align="center">
  <img src="docs/assets/ado-final-banner.png" alt="ADO-FINAL · Base de Datos LIS" width="100%">
</div>

# ADO-FINAL — Base de datos PostgreSQL 18 + consola de datos

Sistema relacional para la operación de autotransporte de pasajeros: **30 tablas**, **7 módulos**,
**restricciones nativas sin triggers ni funciones PL/pgSQL**, datos operativos consistentes,
API REST, consola web con diagrama entidad-relación interactivo y administración con DBeaver.

## Índice

| # | Sección | Qué encontrarás |
|---|---|---|
| 1 | [Estado del proyecto](#estado-del-proyecto) | Qué está verificado y qué queda fuera de alcance |
| 2 | [Inicio rápido](#inicio-rápido) | Comandos para levantar la base, la API y las pruebas |
| 3 | [Docker: cómo usarlo](#docker-cómo-usarlo) | Comandos del contenedor, volumen y límites |
| 4 | [Despliegue](#despliegue) | Local, otro equipo y checklist de producción |
| 5 | [Credenciales](#credenciales) | Usuarios y contraseñas del entorno local |
| 6 | [Arquitectura](#arquitectura) | Diagrama de componentes y stack técnico |
| 7 | [Los 7 módulos](#los-7-módulos) | Tablas por dominio funcional |
| 8 | [API REST (resumen)](#api-rest-resumen) | Endpoints principales |
| 9 | [Documentación](#documentación) | Índice completo de la documentación |
| 10 | [Nota sobre el alcance](#nota-sobre-el-alcance) | Limitaciones y avisos |

**Enlaces directos:** [Consola web](http://127.0.0.1:8090/app/) ·
[Swagger](http://127.0.0.1:8090/docs) · [Portal de documentación](http://127.0.0.1:8095/) ·
[ERD global](docs/erd/ado_full.svg) · [Guía de DBeaver](docs/07-user-guides/DBEAVER_USER_GUIDE.md) ·
[Índice de documentación](docs/DOCUMENTATION_INDEX.md)

## Estado del proyecto

| Componente | Estado | Evidencia |
|---|---|---|
| PostgreSQL 18 en Docker (puerto 5435) | **VERIFICADO** | `scripts/status-database.sh` |
| 30 tablas + 80 índices + 0 triggers | **VERIFICADO** | `/api/meta`, `99_verificacion.sql` |
| Carga de 3.6 M asientos y 3.9 M de disponibilidad | **VERIFICADO** | `evidencia/local/` |
| 53 reglas de integridad | **VERIFICADO** (53/53) | `99_verificacion.sql` |
| API REST Fastify + Swagger | **VERIFICADO** | `/docs` |
| Flujo reserva → pago → boleto → cancelación | **VERIFICADO** | `tests/run_tests.sh` |
| Pruebas HTTP positivas/negativas/concurrencia | **VERIFICADO** (23/23) | `evidencia/local/test_report.json` |
| Respaldo y restauración | **VERIFICADO** | `evidencia/local/restore.txt` |
| Persistencia tras reinicio | **VERIFICADO** | `evidencia/local/persistencia.txt` |
| Consola React Flow | **VERIFICADO** | `/app/` |
| Conexiones DBeaver | **CONFIGURADO** | `docs/07-user-guides/DBEAVER_USER_GUIDE.md` |
| Credenciales de producción | **NO EXISTEN** (entorno local; ver `docs/06-installation/PRODUCTION_SECRETS.md`) | — |
| Windows 10/11 | **SOPORTADO** con Docker Desktop + PowerShell (ver [Windows](#windows)) | `docs/06-installation/INSTALL_WINDOWS.md` |
| Arranque automático | **CONFIGURADO** con servicios systemd de usuario | `scripts/install-services.sh` |
| Evidencia de carga y pruebas | **VERIFICADO** | `evidencia/2026-12-11/resumen.md` |
| Facturación fiscal real (PAC/SAT) | **NO IMPLEMENTADO** (simulada, marcada como tal) | `docs/10-security/SECURITY_ARCHITECTURE.md` |

---

## Inicio rápido

```bash
# 1. Dependencias y contenedor PostgreSQL 18 (no toca tu clúster local del 5432)
./scripts/setup-local.sh

# 2. Esquema + datos + verificación (≈2 min)
./scripts/load_database.sh ado_final

# 3. Migraciones aditivas (índices, vistas, folios)
./scripts/migrate.sh

# 4. Roles de mínimo privilegio
./scripts/setup-security.sh

# 5. API + consola web  →  http://127.0.0.1:8090/app/
cd backend && npm install && npm run dev

# 6. Pruebas completas sobre base aislada
./tests/run_tests.sh

# 7. O todo de una vez (base + API + portal) y su estado
./scripts/start-all.sh
./scripts/status-all.sh
```

Abrir la administración gráfica:

```bash
./scripts/open-dbeaver.sh      # conexión "ADO-FINAL LOCAL" ya registrada
```

Credenciales locales: ver [Credenciales](#credenciales).

---

## Docker: cómo usarlo

El contenedor se define en `docker-compose.yml` (imagen oficial `postgres:18`, puerto
`127.0.0.1:5435`, volumen `ado_pgdata`, healthcheck con `pg_isready`).

### Ciclo de vida

```bash
# Levantar (crea red, volumen y contenedor)
docker compose --env-file ~/.config/ado/ado.env up -d

# Estado y salud
docker compose ps
docker inspect -f '{{.State.Health.Status}}' ado-postgres

# Logs en vivo
docker compose logs -f postgres

# Entrar a psql dentro del contenedor
docker compose exec postgres psql -U ado_admin -d ado_final

# Detener conservando los datos
docker compose stop

# Apagar y eliminar contenedor + red (el volumen se conserva)
docker compose down
```

> **Destructivo:** `docker compose down -v` elimina el volumen `ado_pgdata` y con él **todos los
datos**. Úsalo solo después de un respaldo verificado (`./scripts/backup-database.sh`).

### Qué configura el compose

| Aspecto | Valor |
|---|---|
| Imagen | `postgres:18` (versión fija) |
| Contenedor | `ado-postgres` |
| Puerto | `127.0.0.1:5435 → 5432` (solo loopback) |
| Volumen | `ado_pgdata → /var/lib/postgresql` (PG18 usa `PGDATA=/var/lib/postgresql/18/docker`) |
| Bases | `ado_final` y `ado_final_test` (creadas por `database/init/`) |
| Extensiones | `btree_gist`, `pg_stat_statements` |
| Zona horaria | `America/Mexico_City` |
| Memoria | `shared_buffers=256MB`, `work_mem=16MB`, `shm_size=256mb` |

### Cambiar el puerto

El puerto 5433 puede estar ocupado por otro proyecto. Edita `~/.config/ado/ado.env`:

```bash
ADO_DB_PORT=5436
```

y vuelve a levantar: `./scripts/start-database.sh`.

### Recrear el entorno desde cero

```bash
./scripts/backup-database.sh          # 1. respaldo
./scripts/stop-database.sh            # 2. detener
docker volume rm ado_pgdata           # 3. borrar datos (irreversible)
./scripts/setup-local.sh              # 4. contenedor limpio
./scripts/load_database.sh ado_final  # 5. esquema + datos (≈2 min)
./scripts/migrate.sh
```

---

## Despliegue

### 1. En este equipo (local)

Ya está desplegado. Para reproducirlo desde cero: [Inicio rápido](#inicio-rápido).
Servicios activos:

| Servicio | URL |
|---|---|
| PostgreSQL | `127.0.0.1:5435` |
| API + consola | `http://127.0.0.1:8090/app/` |
| Swagger | `http://127.0.0.1:8090/docs` |
| Portal de documentación | `http://127.0.0.1:8095/` |

### 2. En otro equipo Linux

```bash
git clone https://github.com/bryan44b/ADO-FINAL.git
cd ADO-FINAL
./scripts/setup-local.sh          # genera ~/.config/ado/ado.env y levanta PostgreSQL
./scripts/load_database.sh ado_final
./scripts/migrate.sh
./scripts/setup-security.sh

cd backend && npm ci && npm run build
cd ../frontend && npm ci && npm run build    # genera backend/web
cd ../backend && npm start                    # API en 127.0.0.1:8090
```

Para dejarlo como servicio del sistema (`~/.config/systemd/user/ado-api.service`):

```ini
[Unit]
Description=ADO-FINAL API
After=network.target docker.service

[Service]
WorkingDirectory=%h/Projects/ADO-FINAL/backend
EnvironmentFile=%h/.config/ado/ado.env
Environment=NODE_ENV=production
ExecStart=/usr/bin/node dist/server.js
Restart=on-failure

[Install]
WantedBy=default.target
```

```bash
systemctl --user daemon-reload
systemctl --user enable --now ado-api
```

### 3. Windows

La base, la API y la consola son idénticas; los scripts Bash se sustituyen por PowerShell.

```powershell
# Requisitos: Docker Desktop (contenedores Linux), cliente PostgreSQL 18, Node.js 20+
pwsh -File scripts\windows\ado.ps1 setup
pwsh -File scripts\windows\ado.ps1 load
pwsh -File scripts\windows\ado.ps1 migrate
pwsh -File scripts\windows\ado.ps1 healthcheck

cd backend; npm install; npm run dev     # http://127.0.0.1:8090/app/
```

| Linux | Windows |
|---|---|
| `scripts/*.sh` | `scripts\windows\ado.ps1 <acción>` |
| `~/.config/ado/ado.env` | `%USERPROFILE%\.config\ado\ado.env` |
| `tests/run_tests.sh` | Git Bash, o `node tests\api\run.mjs` |
| LF | `.gitattributes` fuerza CRLF solo en `.ps1`/`.bat` |

Guía completa, con problemas frecuentes y desinstalación:
[`docs/06-installation/INSTALL_WINDOWS.md`](docs/06-installation/INSTALL_WINDOWS.md).

### 4. Checklist antes de exponerlo fuera de `127.0.0.1`

1. **Contraseñas nuevas** por entorno (nunca las de este README).
2. `ssl=on` en PostgreSQL y `hostssl` en `pg_hba.conf`.
3. Superusuario deshabilitado; la API usa un rol con `LOGIN` y solo DML.
4. Reverse proxy con TLS para la API (Caddy/Nginx) y `ADO_API_KEY` o JWT.
5. Respaldos cifrados y fuera del host; probar la restauración.
6. Monitoreo de `pg_stat_activity`, bloqueos y espacio.

Detalle en [`docs/06-installation/PRODUCTION_SECRETS.md`](docs/06-installation/PRODUCTION_SECRETS.md)
y [`docs/10-security/SECURITY_ARCHITECTURE.md`](docs/10-security/SECURITY_ARCHITECTURE.md).
**No existe un entorno de producción en este proyecto**; estas credenciales son solo locales.

---

## Credenciales

> 🔐 **Las contraseñas no se versionan.** Se generan al ejecutar `./scripts/setup-local.sh` y
> viven en `~/.config/ado/ado.env` (permisos `600`, fuera de Git). Cada instalación tiene las
> suyas. La base escucha únicamente en `127.0.0.1:5435` con datos sintéticos.

| Conexión DBeaver | Usuario | Contraseña | Permisos |
|---|---|---|---|
| **ADO-FINAL LOCAL** | `ado_admin` | `••••••••` (no versionada) | Administración (DDL y DML) |
| **ADO-FINAL READONLY** | `ado_readonly` | `••••••••` (no versionada) | Solo `SELECT` |

**Parámetros de conexión (ambas):**

| Campo | Valor |
|---|---|
| Host | `127.0.0.1` |
| Puerto | `5435` |
| Base de datos | `ado_final` |
| Esquema | `public` |
| SSL | desactivado (loopback) |
| URL JDBC | `jdbc:postgresql://127.0.0.1:5435/ado_final` |

### Cómo obtenerlas y rotarlas

```bash
# Ver las contraseñas de esta instalación
grep -E 'POSTGRES_PASSWORD|ADO_READONLY_PASSWORD' ~/.config/ado/ado.env

# Rotación automatizada (actualiza roles, ~/.config/ado/ado.env y backend/.env)
./scripts/rotate-credentials.sh
./scripts/rotate-credentials.sh --only readonly
./scripts/rotate-credentials.sh --restart-api   # además reinicia la API
```

DBeaver pedirá la contraseña una vez; si marcas *Save Password* la guarda cifrada en su workspace.

---

## Arquitectura

```mermaid
flowchart LR
  U[Usuario / Analista] -->|HTTP| W[Consola React + React Flow]
  U -->|JDBC| D[DBeaver]
  W -->|/api| A[API Fastify + TypeScript]
  A -->|pg, consultas parametrizadas| P[(PostgreSQL 18<br/>ado_final)]
  A -->|TEMPLATE| T[(ado_final_test)]
  S[Scripts Bash] -->|psql, pg_dump| P
  P -->|pg_dump -Fc| B[backups/*.dump]
```

- **Base:** `ado_final` (producción local) y `ado_final_test` (pruebas, clonada por `TEMPLATE`).
- **Backend:** Node.js + TypeScript + Fastify, pool `pg`, validación Zod, rate limit, Swagger.
- **Frontend:** React 19 + Vite + `@xyflow/react`, servido por el backend en `/app/`.
- **Administración:** DBeaver Community (conexiones `ADO-FINAL LOCAL` y `ADO-FINAL READONLY`).
- **Secretos:** solo en `~/.config/ado/ado.env`; nunca en el repositorio.

---

## Los 7 módulos

| # | Módulo | Tablas |
|---|---|---|
| 01 | Geografía, rutas y terminales | `estado`, `ciudad`, `terminal`, `ruta`, `tramo` |
| 02 | Flota, corridas y asientos | `marca`, `amenidad`, `marca_amenidad`, `autobus`, `corrida`, `asiento`, `disponibilidad` |
| 03 | Personal y conductores | `empleado`, `conductor`, `corrida_conductor` |
| 04 | Tarifas y descuentos | `tipo_tarifa`, `categoria_pasajero`, `tarifa` |
| 05 | Clientes y monedero | `cliente`, `cuenta`, `saldo_max` |
| 06 | Facturación | `contribuyente`, `factura` |
| 07 | Venta, boletos y ledger | `carrito_reservacion`, `detalle_carrito`, `detalle_disponibilidad`, `pago`, `boleto`, `cancelacion`, `detalle_saldo_max` |

Diagrama completo: [`docs/erd/ado_full.svg`](docs/erd/ado_full.svg) ·
[PNG](docs/erd/ado_full.png) · [PDF](docs/erd/ado_full.pdf) ·
[Mermaid](docs/erd/ado_full.mermaid) · [DBML](docs/erd/ado_full.dbml).

---

## API REST (resumen)

| Método | Ruta | Descripción |
|---|---|---|
| GET | `/api/health` | Estado de la API y de PostgreSQL |
| GET | `/api/meta` | Conteos, tamaño, versión, triggers |
| GET | `/api/terminales`, `/api/rutas`, `/api/pares` | Catálogo geográfico |
| GET | `/api/corridas?origen&destino&fecha` | Oferta vendible con asientos libres |
| GET | `/api/corridas/:id/asientos?origen&destino` | Mapa de asientos por tramo |
| GET | `/api/tarifas?origen&destino` | Tarifas vigentes |
| POST | `/api/reservaciones` | Bloqueo atómico de asientos y precio congelado |
| POST | `/api/pagos` | Pago idempotente por referencia |
| GET | `/api/boletos/:id` | Boleto con pasajero, corrida y asientos |
| POST | `/api/cancelaciones` | Cancelación con reembolso al monedero |
| GET | `/api/clientes/:id/historial` | Historial de compras |
| GET | `/api/monedero?cliente_id=` | Saldo y movimientos |
| POST | `/api/facturas` | Factura **simulada** (no timbrada) |
| GET | `/api/admin/reportes` | Ingresos, ocupación, cancelaciones |
| GET | `/api/tablas`, `/api/tablas/:t` | Explorador de solo lectura |
| POST | `/api/sql` | Consola SELECT/WITH, solo lectura |

Documentación interactiva: `http://127.0.0.1:8090/docs`.

---

## Documentación

Empieza por [`docs/DOCUMENTATION_INDEX.md`](docs/DOCUMENTATION_INDEX.md).
La evidencia de carga y pruebas está en [`evidencia/README.md`](evidencia/README.md).
Incluye arquitectura, diccionario de datos generado del catálogo, reglas de negocio,
ADR, seguridad, rendimiento medido, runbook, respaldo/recuperación y reporte final.

Estado del proyecto y decisiones: [`PROJECT_STATE.md`](PROJECT_STATE.md).

---

## Nota sobre el alcance

Este repositorio es un proyecto académico de ingeniería de bases de datos. **No** es un sistema
oficial de ADO ni una implementación autorizada de su infraestructura. La facturación es
**simulada**: no se emiten CFDI válidos ante el SAT ni se integra un PAC autorizado.
Los datos de clientes, empleados y pagos son sintéticos.
