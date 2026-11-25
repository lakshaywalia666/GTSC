. "$PSScriptRoot\env.ps1"
$gtscPublic = Join-Path $gtscProjectRoot 'backend\public'
foreach ($gtscClientFolder in @('customer','owner-client')) {
    $gtscClientRoot = Join-Path $gtscPublic $gtscClientFolder
    $gtscMainScript = Join-Path $gtscClientRoot 'main.dart.js'
    if (!(Test-Path -LiteralPath $gtscMainScript)) { throw "Build the $gtscClientFolder website first." }
    $gtscMainHash = (Get-FileHash -LiteralPath $gtscMainScript -Algorithm SHA256).Hash.Substring(0,16).ToLowerInvariant()
    $gtscMainName = "main.$gtscMainHash.dart.js"
    Copy-Item -LiteralPath $gtscMainScript -Destination (Join-Path $gtscClientRoot $gtscMainName) -Force
    foreach ($gtscEntryFile in @('flutter_bootstrap.js','index.html')) {
        $gtscEntryPath = Join-Path $gtscClientRoot $gtscEntryFile
        $gtscEntryText = [IO.File]::ReadAllText($gtscEntryPath)
        if (!$gtscEntryText.Contains('"mainJsPath":')) { throw "Missing Flutter build configuration in $gtscEntryPath" }
        $gtscEntryText = [regex]::Replace($gtscEntryText, '"mainJsPath":"[^"]+"', ('"mainJsPath":"' + $gtscMainName + '"'))
        $gtscEntryText = [regex]::Replace($gtscEntryText, 'href="main(?:\.[a-f0-9]{16})?\.dart\.js"', ('href="' + $gtscMainName + '"'))
        [IO.File]::WriteAllText($gtscEntryPath,$gtscEntryText,[Text.UTF8Encoding]::new($false))
    }
}
$gtscAssets = @()
$gtscHashes = @()
$gtscHeadersPath = Join-Path $gtscPublic '.htaccess'
if (Test-Path -LiteralPath $gtscHeadersPath) {
    $gtscHashes += '.htaccess' + (Get-FileHash -LiteralPath $gtscHeadersPath -Algorithm SHA256).Hash
}
foreach ($gtscAppFolder in @('customer','owner-client')) {
    $gtscStaticRoot = Join-Path $gtscPublic $gtscAppFolder
    if (!(Test-Path -LiteralPath (Join-Path $gtscStaticRoot 'index.html'))) { throw "Build the $gtscAppFolder website first." }
    foreach ($gtscStaticFile in Get-ChildItem -LiteralPath $gtscStaticRoot -Recurse -File | Sort-Object FullName) {
        $gtscRelative = $gtscStaticFile.FullName.Substring($gtscPublic.Length).Replace([IO.Path]::DirectorySeparatorChar,[char]'/')
        if ($gtscRelative.Contains('/assets/demo/') -or $gtscStaticFile.Extension -in @('.map','.symbols','.pdf')) { continue }
        $gtscAssets += $gtscRelative
        $gtscHashes += $gtscRelative + (Get-FileHash -LiteralPath $gtscStaticFile.FullName -Algorithm SHA256).Hash
    }
}
foreach ($gtscSupportFile in Get-ChildItem -LiteralPath (Join-Path $PSScriptRoot 'webapp') -File | Sort-Object Name) {
    $gtscHashes += $gtscSupportFile.Name + (Get-FileHash -LiteralPath $gtscSupportFile.FullName -Algorithm SHA256).Hash
}
$gtscRevisionInput = [Text.Encoding]::UTF8.GetBytes(($gtscHashes -join ''))
$gtscHasher = [Security.Cryptography.SHA256]::Create()
try { $gtscRevision = [BitConverter]::ToString($gtscHasher.ComputeHash($gtscRevisionInput)).Replace('-','').Substring(0,16).ToLowerInvariant() } finally { $gtscHasher.Dispose() }
$gtscWorker = [IO.File]::ReadAllText((Join-Path $PSScriptRoot 'webapp\sw-template.js')).Replace('__REVISION__',$gtscRevision).Replace('__ASSETS__',(ConvertTo-Json -InputObject @($gtscAssets) -Compress))
Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'webapp\offline.html') -Destination (Join-Path $gtscPublic 'webapp-offline.html') -Force
Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'webapp\offline.css') -Destination (Join-Path $gtscPublic 'webapp-offline.css') -Force
Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'webapp\reconnect.js') -Destination (Join-Path $gtscPublic 'webapp-reconnect.js') -Force
[IO.File]::WriteAllText((Join-Path $gtscPublic 'gtsc-sw.js'),$gtscWorker,[Text.UTF8Encoding]::new($false))
Write-Output "Web app installation support prepared: $gtscRevision"
