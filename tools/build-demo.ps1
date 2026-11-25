. "$PSScriptRoot\env.ps1"
$gtscArtifacts = Join-Path $gtscProjectRoot 'artifacts'
New-Item -ItemType Directory -Path $gtscArtifacts -Force | Out-Null
Push-Location (Join-Path $gtscProjectRoot 'customer_app')
try {
    flutter build apk --debug --flavor customer --dart-define=GTSC_DEMO=true
    if ($LASTEXITCODE -ne 0) { throw 'Android demo build failed' }
    Copy-Item -LiteralPath 'build\app\outputs\flutter-apk\app-customer-debug.apk' -Destination (Join-Path $gtscArtifacts 'GTSC-demo.apk') -Force
    Write-Output (Join-Path $gtscArtifacts 'GTSC-demo.apk')
} finally { Pop-Location }
