param([int]$Port = 8000)
. "$PSScriptRoot\env.ps1"
Set-Location (Join-Path $gtscProjectRoot 'backend')
& (Join-Path $gtscToolsRoot 'php\php.exe') artisan serve --host=127.0.0.1 --port=$Port --no-reload
