param([string]$ApiUrl='https://gtscshop.com/api/v1')
. "$PSScriptRoot\env.ps1"
Push-Location (Join-Path $gtscProjectRoot 'customer_app')
try {
    flutter build apk --debug --flavor customer --dart-define=GTSC_DEMO=false --dart-define="GTSC_API_URL=$ApiUrl"
    if ($LASTEXITCODE -ne 0) { throw 'Customer app build failed.' }
    Copy-Item -LiteralPath 'build\app\outputs\flutter-apk\app-customer-debug.apk' -Destination (Join-Path $gtscProjectRoot 'artifacts\GTSC-customer.apk') -Force
} finally { Pop-Location }
