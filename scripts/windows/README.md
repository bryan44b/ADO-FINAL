# Scripts para Windows

Equivalente PowerShell de `scripts/*.sh`. Requiere Docker Desktop (contenedores Linux),
cliente PostgreSQL 18 y Node.js 20+.

## Uso

```powershell
pwsh -File scripts\windows\ado.ps1 <accion> [opciones]
```

| Acción | Equivalente Bash | Descripción |
|---|---|---|
| `setup` | `setup-local.sh` | Genera `%USERPROFILE%\.config\ado\ado.env` y levanta el contenedor |
| `start` | `start-database.sh` | Inicia PostgreSQL y espera el healthcheck |
| `stop` | `stop-database.sh` | Detiene el contenedor conservando el volumen |
| `status` | `status-database.sh` | Estado del contenedor y tablas principales |
| `load` | `load_database.sh` | Esquema + datos + verificación |
| `verify` | `verify-database.sh` | Ejecuta `99_verificacion.sql` |
| `migrate` | `migrate.sh` | Aplica `database/migrations/*.sql` con registro |
| `backup` | `backup-database.sh` | `pg_dump -Fc` + verificación de integridad |
| `restore` | `restore-database.sh` | Restaura en `ado_final_restore` |
| `healthcheck` | `healthcheck.sh` | 5 comprobaciones con código de salida |
| `evidence` | `capture-evidence.sh` | Evidencia en `evidencia\AAAA-MM-DD\` |
| `dbeaver` | `open-dbeaver.sh` | Abre DBeaver |

## Opciones

| Opción | Aplica a |
|---|---|
| `-Database ado_final` | `load`, `verify`, `migrate` |
| `-NoVerify` | `load` |
| `-DumpFile backups\x.dump` | `restore` |
| `-LoadLog C:\ruta\carga.log` | `evidence` |

## Notas

- Los secretos se leen de `%USERPROFILE%\.config\ado\ado.env`; el script no los imprime.
- Compatible con PowerShell 5.1 y 7+.
- `tests/run_tests.sh` es Bash: usa Git Bash o `node tests\api\run.mjs`.
- Si PowerShell bloquea la ejecución: `Set-ExecutionPolicy -Scope CurrentUser RemoteSigned`.
