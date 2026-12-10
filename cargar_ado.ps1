<#
.SYNOPSIS
    Carga completa de la base de datos ADO-FINAL en PostgreSQL 18.
.DESCRIPTION
    Ejecuta cargar_ado.sql usando psql con ON_ERROR_STOP=1 y codificacion UTF8.
    No almacena contrasenas fijas; utiliza -Password o la variable de entorno PGPASSWORD.
#>
[CmdletBinding()]
param(
    [string]$DbHost = 'localhost',
    [int]$Port = 5432,
    [string]$Database = 'ado_final',
    [string]$User = 'postgres',
    [string]$Password = $env:PGPASSWORD,
    [switch]$CreateDatabase,
    [switch]$SkipVerification,
    [string]$PsqlPath
)

$ErrorActionPreference = 'Stop'

if ($Database -notmatch '^[A-Za-z_][A-Za-z0-9_]*$') {
    throw "Nombre de base de datos invalido: '$Database'. Use solo letras, digitos y guion bajo."
}

if ([string]::IsNullOrWhiteSpace($PsqlPath)) {
    $cmd = Get-Command psql -ErrorAction SilentlyContinue
    if ($cmd) {
        $PsqlPath = $cmd.Source
    } elseif (Test-Path 'C:\Program Files\PostgreSQL\18\bin\psql.exe') {
        $PsqlPath = 'C:\Program Files\PostgreSQL\18\bin\psql.exe'
    } else {
        throw "No se encontro psql.exe en PATH ni en 'C:\Program Files\PostgreSQL\18\bin\psql.exe'. Especifique -PsqlPath."
    }
}

if (-not (Test-Path $PsqlPath)) {
    throw "No existe el ejecutable de psql especificado: '$PsqlPath'"
}

$masterScript = Join-Path $PSScriptRoot 'cargar_ado.sql'
if (-not (Test-Path $masterScript)) {
    throw "No se encontro el script maestro: '$masterScript'"
}

$prevPassword = $env:PGPASSWORD
$prevEncoding = $env:PGCLIENTENCODING

function Invoke-Psql {
    param(
        [Parameter(Mandatory = $true)][string]$Executable,
        [Parameter(Mandatory = $true)][string[]]$Arguments,
        [Parameter(Mandatory = $true)][string]$ErrorPrefix
    )
    $prevEap = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    try {
        & $Executable @Arguments
    }
    finally {
        $ErrorActionPreference = $prevEap
    }
    if ($LASTEXITCODE -ne 0) {
        throw "$ErrorPrefix (exit code $LASTEXITCODE)."
    }
}

try {
    if (-not [string]::IsNullOrEmpty($Password)) {
        $env:PGPASSWORD = $Password
    }
    $env:PGCLIENTENCODING = 'UTF8'

    if ($CreateDatabase) {
        Write-Host "Verificando existencia de la base de datos '$Database' en ${DbHost}:${Port}..."
        $exists = Invoke-Psql -Executable $PsqlPath -Arguments @(
            '-X',
            '-h', $DbHost,
            '-p', "$Port",
            '-U', $User,
            '-d', 'postgres',
            '-t', '-A',
            '-v', 'ON_ERROR_STOP=1',
            '-c', "SELECT 1 FROM pg_database WHERE datname = '$Database';"
        ) -ErrorPrefix 'Error consultando pg_database en PostgreSQL'

        $existsText = ($exists | Out-String).Trim()
        if ($existsText -ne '1') {
            Write-Host "Creando base de datos '$Database' (UTF8)..."
            Invoke-Psql -Executable $PsqlPath -Arguments @(
                '-X',
                '-h', $DbHost,
                '-p', "$Port",
                '-U', $User,
                '-d', 'postgres',
                '-v', 'ON_ERROR_STOP=1',
                '-c', "CREATE DATABASE $Database WITH ENCODING 'UTF8' TEMPLATE template0;"
            ) -ErrorPrefix "Error creando base de datos '$Database'"
        } else {
            Write-Host "La base de datos '$Database' ya existe; se recreara el esquema mediante 00_ado_database.sql."
        }
    }

    $verifScript = Join-Path $PSScriptRoot '99_verificacion.sql'
    $runVerif = if (-not $SkipVerification -and (Test-Path $verifScript)) { '1' } else { '0' }
    if ($runVerif -eq '0') {
        if ($SkipVerification) {
            Write-Host "Aviso: Se omitira el paso [7/7] (99_verificacion.sql) por el parametro -SkipVerification."
        } else {
            Write-Host "Aviso: '$verifScript' no existe aun; se omitira el paso [7/7] y se ejecutaran las etapas 1-6."
        }
    }

    Write-Host "Ejecutando cargar_ado.sql en ${DbHost}:${Port}/$Database como usuario '$User'..."
    Push-Location $PSScriptRoot
    try {
        Invoke-Psql -Executable $PsqlPath -Arguments @(
            '-X',
            '-v', 'ON_ERROR_STOP=1',
            '-v', "run_verificacion=$runVerif",
            '-h', $DbHost,
            '-p', "$Port",
            '-U', $User,
            '-d', $Database,
            '-f', $masterScript
        ) -ErrorPrefix 'Error cargando BD ADO'
    }
    finally {
        Pop-Location
    }

    Write-Host "Carga de ADO-FINAL finalizada correctamente."
}
finally {
    $env:PGPASSWORD = $prevPassword
    $env:PGCLIENTENCODING = $prevEncoding
}
