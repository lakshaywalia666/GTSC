. "$PSScriptRoot\env.ps1"
$gtscNodeCommand = Get-Command node -ErrorAction SilentlyContinue
$gtscNode = if ($gtscNodeCommand) { $gtscNodeCommand.Source } else { Join-Path $env:USERPROFILE '.cache\codex-runtimes\codex-primary-runtime\dependencies\node\bin\node.exe' }
if (!(Test-Path -LiteralPath $gtscNode)) { throw 'Node.js is required to run the web app privacy tests.' }
& $gtscNode --test (Join-Path $PSScriptRoot 'test-webapp.mjs')
if ($LASTEXITCODE -ne 0) { throw 'Web app privacy tests failed.' }
