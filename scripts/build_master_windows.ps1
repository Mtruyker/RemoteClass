$ErrorActionPreference = 'Stop'

$projectRoot = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$buildWindows = Join-Path $projectRoot 'build\windows'

if (Test-Path $buildWindows) {
  Remove-Item -LiteralPath $buildWindows -Recurse -Force
}

$env:REMOTE_CLASS_APP = 'master'
flutter build windows -t lib/main_master.dart --release
if ($LASTEXITCODE -ne 0) {
  throw "flutter build failed with exit code $LASTEXITCODE"
}

$exe = Join-Path $projectRoot 'build\windows\x64\runner\Release\RemoteClassMaster.exe'
if (-not (Test-Path $exe)) {
  throw "Expected build output was not found: $exe"
}
Write-Host "Master build created: $exe"
