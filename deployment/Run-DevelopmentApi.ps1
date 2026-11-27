param(
    [ValidateRange(1024,65535)][int]$Port = 18083,
    [string]$EntryPath,
    [string]$ListenAddress = '0.0.0.0',
    [switch]$PublicPreview
)
$ErrorActionPreference = 'Stop'
$parsedAddress = $null
if (-not [Net.IPAddress]::TryParse($ListenAddress, [ref]$parsedAddress) -or
    $parsedAddress.AddressFamily -ne [Net.Sockets.AddressFamily]::InterNetwork) {
    throw 'ListenAddress debe ser una dirección IPv4 local explícita.'
}
$bytes = $parsedAddress.GetAddressBytes()
$privateAddress = $bytes[0] -eq 10 -or
    ($bytes[0] -eq 172 -and $bytes[1] -ge 16 -and $bytes[1] -le 31) -or
    ($bytes[0] -eq 192 -and $bytes[1] -eq 168)
if ($ListenAddress -ne '127.0.0.1' -and $ListenAddress -ne '0.0.0.0' -and -not $privateAddress) {
    throw 'El servidor de desarrollo solo admite loopback o una IPv4 privada; producción requiere su propio despliegue HTTPS.'
}
$projectRoot = Split-Path -Parent $PSScriptRoot
$entry = Join-Path $projectRoot 'backend/src/ECommerce.WebApi/bin/Debug/net10.0/ECommerce.WebApi.dll'
if ($EntryPath) {
    $entry = if ([IO.Path]::IsPathRooted($EntryPath)) { $EntryPath } else { Join-Path $projectRoot $EntryPath }
}
if (-not (Test-Path -LiteralPath $entry)) { throw 'Compila primero ECommerce.WebApi en Debug.' }
$credentials = Get-Content -Raw -LiteralPath (Join-Path $projectRoot '.local/odoo-integration.json') | ConvertFrom-Json
$env:ASPNETCORE_ENVIRONMENT = 'Development'
$env:Hosting__PublicPreview = $PublicPreview.IsPresent.ToString()
$env:ASPNETCORE_URLS = "http://${ListenAddress}:$Port"
$env:Odoo__BaseUrl = 'http://127.0.0.1:18069/'
$env:Odoo__Database = 'ecommerce_odoo'
$env:Odoo__ApiKey = $credentials.key
$env:Identity__ConnectionString = 'Data Source=' + (Join-Path $projectRoot '.local/android-buyers-development.db')
$env:Identity__Initialize = 'true'
try {
    & dotnet $entry
} finally {
    Remove-Item Env:Odoo__ApiKey -ErrorAction SilentlyContinue
}
