[CmdletBinding()]
param(
    [Parameter(Mandatory=$true)][uri]$ApiBaseUrl,
    [string]$JavaDirectory = $env:JAVA_HOME,
    [switch]$Distribution,
    [string]$ReleaseRepository,
    [ValidateRange(2, 2100000000)][int]$BuildNumber = 2
)
$ErrorActionPreference = 'Stop'
if (-not $ApiBaseUrl.IsAbsoluteUri -or $ApiBaseUrl.Scheme -ne 'https' -or $ApiBaseUrl.UserInfo -or $ApiBaseUrl.Query -or $ApiBaseUrl.Fragment) {
    throw 'Indica una URL HTTPS absoluta, sin credenciales, parámetros ni fragmento.'
}
if (-not $JavaDirectory -or -not (Test-Path -LiteralPath (Join-Path $JavaDirectory 'bin\java.exe'))) {
    throw 'Indica -JavaDirectory con un JDK compatible con Gradle 9.3.1.'
}
if ($Distribution) {
    if ($ReleaseRepository -notmatch '^[A-Za-z0-9_-]+/[A-Za-z0-9_.-]+$') {
        throw 'Indica -ReleaseRepository como propietario/repositorio.'
    }
    if (-not $env:ECOMMERCE_KEYSTORE -or -not (Test-Path -LiteralPath $env:ECOMMERCE_KEYSTORE -PathType Leaf) -or
        -not $env:ECOMMERCE_STORE_PASSWORD -or -not $env:ECOMMERCE_KEY_ALIAS -or -not $env:ECOMMERCE_KEY_PASSWORD) {
        throw 'Configura el almacén y las credenciales de firma de distribución.'
    }
}
$previousJava = $env:JAVA_HOME
$previousPath = $env:Path
Push-Location (Join-Path $PSScriptRoot '..\mobile')
try {
    $env:JAVA_HOME = $JavaDirectory
    $env:Path = (Join-Path $JavaDirectory 'bin') + ';' + $previousPath
    # Explicit invocation only. Preserve incremental outputs; no clean or watcher.
    $arguments = @('build', 'apk', "--dart-define=API_BASE_URL=$($ApiBaseUrl.AbsoluteUri)")
    if ($Distribution) {
        $arguments += @('--release', "--build-number=$BuildNumber", "--dart-define=APP_RELEASE_REPOSITORY=$ReleaseRepository")
    } else {
        $arguments += '--debug'
    }
    & flutter @arguments
    if ($LASTEXITCODE -ne 0) { throw "Compilación fallida: $LASTEXITCODE" }
    if ($Distribution) {
        Copy-Item -LiteralPath 'build/app/outputs/flutter-apk/app-release.apk' -Destination 'build/app/outputs/flutter-apk/ecommerce-android.apk'
    }
} finally {
    Pop-Location
    $env:JAVA_HOME = $previousJava
    $env:Path = $previousPath
}
