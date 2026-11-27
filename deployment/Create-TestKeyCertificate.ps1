param([Parameter(Mandatory=$true)][string]$OutputPath,[Parameter(Mandatory=$true)][string]$PasswordFile)
$ErrorActionPreference = 'Stop'
$taskPassword = [System.IO.File]::ReadAllText($PasswordFile).TrimEnd("`r","`n")
$taskRsa = [System.Security.Cryptography.RSA]::Create(2048)
$taskCertificate = $null
try {
    $taskRequest = [System.Security.Cryptography.X509Certificates.CertificateRequest]::new(
        'CN=ECommerce test key encryption', $taskRsa,
        [System.Security.Cryptography.HashAlgorithmName]::SHA256,
        [System.Security.Cryptography.RSASignaturePadding]::Pkcs1)
    $taskCertificate = $taskRequest.CreateSelfSigned([DateTimeOffset]::UtcNow.AddMinutes(-1),[DateTimeOffset]::UtcNow.AddDays(1))
    [System.IO.File]::WriteAllBytes($OutputPath,$taskCertificate.Export(
        [System.Security.Cryptography.X509Certificates.X509ContentType]::Pfx,$taskPassword))
} finally {
    if ($null -ne $taskCertificate) { $taskCertificate.Dispose() }
    $taskRsa.Dispose()
}
