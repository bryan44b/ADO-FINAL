<#
.SYNOPSIS
    Ejecuta la suite independiente E2E y de pruebas negativas de ADO-FINAL en PostgreSQL 18.
.DESCRIPTION
    Verifica 0 triggers y 0 funciones trigger en el esquema public, captura conteos de filas
    previos en 14 tablas clave, ejecuta:
      1. 01_e2e_operativo.sql (con -v e2e_mode=...)
      2. 02_e2e_transaccional.sql
      3. 03_pruebas_negativas.sql
    y valida que los conteos de filas posteriores sean identicos (0 mutaciones persistentes).
#>
[CmdletBinding()]
param(
    [string]$Database = 'ado_final',

    [Alias('DbHost')]
    [string]$HostName = 'localhost',

    [int]$Port = 5432,

    [string]$User = 'postgres',

    [string]$Password = $env:PGPASSWORD,

    [ValidateSet('Auto', 'Full', 'PreM4')]
    [string]$Mode = 'Auto',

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

$effectiveMode = if ($Database -eq 'ado_final' -and $Mode -eq 'Auto') {
    'full'
} else {
    switch ($Mode) {
        'Full'  { 'full' }
        'PreM4' { 'pre_m4' }
        default { 'auto' }
    }
}

$script01 = Join-Path $PSScriptRoot '01_e2e_operativo.sql'
$script02 = Join-Path $PSScriptRoot '02_e2e_transaccional.sql'
$script03 = Join-Path $PSScriptRoot '03_pruebas_negativas.sql'

foreach ($s in @($script01, $script02, $script03)) {
    if (-not (Test-Path $s)) {
        throw "No se encontro el script de prueba requerido: '$s'"
    }
}

function Invoke-PsqlCommand {
    param(
        [Parameter(Mandatory = $true)][string]$Executable,
        [Parameter(Mandatory = $true)][string[]]$Arguments,
        [Parameter(Mandatory = $true)][string]$ErrorPrefix
    )
    $prevEap = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    try {
        $output = & $Executable @Arguments
    }
    finally {
        $ErrorActionPreference = $prevEap
    }
    if ($LASTEXITCODE -ne 0) {
        throw "$ErrorPrefix (exit code $LASTEXITCODE)."
    }
    return $output
}

function Get-TableRowCounts {
    param(
        [Parameter(Mandatory = $true)][string]$Executable,
        [Parameter(Mandatory = $true)][string]$TargetHost,
        [Parameter(Mandatory = $true)][int]$TargetPort,
        [Parameter(Mandatory = $true)][string]$TargetUser,
        [Parameter(Mandatory = $true)][string]$TargetDb
    )
    $sql = @"
SELECT tbl || '=' || cnt FROM (
    SELECT 'corrida' AS tbl, COUNT(*)::bigint AS cnt FROM corrida
    UNION ALL SELECT 'disponibilidad', COUNT(*)::bigint FROM disponibilidad
    UNION ALL SELECT 'carrito_reservacion', COUNT(*)::bigint FROM carrito_reservacion
    UNION ALL SELECT 'detalle_carrito', COUNT(*)::bigint FROM detalle_carrito
    UNION ALL SELECT 'pago', COUNT(*)::bigint FROM pago
    UNION ALL SELECT 'factura', COUNT(*)::bigint FROM factura
    UNION ALL SELECT 'boleto', COUNT(*)::bigint FROM boleto
    UNION ALL SELECT 'cancelacion', COUNT(*)::bigint FROM cancelacion
    UNION ALL SELECT 'saldo_max', COUNT(*)::bigint FROM saldo_max
    UNION ALL SELECT 'detalle_saldo_max', COUNT(*)::bigint FROM detalle_saldo_max
    UNION ALL SELECT 'empleado', COUNT(*)::bigint FROM empleado
    UNION ALL SELECT 'conductor', COUNT(*)::bigint FROM conductor
    UNION ALL SELECT 'cliente', COUNT(*)::bigint FROM cliente
    UNION ALL SELECT 'tarifa', COUNT(*)::bigint FROM tarifa
) t ORDER BY tbl;
"@
    $lines = Invoke-PsqlCommand -Executable $Executable -Arguments @(
        '-X', '-t', '-A', '-v', 'ON_ERROR_STOP=1',
        '-h', $TargetHost, '-p', "$TargetPort", '-U', $TargetUser, '-d', $TargetDb,
        '-c', $sql
    ) -ErrorPrefix 'Error capturando conteo de filas'

    $map = [ordered]@{}
    foreach ($line in $lines) {
        $trimmed = "$line".Trim()
        if ($trimmed -match '^([a-z_]+)=(\d+)$') {
            $map[$Matches[1]] = [int64]$Matches[2]
        }
    }
    if ($map.Count -ne 14) {
        throw "Se esperaban 14 tablas en el snapshot de conteos, se obtuvieron $($map.Count)."
    }
    return $map
}

$prevPassword = $env:PGPASSWORD
$prevEncoding = $env:PGCLIENTENCODING

$results = [System.Collections.Generic.List[pscustomobject]]::new()
$overallExit = 0

try {
    if (-not [string]::IsNullOrEmpty($Password)) {
        $env:PGPASSWORD = $Password
    }
    $env:PGCLIENTENCODING = 'UTF8'

    Write-Host "=== ADO-FINAL E2E Suite Runner ==="
    Write-Host "Target: ${HostName}:${Port}/$Database (User: $User, RequestedMode: $Mode, EffectiveMode: $effectiveMode)"

    # 1. Pre-check: 0 non-internal triggers & 0 trigger functions in public
    $trigCheck = Invoke-PsqlCommand -Executable $PsqlPath -Arguments @(
        '-X', '-t', '-A', '-v', 'ON_ERROR_STOP=1',
        '-h', $HostName, '-p', "$Port", '-U', $User, '-d', $Database,
        '-c', "SELECT (SELECT COUNT(*) FROM pg_trigger t JOIN pg_class c ON c.oid = t.tgrelid JOIN pg_namespace n ON n.oid = c.relnamespace WHERE n.nspname = 'public' AND NOT t.tgisinternal) + (SELECT COUNT(*) FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace WHERE n.nspname = 'public' AND p.prorettype = 'trigger'::regtype);"
    ) -ErrorPrefix 'Error verificando triggers en public'

    $trigCount = [int](($trigCheck | Out-String).Trim())
    if ($trigCount -ne 0) {
        $results.Add([pscustomobject]@{ Step = '00_precheck_zero_triggers'; Status = 'FAIL'; Detail = "Se detectaron $trigCount triggers/funciones trigger" })
        throw "Pre-check fallido: se detectaron $trigCount triggers o funciones trigger en esquema public."
    }
    $results.Add([pscustomobject]@{ Step = '00_precheck_zero_triggers'; Status = 'PASS'; Detail = '0 triggers / 0 funciones trigger' })

    # 2. Pre-test row count snapshot
    $preCounts = Get-TableRowCounts -Executable $PsqlPath -TargetHost $HostName -TargetPort $Port -TargetUser $User -TargetDb $Database

    # 3. Execute test scripts in order
    $tests = @(
        @{ Name = '01_e2e_operativo.sql'; Path = $script01; ExtraArgs = @('-v', "e2e_mode=$effectiveMode") },
        @{ Name = '02_e2e_transaccional.sql'; Path = $script02; ExtraArgs = @() },
        @{ Name = '03_pruebas_negativas.sql'; Path = $script03; ExtraArgs = @() }
    )

    foreach ($t in $tests) {
        Write-Host "`n--- Ejecutando $($t.Name) ---"
        $argsList = @('-X', '-v', 'ON_ERROR_STOP=1') + $t.ExtraArgs + @(
            '-h', $HostName, '-p', "$Port", '-U', $User, '-d', $Database,
            '-f', $t.Path
        )
        try {
            $out = Invoke-PsqlCommand -Executable $PsqlPath -Arguments $argsList -ErrorPrefix "Fallo en $($t.Name)"
            $out | ForEach-Object { Write-Host $_ }
            $results.Add([pscustomobject]@{ Step = $t.Name; Status = 'PASS'; Detail = 'OK' })
        }
        catch {
            $results.Add([pscustomobject]@{ Step = $t.Name; Status = 'FAIL'; Detail = $_.Exception.Message })
            throw
        }
    }

    # 4. Post-test row count snapshot & zero-mutation check
    $postCounts = Get-TableRowCounts -Executable $PsqlPath -TargetHost $HostName -TargetPort $Port -TargetUser $User -TargetDb $Database
    $diffs = [System.Collections.Generic.List[string]]::new()
    foreach ($tbl in $preCounts.Keys) {
        if ($preCounts[$tbl] -ne $postCounts[$tbl]) {
            $diffs.Add("${tbl}: $($preCounts[$tbl]) -> $($postCounts[$tbl])")
        }
    }
    if ($diffs.Count -gt 0) {
        $diffText = $diffs -join '; '
        $results.Add([pscustomobject]@{ Step = '99_postcheck_zero_mutations'; Status = 'FAIL'; Detail = $diffText })
        throw "Fallo de integridad ROLLBACK: mutaciones detectadas ($diffText)"
    }
    $results.Add([pscustomobject]@{ Step = '99_postcheck_zero_mutations'; Status = 'PASS'; Detail = '14/14 tablas sin cambios' })
}
catch {
    Write-Error $_.Exception.Message
    $overallExit = 1
}
finally {
    $env:PGPASSWORD = $prevPassword
    $env:PGCLIENTENCODING = $prevEncoding

    Write-Host "`n=== Resumen Suite E2E ==="
    $results | Format-Table -AutoSize | Out-String | Write-Host
}

exit $overallExit
