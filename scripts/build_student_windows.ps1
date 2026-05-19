$ErrorActionPreference = 'Stop'

$projectRoot = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$buildWindows = Join-Path $projectRoot 'build\windows'

function Test-WindowsSymlinkSupport {
  $testRoot = Join-Path ([System.IO.Path]::GetTempPath()) ("remoteclass-symlink-test-" + [guid]::NewGuid().ToString('N'))
  try {
    $target = Join-Path $testRoot 'target'
    $link = Join-Path $testRoot 'link'
    New-Item -ItemType Directory -Path $target -Force | Out-Null
    New-Item -ItemType SymbolicLink -Path $link -Target $target -ErrorAction Stop | Out-Null
    return $true
  } catch {
    return $false
  } finally {
    Remove-Item -LiteralPath $testRoot -Recurse -Force -ErrorAction SilentlyContinue
  }
}

if (-not (Test-WindowsSymlinkSupport)) {
  Write-Host "Flutter Windows plugins require symlink support." -ForegroundColor Yellow
  Write-Host "Enable Windows Developer Mode with: start ms-settings:developers"
  throw "Windows symlink support is disabled. Enable Developer Mode or run this PowerShell session as Administrator, then rerun the script."
}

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
