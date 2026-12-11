# Credenciales de producción — qué existe y qué no

## Respuesta corta

**No existen credenciales de producción en este proyecto.** Todo el entorno entregado es
**local de desarrollo**: un contenedor PostgreSQL 18 en `127.0.0.1:5435` y una API en
`127.0.0.1:8090`. No hay servidor, dominio, nube ni base remota desplegada.

Por eso no hay —ni debe haber— credenciales de producción en el repositorio, en
`~/.config/ado/ado.env` ni en este documento. Cualquier valor que se mostrara como
"de producción" sería inventado.

## Qué credenciales sí existen (solo locales)

| Entorno | Usuario | Dónde vive el secreto |
|---|---|---|
| Desarrollo local | `ado_admin` | `~/.config/ado/ado.env` → `POSTGRES_PASSWORD` |
| Lectura local | `ado_readonly` | `~/.config/ado/ado.env` → `ADO_READONLY_PASSWORD` |

`ado_admin` es el superusuario de arranque de la imagen oficial de PostgreSQL.
**No debe usarse como cuenta de aplicación en producción.**

## Cómo se crearían las credenciales de producción

Las contraseñas se generan **en el momento del despliegue**, nunca se reutilizan las locales:

```bash
# 1. Generar secretos fuertes (32+ caracteres)
openssl rand -base64 32 | tr -d '/+=' | head -c 32

# 2. Guardarlos en un gestor de secretos (Vault, SOPS, pass, Secrets Manager…),
#    no en un archivo del repositorio ni en una variable de shell compartida.

# 3. Crear roles con LOGIN para cada función
CREATE ROLE ado_app      LOGIN PASSWORD :'app_pw'      IN ROLE ado_backend;
CREATE ROLE ado_migra    LOGIN PASSWORD :'migra_pw'    IN ROLE ado_migrator;
CREATE ROLE ado_ro       LOGIN PASSWORD :'ro_pw'       IN ROLE ado_readonly;
CREATE ROLE ado_bk       LOGIN PASSWORD :'backup_pw'   IN ROLE ado_backup;

# 4. Aplicar los privilegios del repositorio
psql -f database/security/roles.sql
```

Requisitos mínimos antes de exponer el sistema:

1. `ssl=on` en PostgreSQL y `hostssl` en `pg_hba.conf`.
2. Contraseñas distintas por entorno y rotación periódica.
3. `ado_owner`/`ado_migrator` sin `LOGIN` interactivo; el superusuario deshabilitado.
4. Backups cifrados y almacenados fuera del host.
5. TLS y autenticación (JWT/Argon2id) en la API.
6. Secretos inyectados por el orquestador, no en `.env` versionados.

## Verificación de que no hay secretos versionados

```bash
git ls-files | grep -Ei '\.env$|dump|\.pem|\.key' || echo "sin secretos versionados"
```

El `.gitignore` excluye `.env`, `backups/`, `*.dump` y `node_modules`.
