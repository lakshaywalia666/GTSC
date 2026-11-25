. "$PSScriptRoot\env.ps1"
Push-Location (Join-Path $gtscProjectRoot 'backend')
try { & (Join-Path $gtscToolsRoot 'php\php.exe') artisan test --compact; if ($LASTEXITCODE -ne 0) { throw 'Backend tests failed' } } finally { Pop-Location }
Push-Location (Join-Path $gtscProjectRoot 'customer_app')
try {
    flutter analyze --no-pub
    if ($LASTEXITCODE -ne 0) { throw 'Flutter analysis failed' }
    flutter test --no-pub
    if ($LASTEXITCODE -ne 0) { throw 'Flutter tests failed' }
} finally { Pop-Location }
& "$PSScriptRoot\test-webapp.ps1"
