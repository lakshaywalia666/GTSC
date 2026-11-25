. "$PSScriptRoot\env.ps1"
Push-Location (Join-Path $gtscProjectRoot 'customer_app')
try {
    flutter build web --release --no-web-resources-cdn --target lib/owner_main.dart --base-href=/owner-client/
    if ($LASTEXITCODE -ne 0) { throw 'Owner web build failed.' }
    $gtscOwnerWeb = Join-Path $gtscProjectRoot 'backend\public\owner-client'
    New-Item -ItemType Directory -Path $gtscOwnerWeb -Force | Out-Null
    Copy-Item -Path (Join-Path $gtscProjectRoot 'customer_app\build\web\*') -Destination $gtscOwnerWeb -Recurse -Force
    $gtscOwnerManifestPath = Join-Path $gtscOwnerWeb 'manifest.json'
    $gtscOwnerManifest = Get-Content -LiteralPath $gtscOwnerManifestPath -Raw | ConvertFrom-Json
    $gtscOwnerManifest.name = 'GTSC Studio'
    $gtscOwnerManifest.short_name = 'GTSC Studio'
    $gtscOwnerManifest.id = '/owner'
    $gtscOwnerManifest.start_url = '/owner'
    $gtscOwnerManifest.scope = '/owner'
    [IO.File]::WriteAllText($gtscOwnerManifestPath,($gtscOwnerManifest | ConvertTo-Json -Depth 8),[Text.UTF8Encoding]::new($false))
} finally { Pop-Location }
