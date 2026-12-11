# Instalación en Windows (scripts originales)

El repositorio incluye `cargar_ado.ps1` para el flujo original en PowerShell.

## 1. Requisitos

- PostgreSQL 18 con `psql.exe` en `PATH` o en `C:\Program Files\PostgreSQL\18\bin`. 
- PowerShell 5.1 o 7+.
- Extensión `btree_gist` (incluida en la distribución oficial).

## 2. Crear la base

```powershell
$env:PGPASSWORD = Read-Host -AsSecureString "Password de postgres" | ConvertFrom-SecureString -AsPlainText
& "C:\Program Files\PostgreSQL\18\bin\psql.exe" -U postgres -c "CREATE DATABASE ado_final ENCODING 'UTF8';"
```

## 3. Cargar

```powershell
cd C:\ruta\ADO-FINAL
.\cargar_ado.ps1 -Database ado_final -User postgres -CreateDatabase
```

Parámetros disponibles: `-DbHost`, `-Port`, `-Database`, `-User`, `-Password`,
`-CreateDatabase`, `-SkipVerification`, `-PsqlPath`.

> El script **no** guarda contraseñas: usa `-Password` o `PGPASSWORD`.

## 4. Verificar

```powershell
psql -U postgres -d ado_final -f 99_verificacion.sql
```

## 5. Limitaciones conocidas del script original

- `cargar_ado.sql` contiene una línea pensada para PowerShell:
  `` \set run_verificacion `if exist 99_verificacion.sql (echo 1) else (echo 0)` ``.
  En Linux/Bash esa sustitución no funciona: usa `-v run_verificacion=1` (lo hace
  `scripts/load_database.sh`).
- El script asume el puerto 5432 y el usuario `postgres`.

## 6. Equivalencia en Bash

| PowerShell | Bash |
|---|---|
| `cargar_ado.ps1` | `scripts/load_database.sh` |
| `tests/run_tests.ps1` | `tests/run_tests.sh` |
| — | `scripts/backup-database.sh` |
| — | `scripts/restore-database.sh` |
| — | `scripts/healthcheck.sh` |
