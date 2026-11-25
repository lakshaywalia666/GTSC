. "$PSScriptRoot\env.ps1"
Push-Location (Join-Path $gtscProjectRoot 'customer_app')
try {
    flutter build web --release --no-web-resources-cdn --dart-define=GTSC_DEMO=false --base-href=/customer/
    if ($LASTEXITCODE -ne 0) { throw 'Customer website build failed.' }
    $gtscWebTarget = Join-Path $gtscProjectRoot 'backend\public\customer'
    New-Item -ItemType Directory -Path $gtscWebTarget -Force | Out-Null
    Copy-Item -Path (Join-Path $gtscProjectRoot 'customer_app\build\web\*') -Destination $gtscWebTarget -Recurse -Force
    Write-Output "Shared customer website built at $gtscWebTarget"
} finally { Pop-Location }
