$ErrorActionPreference = 'Stop'

$projectRoot = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$buildWindows = Join-Path $projectRoot 'build\windows'

if (Test-Path $buildWindows) {
  Remove-Item -LiteralPath $buildWindows -Recurse -Force
}

$env:REMOTE_CLASS_APP = 'student'
flutter build windows -t lib/main_student.dart --release
if ($LASTEXITCODE -ne 0) {
  throw "flutter build failed with exit code $LASTEXITCODE"
}

$exe = Join-Path $projectRoot 'build\windows\x64\runner\Release\RemoteClassStudent.exe'
if (-not (Test-Path $exe)) {
  throw "Expected build output was not found: $exe"
}
Write-Host "Student build created: $exe"
