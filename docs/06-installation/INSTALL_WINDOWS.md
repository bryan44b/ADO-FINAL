# Windows 10/11 — ejecutar ADO-FINAL completo

> La base, la API y la consola funcionan igual que en Linux. Los scripts Bash se sustituyen por
> **`scripts/windows/ado.ps1`**. Estado: los scripts PowerShell están escritos y revisados, pero
> **no se ejecutaron en una máquina Windows durante este desarrollo** (el entorno de trabajo fue
> Arch Linux). Si algo falla, la guía incluye la vía manual equivalente.

## 1. Requisitos

| Componente | Versión / nota |
|---|---|
| Docker Desktop | con **contenedores Linux** (WSL2 activado) |
| PostgreSQL | 18; instala el cliente `psql`, `pg_dump` y `pg_restore` |
| Node.js | 20 o superior (LTS) |
| Git for Windows | incluye Git Bash (opcional) |
| PowerShell | 5.1 (incluido) o 7+ (`pwsh`) |
| DBeaver | Community, opcional |

Durante la instalación de PostgreSQL, **desmarca** "Stack Builder" y anota la ruta `bin`
(por defecto `C:\Program Files\PostgreSQL\18\bin`). Añádela al `PATH`.

Verificación en PowerShell:

```powershell
docker --version
docker compose version
psql --version
node -v
npm -v
```

Docker Desktop debe mostrar **"Engine running"** y usar contenedores Linux
(Settings → General → *Use the WSL 2 based engine*).

## 2. Obtener el proyecto

```powershell
cd $HOME\Projects
git clone https://github.com/KHARLITHOZ/ADO-FINAL.git
cd ADO-FINAL
```

Si PowerShell bloquea los scripts:

```powershell
Set-ExecutionPolicy -Scope CurrentUser RemoteSigned
```

O ejecuta siempre con `pwsh -File scripts\windows\ado.ps1 ...`.

## 3. Puesta en marcha

```powershell
# 1. Contraseña local + contenedor PostgreSQL 18 en 127.0.0.1:5435
pwsh -File scripts\windows\ado.ps1 setup

# 2. Esquema + datos + verificación (≈2 min)
pwsh -File scripts\windows\ado.ps1 load

# 3. Migraciones (índices, vistas, folios)
pwsh -File scripts\windows\ado.ps1 migrate

# 4. Salud del entorno
pwsh -File scripts\windows\ado.ps1 healthcheck
```

La contraseña se guarda en `%USERPROFILE%\.config\ado\ado.env` con permisos restringidos vía
`icacls`. **Nunca se imprime** y no se versiona.

## 4. API y consola web

```powershell
cd backend
npm install
npm run dev
```

Abre `http://127.0.0.1:8090/app/` (consola) y `http://127.0.0.1:8090/docs` (Swagger).

Modo producción local:

```powershell
cd backend
npm run build
npm start

cd ..\frontend
npm install
npm run build      # genera backend\web
```

## 5. DBeaver en Windows

```powershell
pwsh -File scripts\windows\ado.ps1 dbeaver
```

O crea la conexión a mano:

| Campo | Valor |
|---|---|
| Host | `127.0.0.1` |
| Port | `5435` |
| Database | `ado_final` |
| Usuario | `ado_admin` |
| Contraseña | la de `%USERPROFILE%\.config\ado\ado.env` |

Para ver la contraseña:

```powershell
Get-Content $HOME\.config\ado\ado.env | Select-String 'POSTGRES_PASSWORD'
```

## 6. Pruebas, respaldo y evidencia

```powershell
# Suite SQL (sobre la base de trabajo, con ROLLBACK)
pwsh -File scripts\windows\ado.ps1 verify

# Respaldo y restauración
pwsh -File scripts\windows\ado.ps1 backup
pwsh -File scripts\windows\ado.ps1 restore -DumpFile backups\ado_final_20261211_120000.dump

# Evidencia (healthcheck, conteos, verificación y logs)
pwsh -File scripts\windows\ado.ps1 evidence -LoadLog C:\ruta\carga.log
```

Las pruebas HTTP (`tests/run_tests.sh`) están escritas en Bash. En Windows tienes dos opciones:

1. **Git Bash** (recomendado): abre *Git Bash* en la raíz y ejecuta `./tests/run_tests.sh`.
2. **Manual**: levanta la API contra `ado_final_test` y ejecuta el runner de Node, que es
   multiplataforma:
   ```powershell
   node tests\api\run.mjs http://127.0.0.1:8091
   ```
   Requiere que `ado_final_test` exista y que la API apunte a ella (`$env:PGDATABASE='ado_final_test'`).

## 7. Qué es igual y qué cambia

| Aspecto | Linux | Windows |
|---|---|---|
| PostgreSQL | Docker `postgres:18` en `127.0.0.1:5435` | Igual |
| Volumen | `ado_pgdata` | Igual (Docker Desktop) |
| Esquema y datos | Mismos `.sql` | Igual |
| API / consola | Node.js | Igual |
| Scripts de operación | `scripts/*.sh` | `scripts\windows\ado.ps1` |
| Secretos | `~/.config/ado/ado.env` | `%USERPROFILE%\.config\ado\ado.env` |
| Pruebas HTTP | `tests/run_tests.sh` | Git Bash o `node tests\api\run.mjs` |
| Fin de línea | LF | `.gitattributes` fuerza CRLF en `.ps1` y LF en `.sh`/`.sql` |

## 8. Problemas frecuentes

| Síntoma | Causa | Solución |
|---|---|---|
| `docker: command not found` | Docker Desktop no iniciado | Abre Docker Desktop y espera "Engine running" |
| `port is already allocated` | Otro contenedor usa 5435 | Cambia `ADO_DB_PORT` en el `.env` y `setup` de nuevo |
| `psql no se reconoce…` | `bin` de PostgreSQL fuera del PATH | Añade `C:\Program Files\PostgreSQL\18\bin` |
| `no se puede cargar el archivo … porque la ejecución de scripts está deshabilitada` | ExecutionPolicy | `Set-ExecutionPolicy -Scope CurrentUser RemoteSigned` |
| `password authentication failed` | Contraseña de otra instalación | Revisa el `.env`; si el volumen es viejo, decide si recrearlo (destructivo) |
| Acentos corruptos en consola | Codepage | `chcp 65001` o usa Windows Terminal |
| `\ir: no such file` al cargar | Ejecutaste `psql` desde otra carpeta | Usa el script; él pasa rutas absolutas |
| Contenedor en bucle | Docker en modo Windows containers | Cambia a *Linux containers* |

## 9. Desinstalación

```powershell
pwsh -File scripts\windows\ado.ps1 stop
docker compose down            # conserva el volumen
docker volume rm ado_pgdata    # ¡DESTRUCTIVO! requiere respaldo
```
