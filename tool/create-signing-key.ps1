# Creates a new local signing identity only when no identity exists.
# Existing installations can only be upgraded with their original signing key.
$ErrorActionPreference = 'Stop'
$projectRoot = Split-Path -Parent $PSScriptRoot
$androidRoot = Join-Path $projectRoot 'android'
$keyFile = Join-Path $androidRoot 'replog-release.jks'
$propertiesFile = Join-Path $androidRoot 'key.properties'
if ((Test-Path -LiteralPath $keyFile) -or (Test-Path -LiteralPath $propertiesFile)) {
    throw 'Signing files already exist. Preserve the original identity; no files changed.'
}
$keytool = if ($env:JAVA_HOME) { Join-Path $env:JAVA_HOME 'bin/keytool.exe' } else { 'keytool' }
$signingPassword = [Guid]::NewGuid().ToString('N') + [Guid]::NewGuid().ToString('N')
$env:REPLOG_SIGNING_SECRET = $signingPassword
try {
    & $keytool -genkeypair -keystore $keyFile -alias replog -keyalg RSA -keysize 3072 -validity 10000 -storepass:env REPLOG_SIGNING_SECRET -keypass:env REPLOG_SIGNING_SECRET -dname 'CN=RepLog Local Release, O=RepLog, C=PK'
    if ($LASTEXITCODE -ne 0) { throw 'Signing key generation failed.' }
    "storePassword=$signingPassword`nkeyPassword=$signingPassword`nkeyAlias=replog`nstoreFile=replog-release.jks" | Set-Content -LiteralPath $propertiesFile
    Write-Output 'Created local signing files. Keep them private and preserve them for updates.'
} finally {
    Remove-Item Env:REPLOG_SIGNING_SECRET -ErrorAction SilentlyContinue
    $signingPassword = $null
}
