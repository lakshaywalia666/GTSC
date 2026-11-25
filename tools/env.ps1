$ErrorActionPreference = 'Stop'
$gtscProjectRoot = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..'))
$gtscToolsRoot = Join-Path $gtscProjectRoot '.tools'
$gtscFolders = @('tmp','pub-cache','gradle','android-home','android-legacy-home','composer-home','composer-cache','appdata','local-appdata')
foreach ($gtscFolder in $gtscFolders) { New-Item -ItemType Directory -Path (Join-Path $gtscToolsRoot $gtscFolder) -Force | Out-Null }
$env:TEMP = Join-Path $gtscToolsRoot 'tmp'
$env:TMP = $env:TEMP
$env:PYTHONDONTWRITEBYTECODE = '1'
$env:PUB_CACHE = Join-Path $gtscToolsRoot 'pub-cache'
$env:GRADLE_USER_HOME = Join-Path $gtscToolsRoot 'gradle'
# Older Android Gradle/SDK libraries use this parent directory for .android.
$env:ANDROID_SDK_HOME = Join-Path $gtscToolsRoot 'android-legacy-home'
$env:ANDROID_USER_HOME = Join-Path $env:ANDROID_SDK_HOME '.android'
New-Item -ItemType Directory -Path $env:ANDROID_USER_HOME -Force | Out-Null
$env:ANDROID_SDK_ROOT = Join-Path $gtscToolsRoot 'android-sdk'
$env:ANDROID_HOME = $env:ANDROID_SDK_ROOT
$env:COMPOSER_HOME = Join-Path $gtscToolsRoot 'composer-home'
$env:COMPOSER_CACHE_DIR = Join-Path $gtscToolsRoot 'composer-cache'
$env:APPDATA = Join-Path $gtscToolsRoot 'appdata'
$env:LOCALAPPDATA = Join-Path $gtscToolsRoot 'local-appdata'
$env:FLUTTER_SUPPRESS_ANALYTICS = 'true'
$env:DART_SUPPRESS_ANALYTICS = 'true'
$gtscJava = Get-ChildItem -LiteralPath (Join-Path $gtscToolsRoot 'java') -Directory -ErrorAction SilentlyContinue | Select-Object -First 1
if ($gtscJava) { $env:JAVA_HOME = $gtscJava.FullName }
$gtscBins = @((Join-Path $gtscToolsRoot 'php'), (Join-Path $gtscToolsRoot 'git\cmd'), (Join-Path $gtscToolsRoot 'flutter\bin'), (Join-Path $env:ANDROID_SDK_ROOT 'platform-tools'))
if ($gtscJava) { $gtscBins += Join-Path $env:JAVA_HOME 'bin' }
$env:PATH = ($gtscBins -join ';') + ';' + $env:PATH
