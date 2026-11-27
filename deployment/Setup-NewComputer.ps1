# Instalación única en una computadora nueva. Es seguro volver a ejecutarlo:
# conserva secretos, base de datos y clave existentes.
$ErrorActionPreference = 'Stop'
$project = Split-Path -Parent $PSScriptRoot
Set-Location -LiteralPath $project

Write-Host '== 1/6 Revisando programas necesarios'
$missing = @()
foreach ($tool in 'docker', 'dotnet', 'python', 'flutter', 'adb') {
    if (-not (Get-Command $tool -ErrorAction SilentlyContinue)) { $missing += $tool }
}
if (-not (Get-Command adb -ErrorAction SilentlyContinue) -and
    (Test-Path (Join-Path $env:LOCALAPPDATA 'Android\Sdk\platform-tools\adb.exe'))) {
    $missing = $missing | Where-Object { $_ -ne 'adb' }
}
if ($missing) {
    throw "Faltan programas: $($missing -join ', '). Revisa la sección 'Computadora nueva' del README."
}
$sdk = (& dotnet --list-sdks) -match '^10\.'
if (-not $sdk) { throw 'Falta el SDK de .NET 10 (dotnet --list-sdks no muestra 10.x).' }

Write-Host '== 2/6 Generando secretos locales en .local (no se suben a Git)'
& python deployment/prepare_local.py
if ($LASTEXITCODE -ne 0) { throw 'No se pudieron crear los secretos locales.' }

Write-Host '== 3/6 Iniciando Docker y PostgreSQL'
$null = & docker info --format '{{.ServerVersion}}' 2>$null
if ($LASTEXITCODE -ne 0) { throw 'Abre Docker Desktop y espera a que diga "Engine running".' }
& docker compose -f deployment/compose.yaml up -d --wait db
if ($LASTEXITCODE -ne 0) { throw 'PostgreSQL no arrancó.' }

Write-Host '== 4/6 Instalando módulos de Odoo (la primera vez tarda varios minutos)'
& docker compose -f deployment/compose.yaml stop odoo 2>$null | Out-Null
& docker compose -f deployment/compose.yaml run --rm odoo odoo --config=/run/secrets/odoo_config `
    '--addons-path=/usr/lib/python3/dist-packages/odoo/addons,/mnt/extra-addons' `
    -i sale_management,stock,mobile_checkout --without-demo=True --stop-after-init --no-http --log-level=warn
if ($LASTEXITCODE -ne 0) { throw 'La instalación de módulos de Odoo falló.' }
& docker compose -f deployment/compose.yaml up -d --wait odoo
if ($LASTEXITCODE -ne 0) { throw 'Odoo no arrancó.' }

Write-Host '== 5/6 Creando cuenta técnica de integración y clave sin caducidad'
if (-not (Test-Path '.local/odoo-integration.json')) {
    & python deployment/verify_odoo.py
    if ($LASTEXITCODE -ne 0) { throw 'No se pudo crear la cuenta técnica en Odoo.' }
}
& python deployment/renew_development_key.py --persistent
if ($LASTEXITCODE -ne 0) { throw 'No se pudo crear la clave de integración.' }

Write-Host '== 6/6 Compilando la API y descargando paquetes Flutter'
& dotnet build backend/src/ECommerce.WebApi --artifacts-path artifacts/dotnet-gallery -v q
if ($LASTEXITCODE -ne 0) { throw 'La API no compiló.' }
Push-Location mobile
try { & flutter pub get; if ($LASTEXITCODE -ne 0) { throw 'flutter pub get falló.' } } finally { Pop-Location }

Write-Host ''
Write-Host 'Listo. Usuario de Odoo: admin  |  contraseña: contenido de .local/odoo-admin.txt'
Write-Host 'Odoo: http://127.0.0.1:18069   Productos: python deployment/manage_catalog.py --help'
Write-Host 'Para usar la app: conecta el celular por USB y presiona F5 en VS Code.'
