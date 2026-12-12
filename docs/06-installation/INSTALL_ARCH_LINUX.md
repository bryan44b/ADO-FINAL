# Instalación en Arch Linux / Omarchy

> Verificado en Omarchy (Arch Linux) con Docker 29, PostgreSQL 18.7, Node 26 y DBeaver 26.2.5.
> **No reinicializa** el clúster nativo del host (puerto 5432).

## 1. Dependencias

```bash
sudo pacman -S --needed docker docker-compose postgresql dbeaver nodejs npm git openssl
sudo systemctl enable --now docker
sudo usermod -aG docker "$USER"   # cerrar sesión y volver a entrar
```

Verificación:

```bash
docker --version && docker compose version
psql --version          # se usa solo como cliente
node -v && npm -v
dbeaver -version
```

## 2. Variables de entorno y contraseña

El script genera una contraseña aleatoria y la guarda **fuera del repositorio**:

```bash
cd ~/Projects/ADO-FINAL
./scripts/setup-local.sh
```

Resultado:

- `~/.config/ado/ado.env` con permisos `600`.
- Contenedor `ado-postgres` en `127.0.0.1:5435`.
- Bases `ado_final` y `ado_final_test`.

Variables usadas:

| Variable | Valor local |
|---|---|
| `POSTGRES_PASSWORD` | generada |
| `ADO_DB_HOST` | `127.0.0.1` |
| `ADO_DB_PORT` | `5435` |
| `ADO_DB_NAME` | `ado_final` |
| `ADO_DB_TEST_NAME` | `ado_final_test` |
| `ADO_DB_USER` | `ado_admin` |

## 3. Carga y verificación

```bash
./scripts/load_database.sh ado_final     # ≈2 min
./scripts/migrate.sh                     # índices, vistas, secuencias
./scripts/setup-security.sh              # roles de mínimo privilegio
./scripts/verify-database.sh             # 53 reglas
./scripts/healthcheck.sh
```

## 4. API y consola

```bash
cd backend
npm install
cp .env.example .env        # si no existe; ajusta PGPORT=5435
npm run dev                 # http://127.0.0.1:8090
```

Consola web: <http://127.0.0.1:8090/app/> · Swagger: <http://127.0.0.1:8090/docs>.

Compilación de producción:

```bash
cd backend && npm run build && npm start
cd ../frontend && npm install && npm run build   # genera backend/web
```

## 4b. Arranque automático (servicios systemd de usuario)

Para que la API y el portal vuelvan solos tras cada inicio de sesión:

```bash
./scripts/install-services.sh     # compila, instala y habilita ado-api y ado-docs
./scripts/status-all.sh           # estado consolidado
./scripts/start-all.sh            # arranca base + API + portal (idempotente)
```

| Unidad | Puerto | Comando |
|---|---|---|
| `ado-api.service` | 8090 | `node dist/server.js` (build de producción) |
| `ado-docs.service` | 8095 | `mkdocs serve` |

```bash
systemctl --user status ado-api ado-docs
journalctl --user -u ado-api -f
systemctl --user restart ado-api
```

El contenedor de PostgreSQL ya arranca solo (`restart: unless-stopped`).
Si necesitas que los servicios corran sin iniciar sesión: `loginctl enable-linger $USER`.

## 5. DBeaver

```bash
./scripts/open-dbeaver.sh
```

Las conexiones `ADO-FINAL LOCAL` y `ADO-FINAL READONLY` ya están registradas en el workspace.
La contraseña se solicita al conectar (no se guarda en el repositorio).

## 6. Solución de problemas frecuentes

| Síntoma | Causa | Solución |
|---|---|---|
| `port is already allocated` | Otro contenedor usa el puerto | Cambia `ADO_DB_PORT` en `~/.config/ado/ado.env` |
| `permission denied for table …` | Conectado como `ado_readonly` | Usa `ado_admin` para escritura |
| `role "ado_admin" does not exist` | Contenedor con volumen viejo | `docker compose down -v` **solo si** no hay datos que conservar |
| DBeaver no lista tablas | Esquema distinto de `public` | En la conexión, *Show all databases* y esquema `public` |
| API 503 health | Base caída | `./scripts/status-database.sh` |

## 7. Desinstalación segura

```bash
./scripts/stop-database.sh          # conserva el volumen
docker compose down                 # elimina contenedor y red, conserva datos
docker volume rm ado_pgdata         # ¡DESTRUCTIVO! solo con respaldo verificado
```

## 8. Requisitos de hardware observados

| Recurso | Mínimo | Observado |
|---|---|---|
| Disco | 3 GB | Base 859 MB + volumen + respaldos |
| RAM | 2 GB | `shared_buffers=256MB` |
| CPU | 2 vCPU | Carga completa en ~2 min |
