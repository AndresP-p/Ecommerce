$ErrorActionPreference = 'Stop'
# Deja Docker, Odoo y la API listos y enlaza el celular por USB antes de F5.
$health = 'http://127.0.0.1:18083/health/ready'
function Test-Api {
    try { (Invoke-WebRequest -Uri $health -UseBasicParsing -TimeoutSec 20).StatusCode -eq 200 } catch { $false }
}
if (-not (Test-Api)) {
    Write-Host 'Iniciando Docker, Odoo y la API (puede tardar 1-3 min)...'
    Start-Process powershell.exe -WindowStyle Minimized -ArgumentList @(
        '-NoProfile', '-ExecutionPolicy', 'Bypass', '-NoExit', '-File', (Join-Path $PSScriptRoot 'Start-LocalStore.ps1'))
    $deadline = (Get-Date).AddMinutes(6)
    while (-not (Test-Api)) {
        if ((Get-Date) -ge $deadline) { throw 'La API no quedó lista. Revisa la ventana minimizada de PowerShell.' }
        Start-Sleep -Seconds 4
    }
}
Write-Host 'API lista en http://127.0.0.1:18083'
$adb = Get-Command adb.exe -ErrorAction SilentlyContinue
if (-not $adb -and $env:LOCALAPPDATA) {
    $candidate = Join-Path $env:LOCALAPPDATA 'Android\Sdk\platform-tools\adb.exe'
    if (Test-Path $candidate) { $adb = Get-Item $candidate }
}
if (-not $adb) { throw 'No encontré adb. Instala Android platform-tools.' }
$adbPath = if ($adb.Source) { $adb.Source } else { $adb.FullName }
$serials = & $adbPath devices | Where-Object { $_ -match "`tdevice$" } | ForEach-Object { ($_ -split "`t")[0] }
if (-not $serials) { throw 'No hay celular conectado. Conéctalo por USB y acepta la depuración USB.' }
foreach ($serial in $serials) {
    & $adbPath -s $serial reverse tcp:18083 tcp:18083 | Out-Null
    if ($LASTEXITCODE -ne 0) { throw "No se pudo enlazar $serial." }
    Write-Host "Enlazado: $serial (adb reverse 18083)"
}
