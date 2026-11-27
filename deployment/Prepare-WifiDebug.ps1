$ErrorActionPreference = 'Stop'
# Deja la API accesible por la red WiFi local y escribe la URL que se compila en la app.
$project = Split-Path -Parent $PSScriptRoot
$port = 18083

# IP de la compu en la red WiFi (o Ethernet) con puerta de enlace.
$config = Get-NetIPConfiguration | Where-Object {
    $_.IPv4DefaultGateway -and $_.NetAdapter.Status -eq 'Up' -and
    $_.InterfaceAlias -notmatch 'vEthernet|Tailscale|VirtualBox|VMware|Loopback'
} | Sort-Object { if ($_.InterfaceAlias -match 'Wi-?Fi|Inal') { 0 } else { 1 } } | Select-Object -First 1
if (-not $config) { throw 'La compu no está conectada a ninguna red WiFi.' }
$ip = $config.IPv4Address[0].IPAddress
Write-Host "Red: $($config.InterfaceAlias)  IP de la compu: $ip"

# El firewall debe permitir que el celular llegue al puerto de la API.
$rule = 'Ecommerce API desarrollo 18083'
if (-not (Get-NetFirewallRule -DisplayName $rule -ErrorAction SilentlyContinue)) {
    $command = "New-NetFirewallRule -DisplayName '$rule' -Direction Inbound -Protocol TCP -LocalPort $port -Action Allow -Profile Private,Domain,Public | Out-Null"
    Write-Host 'Pidiendo permiso de administrador para abrir el puerto 18083 en el Firewall...'
    $process = Start-Process powershell.exe -Verb RunAs -Wait -PassThru -ArgumentList '-NoProfile', '-Command', $command
    if ($process.ExitCode -ne 0 -or -not (Get-NetFirewallRule -DisplayName $rule -ErrorAction SilentlyContinue)) {
        throw 'No se abrió el puerto en el Firewall (se canceló el permiso de administrador).'
    }
}

# La API debe escuchar en todas las interfaces, no solo en 127.0.0.1.
$listening = Get-NetTCPConnection -LocalPort $port -State Listen -ErrorAction SilentlyContinue
if ($listening -and -not ($listening | Where-Object LocalAddress -eq '0.0.0.0')) {
    Write-Host 'Reiniciando la API para que acepte conexiones por WiFi...'
    $listening | ForEach-Object { Stop-Process -Id $_.OwningProcess -Force -ErrorAction SilentlyContinue }
    Start-Sleep -Seconds 2
    $listening = $null
}
if (-not $listening) {
    Start-Process powershell.exe -WindowStyle Minimized -ArgumentList @(
        '-NoProfile', '-ExecutionPolicy', 'Bypass', '-NoExit', '-File',
        (Join-Path $PSScriptRoot 'Start-LocalStore.ps1'), '-ListenAddress', '0.0.0.0')
}
$deadline = (Get-Date).AddMinutes(6)
while ($true) {
    try { if ((Invoke-WebRequest "http://${ip}:$port/health/ready" -UseBasicParsing -TimeoutSec 20).StatusCode -eq 200) { break } } catch { }
    if ((Get-Date) -ge $deadline) { throw 'La API no respondió por la IP WiFi. Revisa la ventana minimizada de PowerShell.' }
    Start-Sleep -Seconds 4
}

$defines = @{ API_BASE_URL = "http://${ip}:$port/api" } | ConvertTo-Json
[IO.File]::WriteAllText((Join-Path $project 'mobile/.wifi-api.json'), $defines, (New-Object Text.UTF8Encoding $false))
Write-Host "API lista por WiFi en http://${ip}:$port  (el celular debe estar en la misma red)"
