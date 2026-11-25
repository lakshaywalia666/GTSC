. "$PSScriptRoot\env.ps1"
$gtscBackend = Join-Path $gtscProjectRoot 'backend'
foreach ($gtscRequiredFile in @('customer\index.html','owner-client\index.html','gtsc-sw.js')) {
    if (!(Test-Path -LiteralPath (Join-Path $gtscBackend "public\$gtscRequiredFile"))) { throw 'Run tools/build-webapp.ps1 before packaging.' }
}
$gtscReleaseRoot = Join-Path $gtscProjectRoot ('artifacts\hostinger-' + (Get-Date -Format 'yyyyMMdd-HHmmss'))
if (Test-Path -LiteralPath $gtscReleaseRoot) { throw 'A release with this timestamp already exists.' }
$gtscPrivateApp = Join-Path $gtscReleaseRoot 'gtsc-app'
$gtscPublicRelease = Join-Path $gtscReleaseRoot 'public_html'
New-Item -ItemType Directory -Path $gtscPrivateApp,$gtscPublicRelease -Force | Out-Null
foreach ($gtscFolder in @('app','config','resources','routes')) {
    Copy-Item -LiteralPath (Join-Path $gtscBackend $gtscFolder) -Destination $gtscPrivateApp -Recurse
}
foreach ($gtscFolder in @('bootstrap\cache','database','storage\app\private','storage\app\public','storage\framework\cache\data','storage\framework\sessions','storage\framework\views','storage\logs')) {
    New-Item -ItemType Directory -Path (Join-Path $gtscPrivateApp $gtscFolder) -Force | Out-Null
}
Copy-Item -LiteralPath (Join-Path $gtscBackend 'database\migrations') -Destination (Join-Path $gtscPrivateApp 'database') -Recurse
Copy-Item -LiteralPath (Join-Path $gtscBackend 'bootstrap\app.php') -Destination (Join-Path $gtscPrivateApp 'bootstrap\app-core.php')
Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'webapp\bootstrap-hostinger.php') -Destination (Join-Path $gtscPrivateApp 'bootstrap\app.php')
Copy-Item -LiteralPath (Join-Path $gtscBackend 'bootstrap\providers.php') -Destination (Join-Path $gtscPrivateApp 'bootstrap')
foreach ($gtscFile in @('artisan','composer.json','composer.lock')) {
    Copy-Item -LiteralPath (Join-Path $gtscBackend $gtscFile) -Destination $gtscPrivateApp
}
Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'webapp\.env.production.example') -Destination $gtscPrivateApp
Get-ChildItem -LiteralPath (Join-Path $gtscBackend 'public') -Force | Copy-Item -Destination $gtscPublicRelease -Recurse
Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'webapp\index-hostinger.php') -Destination (Join-Path $gtscPublicRelease 'index.php') -Force
Copy-Item -LiteralPath (Join-Path $gtscProjectRoot 'docs\HOSTINGER.md') -Destination (Join-Path $gtscReleaseRoot 'DEPLOYMENT.md')
Push-Location $gtscPrivateApp
try {
    & php (Join-Path $gtscToolsRoot 'composer.phar') install --no-dev --no-interaction --no-scripts --prefer-dist --optimize-autoloader
    if ($LASTEXITCODE -ne 0) { throw 'Production dependency installation failed.' }
} finally { Pop-Location }
$gtscSensitiveFiles = Get-ChildItem -LiteralPath $gtscReleaseRoot -Recurse -Force -File | Where-Object {
    $_.Name -eq '.env' -or $_.Extension -in @('.sqlite','.log','.jks','.keystore') -or $_.Name -eq 'gtsc-private.php'
}
if ($gtscSensitiveFiles) { throw 'Unexpected private files in release. Packaging stopped.' }
foreach ($gtscBlockedPublic in @('admin','maker.php','get_report.php','storage','.env')) {
    if (Test-Path -LiteralPath (Join-Path $gtscPublicRelease $gtscBlockedPublic)) { throw "Unexpected legacy/private public file: $gtscBlockedPublic" }
}
Add-Type -AssemblyName System.IO.Compression.FileSystem
$gtscArchive = $gtscReleaseRoot + '.zip'
[IO.Compression.ZipFile]::CreateFromDirectory($gtscReleaseRoot,$gtscArchive,[IO.Compression.CompressionLevel]::Optimal,$false)
$gtscArchiveHash = (Get-FileHash -LiteralPath $gtscArchive -Algorithm SHA256).Hash
[IO.File]::WriteAllText($gtscArchive + '.sha256', $gtscArchiveHash, [Text.UTF8Encoding]::new($false))
Write-Output "Prepared Hostinger website package: $gtscArchive"
Write-Output 'No live domain, production database, mailbox or payment settings were changed.'
