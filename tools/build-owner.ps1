param([string]$ApiUrl='https://gtscshop.com/api/v1')
. "$PSScriptRoot\env.ps1"
Push-Location (Join-Path $gtscProjectRoot 'customer_app')
try {
    flutter build apk --debug --flavor owner --target lib/owner_main.dart --dart-define="GTSC_API_URL=$ApiUrl"
    if ($LASTEXITCODE -ne 0) { throw 'Owner app build failed.' }
    Copy-Item -LiteralPath 'build\app\outputs\flutter-apk\app-owner-debug.apk' -Destination (Join-Path $gtscProjectRoot 'artifacts\GTSC-owner.apk') -Force
} finally { Pop-Location }
