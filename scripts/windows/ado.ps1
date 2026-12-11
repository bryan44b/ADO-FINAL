<#
.SYNOPSIS
    ADO-FINAL en Windows: ciclo de vida de PostgreSQL 18 (Docker), carga, verificación,
    pruebas, respaldo/restauración y evidencia.

.DESCRIPTION
    Equivalente PowerShell de los scripts Bash del proyecto. Requiere Docker Desktop
    (contenedores Linux), PostgreSQL 18 (cliente psql) y Node.js 20+.
    Los secretos se leen de $HOME\.config\ado\ado.env y nunca se imprimen.

.EXAMPLE
    pwsh -File scripts\windows\ado.ps1 setup
    pwsh -File scripts\windows\ado.ps1 load -Database ado_final
    pwsh -File scripts\windows\ado.ps1 backup
    pwsh -File scripts\windows\ado.ps1 restore -DumpFile backups\ado_final_20261211.dump
#>
[CmdletBinding()]
param(
    [Parameter(Position = 0)]
    [ValidateSet('setup', 'start', 'stop', 'status', 'load', 'verify', 'migrate',
                 'backup', 'restore', 'healthcheck', 'evidence', 'dbeaver')]
    [string]$Action = 'status',

    [string]$Database = 'ado_final',
    [string]$DumpFile,
    [string]$LoadLog,
    [switch]$NoVerify
)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

$Root    = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
$EnvFile = if ($env:ADO_ENV_FILE) { $env:ADO_ENV_FILE } else { Join-Path $HOME '.config\ado\ado.env' }

function Write-Step($msg) { Write-Host "[ado] $msg" -ForegroundColor Cyan }
function Write-Ok($msg)   { Write-Host "[ok ] $msg" -ForegroundColor Green }
function Write-Warn2($msg){ Write-Host "[warn] $msg" -ForegroundColor Yellow }

function Invoke-Native {
    param([string]$File, [string[]]$Arguments)
    & $File @Arguments
    if ($LASTEXITCODE -ne 0) { throw "El comando '$File' terminó con código $LASTEXITCODE" }
}

function Get-CommandPath([string]$Name) {
    $cmd = Get-Command $Name -ErrorAction SilentlyContinue
    if (-not $cmd) { throw "Falta '$Name' en PATH. Instálalo antes de continuar." }
    return $cmd.Source
}

function Import-AdoEnv {
    if (-not (Test-Path $EnvFile)) {
        throw "No existe $EnvFile. Ejecuta: scripts\windows\ado.ps1 setup"
    }
    foreach ($line in Get-Content $EnvFile) {
        $t = $line.Trim()
        if (-not $t -or $t.StartsWith('#')) { continue }
        $i = $t.IndexOf('=')
        if ($i -lt 1) { continue }
        $key = $t.Substring(0, $i).Trim()
        $val = $t.Substring($i + 1).Trim()
        if (-not [Environment]::GetEnvironmentVariable($key, 'Process')) {
            [Environment]::SetEnvironmentVariable($key, $val, 'Process')
        }
    }
    if (-not $env:POSTGRES_PASSWORD) { throw 'POSTGRES_PASSWORD no definido en el archivo de entorno' }
    $env:PGPASSWORD = $env:POSTGRES_PASSWORD
    if (-not $env:ADO_DB_HOST)  { $env:ADO_DB_HOST = '127.0.0.1' }
    if (-not $env:ADO_DB_PORT)  { $env:ADO_DB_PORT = '5435' }
    if (-not $env:ADO_DB_NAME)  { $env:ADO_DB_NAME = 'ado_final' }
    if (-not $env:ADO_DB_USER)  { $env:ADO_DB_USER = 'ado_admin' }
}

function Invoke-AdoPsql {
    param([string[]]$Arguments, [string]$Db = $env:ADO_DB_NAME)
    $psql = Get-CommandPath 'psql'
    $base = @('-X', '-v', 'ON_ERROR_STOP=1',
              '-h', $env:ADO_DB_HOST, '-p', $env:ADO_DB_PORT,
              '-U', $env:ADO_DB_USER, '-d', $Db)
    Invoke-Native $psql ($base + $Arguments)
}

