# Instalación con Docker Compose

## 1. Servicio

`docker-compose.yml` (raíz del repositorio):

| Aspecto | Valor |
|---|---|
| Imagen | `postgres:18` (versión fija, no `latest`) |
| Contenedor | `ado-postgres` |
| Puerto | `127.0.0.1:${ADO_DB_PORT:-5435}:5432` (solo loopback) |
| Volumen | `ado_pgdata → /var/lib/postgresql` (PG18 usa `PGDATA=/var/lib/postgresql/18/docker`) |
| Init | `database/init/01_databases.sql` (crea `ado_final_test`, extensiones) |
| Zona horaria | `America/Mexico_City` |
| Extensiones | `btree_gist`, `pg_stat_statements` (precargada) |
| Memoria | `shared_buffers=256MB`, `work_mem=16MB`, `shm_size=256mb` |
| Healthcheck | `pg_isready` cada 5 s, 20 reintentos |

## 2. Uso

```bash
# Variables (una sola vez)
./scripts/setup-local.sh

# Ciclo de vida
./scripts/start-database.sh
./scripts/status-database.sh
./scripts/stop-database.sh
```

Equivalente manual:

```bash
docker compose --env-file ~/.config/ado/ado.env up -d
docker inspect -f '{{.State.Health.Status}}' ado-postgres
```

## 3. Carga de datos

El contenedor **no** carga los datos automáticamente: el entrypoint solo crea las bases y extensiones.
La carga se hace con el cliente `psql` del host (o con `docker exec`):

```bash
./scripts/load_database.sh ado_final
# o
docker exec -i ado-postgres psql -U ado_admin -d ado_final -v ON_ERROR_STOP=1 -f - < cargar_ado.sql
```

## 4. Persistencia

- El volumen `ado_pgdata` sobrevive a `docker compose down`.
- **No** sobrevive a `docker compose down -v` ni a `docker volume rm ado_pgdata`.
- Verificado: `docker restart ado-postgres` → mismos conteos (`evidencia/local/persistencia.txt`).

## 5. Acceso remoto (no habilitado)

Por diseño escucha solo en loopback. Para exponerlo en una red privada:

```yaml
ports:
  - "10.0.0.15:5432:5432"     # interfaz privada, nunca 0.0.0.0
```

Además, en `postgresql.conf`: `ssl=on` con certificados, y en `pg_hba.conf`:

```
hostssl ado_final ado_backend 10.0.0.0/24 scram-sha-256
```

## 6. Copias de seguridad del volumen

```bash
docker run --rm -v ado_pgdata:/data -v "$PWD/backups":/backup alpine \
  tar czf /backup/volumen_$(date +%F).tgz -C /data .
```

Complementario a `pg_dump`; no lo sustituye (el dump lógico es restaurable entre versiones).
