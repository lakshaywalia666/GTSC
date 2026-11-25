param([ValidateSet('customer','owner')][string]$Audience='customer',[string]$ApiUrl='https://gtscshop.com/api/v1')
. "$PSScriptRoot\env.ps1"
if (!(Test-Path -LiteralPath (Join-Path $gtscProjectRoot 'customer_app\android\key.properties'))) { throw 'Set up GTSC-owned release signing first. See android/key.properties.example.' }
Push-Location (Join-Path $gtscProjectRoot 'customer_app')
try {
    $gtscEntry = if ($Audience -eq 'owner') { 'lib/owner_main.dart' } else { 'lib/main.dart' }
    flutter build appbundle --release --flavor $Audience --target $gtscEntry --dart-define=GTSC_DEMO=false --dart-define="GTSC_API_URL=$ApiUrl"
    if ($LASTEXITCODE -ne 0) { throw 'Release build failed.' }
    Copy-Item -LiteralPath "build\app\outputs\bundle\${Audience}Release\app-$Audience-release.aab" -Destination (Join-Path $gtscProjectRoot "artifacts\GTSC-$Audience-release.aab") -Force
} finally { Pop-Location }