function Invoke-AdoCompose {
    param([string[]]$Arguments)
    $docker = Get-CommandPath 'docker'
    Invoke-Native $docker (@('compose', '--project-directory', $Root, '--env-file', $EnvFile) + $Arguments)
}

function Wait-AdoHealthy {
    param([int]$Tries = 60)
    for ($i = 0; $i -lt $Tries; $i++) {
        $status = (docker inspect -f '{{.State.Health.Status}}' ado-postgres 2>$null)
        if ($status -eq 'healthy') { Write-Ok 'PostgreSQL saludable'; return }
        Start-Sleep -Seconds 2
    }
    throw 'PostgreSQL no alcanzó el estado healthy'
}

function New-AdoPassword {
    $chars = 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789'.ToCharArray()
    $bytes = New-Object byte[] 32
    [System.Security.Cryptography.RandomNumberGenerator]::Fill($bytes)
    -join ($bytes | ForEach-Object { $chars[$_ % $chars.Length] })
}

function Protect-AdoSecretFile([string]$Path) {
    try {
        & icacls $Path /inheritance:r /grant:r "$($env:USERNAME):(R,W)" | Out-Null
    } catch {
        Write-Warn2 "No se pudieron ajustar los permisos NTFS de $Path"
    }
}

switch ($Action) {

    'setup' {
        foreach ($tool in 'docker', 'psql', 'node', 'npm') { Get-CommandPath $tool | Out-Null }
        if (-not (Test-Path $EnvFile)) {
            $dir = Split-Path -Parent $EnvFile
            New-Item -ItemType Directory -Force -Path $dir | Out-Null
            $pw = New-AdoPassword
            $lines = @(
                "POSTGRES_PASSWORD=$pw",
                'ADO_DB_HOST=127.0.0.1',
                'ADO_DB_PORT=5435',
                'ADO_DB_NAME=ado_final',
                'ADO_DB_TEST_NAME=ado_final_test',
                'ADO_DB_USER=ado_admin'
            )
            Set-Content -Path $EnvFile -Value $lines -Encoding ascii
            Protect-AdoSecretFile $EnvFile
            Write-Ok "Creado $EnvFile"
        } else {
            Write-Ok "Reutilizando $EnvFile"
        }
        Import-AdoEnv
        Write-Step "Levantando PostgreSQL 18 (127.0.0.1:$($env:ADO_DB_PORT))"
        Invoke-AdoCompose @('up', '-d')
        Wait-AdoHealthy
        Invoke-AdoPsql @('-tAc', "select 'PostgreSQL ' || current_setting('server_version');")
        Write-Ok 'Entorno listo'
    }

    'start' {
        Import-AdoEnv
        Invoke-AdoCompose @('up', '-d')
        Wait-AdoHealthy
    }

    'stop' {
        if (-not (Test-Path $EnvFile)) { throw "No existe $EnvFile" }
        Invoke-AdoCompose @('stop')
        Write-Ok 'Contenedor detenido; el volumen ado_pgdata se conserva'
    }

    'status' {
        Import-AdoEnv
        Invoke-AdoCompose @('ps')
        Invoke-AdoPsql @('-P', 'pager=off', '-c',
            "select relname as tabla, n_live_tup as filas from pg_stat_user_tables order by n_live_tup desc limit 10;")
    }

    'load' {
        Import-AdoEnv
        $verify = if ($NoVerify) { '0' } else { '1' }
        Write-Step "Cargando esquema y datos en '$Database' (verificacion=$verify)"
        Invoke-AdoPsql @('-v', "run_verificacion=$verify", '-f', (Join-Path $Root 'cargar_ado.sql')) -Db $Database
        Write-Ok "Carga finalizada en $Database"
    }

    'verify' {
        Import-AdoEnv
        Invoke-AdoPsql @('-P', 'pager=off', '-f', (Join-Path $Root '99_verificacion.sql')) -Db $Database
    }

    'migrate' {
        Import-AdoEnv
        Invoke-AdoPsql @('-q', '-c', 'CREATE SCHEMA IF NOT EXISTS ado_meta;') -Db $Database
        Invoke-AdoPsql @('-q', '-c', 'CREATE TABLE IF NOT EXISTS ado_meta.schema_migrations (version text primary key, applied_at timestamptz not null default now());') -Db $Database
        $dir = Join-Path $Root 'database\migrations'
        Get-ChildItem -Path $dir -Filter '*.sql' | Sort-Object Name | ForEach-Object {
            $exists = (& psql -X -tA -h $env:ADO_DB_HOST -p $env:ADO_DB_PORT -U $env:ADO_DB_USER `
                        -d $Database -c "select 1 from ado_meta.schema_migrations where version='$($_.Name)'") 2>$null
            if ("$exists".Trim() -eq '1') { Write-Host "omitida $($_.Name)"; return }
            Write-Step "aplicando $($_.Name)"
            Invoke-AdoPsql @('-f', $_.FullName) -Db $Database
            Invoke-AdoPsql @('-q', '-c', "insert into ado_meta.schema_migrations(version) values ('$($_.Name)');") -Db $Database
        }
        Write-Ok "Migraciones al día en $Database"
    }

    'backup' {
        Import-AdoEnv
        $dir = Join-Path $Root 'backups'
        New-Item -ItemType Directory -Force -Path $dir | Out-Null
        $stamp = Get-Date -Format 'yyyyMMdd_HHmmss'
        $out = Join-Path $dir "$($env:ADO_DB_NAME)_$stamp.dump"
        $pgDump = Get-CommandPath 'pg_dump'
        Write-Step "Respaldando en $out"
        Invoke-Native $pgDump @('-h', $env:ADO_DB_HOST, '-p', $env:ADO_DB_PORT, '-U', $env:ADO_DB_USER,
            '-d', $env:ADO_DB_NAME, '--format=custom', '--compress=9', '--no-owner', '--no-privileges', '--file', $out)
        $pgRestore = Get-CommandPath 'pg_restore'
        Invoke-Native $pgRestore @('--list', $out) | Out-Null
        $size = [math]::Round((Get-Item $out).Length / 1MB, 1)
        Write-Ok "Respaldo verificado: $size MB"
    }

    'restore' {
        Import-AdoEnv
        if (-not $DumpFile) { throw 'Indica -DumpFile backups\archivo.dump' }
        if (-not (Test-Path $DumpFile)) { throw "No existe $DumpFile" }
        $target = 'ado_final_restore'
        Invoke-AdoPsql @('-q', '-c', "DROP DATABASE IF EXISTS `"$target`";") -Db 'postgres'
        Invoke-AdoPsql @('-q', '-c', "CREATE DATABASE `"$target`" OWNER `"$($env:ADO_DB_USER)`";") -Db 'postgres'
        $pgRestore = Get-CommandPath 'pg_restore'
        Invoke-Native $pgRestore @('-h', $env:ADO_DB_HOST, '-p', $env:ADO_DB_PORT, '-U', $env:ADO_DB_USER,
            '-d', $target, '--no-owner', '--no-privileges', '--exit-on-error', (Resolve-Path $DumpFile).Path)
        $count = (& psql -X -tA -h $env:ADO_DB_HOST -p $env:ADO_DB_PORT -U $env:ADO_DB_USER -d $target `
                   -c "select count(*) from pg_class c join pg_namespace n on n.oid=c.relnamespace where n.nspname='public' and c.relkind='r'")
        if ($count.Trim() -ne '30') { throw "Restauración incompleta: $count tablas" }
        Write-Ok "Restauración verificada en '$target' (30 tablas)"
    }

    'healthcheck' {
        Import-AdoEnv
        $fail = 0
        $psqlExe = Get-CommandPath 'psql'
        $q = {
            param($sql)
            (& $psqlExe -X -tA -h $env:ADO_DB_HOST -p $env:ADO_DB_PORT -U $env:ADO_DB_USER -d $env:ADO_DB_NAME -c $sql) -join ''
        }

        $health = (docker inspect -f '{{.State.Health.Status}}' ado-postgres 2>$null)
        if ($health -eq 'healthy') { Write-Ok "contenedor healthy ($health)" } else { Write-Warn2 "FALLA: contenedor $health"; $fail = 1 }

        $conn = (& $q 'select 1').Trim()
        if ($conn -eq '1') { Write-Ok 'conexion psql (1)' } else { Write-Warn2 "FALLA: conexion psql ($conn)"; $fail = 1 }

        $tablas = (& $q "select count(*) from pg_class c join pg_namespace n on n.oid=c.relnamespace where n.nspname='public' and c.relkind='r'").Trim()
        if ($tablas -eq '30') { Write-Ok '30 tablas de negocio (30)' } else { Write-Warn2 "FALLA: tablas ($tablas)"; $fail = 1 }

        $trg = (& $q "select count(*) from pg_trigger t join pg_class c on c.oid=t.tgrelid join pg_namespace n on n.oid=c.relnamespace where not t.tgisinternal and n.nspname='public'").Trim()
        if ($trg -eq '0') { Write-Ok 'sin triggers de usuario (0)' } else { Write-Warn2 "FALLA: triggers ($trg)"; $fail = 1 }

        $btg = (& $q "select count(*) from pg_extension where extname='btree_gist'").Trim()
        if ($btg -eq '1') { Write-Ok 'extension btree_gist (1)' } else { Write-Warn2 "FALLA: btree_gist ($btg)"; $fail = 1 }

        if ($fail -ne 0) { exit 1 }
    }

    'evidence' {
        Import-AdoEnv
        $stamp = Get-Date -Format 'yyyy-MM-dd'
        $dir = Join-Path $Root "evidencia\$stamp"
        New-Item -ItemType Directory -Force -Path $dir | Out-Null
        Write-Step "Capturando evidencia en $dir"

        try {
            & (Join-Path $PSScriptRoot 'ado.ps1') healthcheck *> (Join-Path $dir 'healthcheck.txt')
        } catch {
            "healthcheck falló: $_" | Set-Content -Path (Join-Path $dir 'healthcheck.txt') -Encoding UTF8
        }
        try {
            Invoke-AdoPsql @('-P', 'pager=off', '-c',
                "select relname as tabla, n_live_tup as filas from pg_stat_user_tables order by n_live_tup desc;") *> (Join-Path $dir 'estado_base.txt')
            Invoke-AdoPsql @('-f', (Join-Path $Root '99_verificacion.sql')) *> (Join-Path $dir 'verificacion.log')
        } catch {
            Write-Warn2 "No se pudo completar la verificación: $_"
        }

        $local = Join-Path $Root 'evidencia\local'
        if (Test-Path $local) {
            Get-ChildItem $local -File | Where-Object { $_.Name -match '\.(log|json|txt)$' } |
                Copy-Item -Destination $dir -Force
        }
        if ($LoadLog -and (Test-Path $LoadLog)) {
            Copy-Item $LoadLog (Join-Path $dir 'carga_ado_final.log') -Force
        }

        @(
            "# Evidencia — $stamp",
            '',
            "Generada por scripts\windows\ado.ps1 el $(Get-Date -Format o).",
            '',
            'Archivos: healthcheck.txt, estado_base.txt, verificacion.log, logs de pruebas y, si se indicó, carga_ado_final.log.',
            '',
            'Reproducir: pwsh -File scripts\windows\ado.ps1 evidence -LoadLog C:\ruta\carga.log'
        ) | Set-Content -Path (Join-Path $dir 'resumen.md') -Encoding UTF8

        Get-ChildItem $dir | ForEach-Object { Write-Host "    $($_.Name)" }
        Write-Ok 'Evidencia capturada'
    }

    'dbeaver' {
        $dbeaver = Get-CommandPath 'dbeaver'
        Start-Process -FilePath $dbeaver
        Write-Ok 'DBeaver abierto: conexiones ADO-FINAL LOCAL y ADO-FINAL READONLY'
    }
}
