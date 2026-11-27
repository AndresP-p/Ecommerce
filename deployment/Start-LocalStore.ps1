param([string]$ListenAddress = '127.0.0.1')
$ErrorActionPreference = 'Stop'
$project = Split-Path -Parent $PSScriptRoot
Set-Location -LiteralPath $project
$docker = (Get-Command docker.exe).Source
if (-not (Test-Path -LiteralPath '.local/odoo-integration.json')) {
    throw 'Computadora sin preparar: ejecuta una vez deployment/Setup-NewComputer.ps1'
}
if (-not (Test-Path -LiteralPath 'artifacts/dotnet-gallery/bin/ECommerce.WebApi/debug/ECommerce.WebApi.dll')) {
    & dotnet build backend/src/ECommerce.WebApi --artifacts-path artifacts/dotnet-gallery -v q
    if ($LASTEXITCODE -ne 0) { throw 'La API no compiló.' }
}

function Test-DockerEngine {
    $null = & $docker info --format '{{.ServerVersion}}' 2>$null
    return $LASTEXITCODE -eq 0
}

if (-not (Test-DockerEngine)) {
    Start-Process -FilePath $docker -ArgumentList 'desktop','start' -WindowStyle Hidden
    $deadline = (Get-Date).AddMinutes(3)
    while (-not (Test-DockerEngine)) {
        if ((Get-Date) -ge $deadline) { throw 'Docker no inició.' }
        Start-Sleep -Seconds 3
    }
}

& $docker compose -f deployment/compose.yaml up -d --wait --wait-timeout 240
if ($LASTEXITCODE -ne 0) { throw 'Odoo o PostgreSQL no arrancaron.' }

$address = 'http://127.0.0.1:18083/health/ready'
try {
    $ready = Invoke-WebRequest -Uri $address -UseBasicParsing -TimeoutSec 5
    if ($ready.StatusCode -eq 200) { return }
} catch {
    if (Get-NetTCPConnection -LocalPort 18083 -State Listen -ErrorAction SilentlyContinue) {
        throw 'El puerto 18083 está ocupado y la API no está lista.'
    }
}

$env:Logging__LogLevel__Microsoft = 'Warning'
& "$PSScriptRoot/Run-DevelopmentApi.ps1" -Port 18083 -ListenAddress $ListenAddress `
    -EntryPath 'artifacts/dotnet-gallery/bin/ECommerce.WebApi/debug/ECommerce.WebApi.dll'
if ($LASTEXITCODE -ne 0) { throw 'La API de desarrollo se detuvo con un error.' }
