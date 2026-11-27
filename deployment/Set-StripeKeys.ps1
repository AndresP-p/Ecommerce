# Guarda las claves de PRUEBA de Stripe sin escribirlas en el chat, en Git ni en texto plano.
# La clave secreta se cifra con DPAPI de Windows: solo tu usuario en esta compu puede descifrarla.
# (No se usa un hash: un hash no se puede revertir y la API necesita la clave original para cobrar.)
$ErrorActionPreference = 'Stop'
$project = Split-Path -Parent $PSScriptRoot
$target = Join-Path $project '.local/stripe.json'

Write-Host 'Claves en: https://dashboard.stripe.com/test/apikeys'
$publishable = (Read-Host 'Pega la clave publicable (pk_test_...)').Trim()
if ($publishable -notmatch '^pk_test_[A-Za-z0-9]+$') { throw 'La clave publicable debe empezar con pk_test_ (modo de prueba).' }

$secure = Read-Host 'Pega la clave secreta (sk_test_..., no se mostrará)' -AsSecureString
$plain = [Runtime.InteropServices.Marshal]::PtrToStringBSTR([Runtime.InteropServices.Marshal]::SecureStringToBSTR($secure))
try {
    if ($plain -notmatch '^(sk|rk)_test_[A-Za-z0-9]+$') { throw 'La clave secreta debe empezar con sk_test_ (modo de prueba).' }
} finally { $plain = $null }

New-Item -ItemType Directory -Force (Split-Path $target) | Out-Null
@{
    publishable_key      = $publishable
    secret_key_protected = (ConvertFrom-SecureString $secure)   # cifrada con DPAPI
    mode                 = 'test'
} | ConvertTo-Json | Set-Content -LiteralPath $target -Encoding utf8
Write-Host "Guardado cifrado en .local/stripe.json (ignorado por Git)."
