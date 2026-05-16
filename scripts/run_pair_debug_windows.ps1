$ErrorActionPreference = 'Stop'

$projectRoot = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path

function Invoke-FlutterBuild {
  param(
    [Parameter(Mandatory = $true)]
    [string]$BuildDir,

    [Parameter(Mandatory = $true)]
    [string]$Target
  )

  flutter config --build-dir=$BuildDir | Out-Host
  flutter build windows -t $Target --debug
  if ($LASTEXITCODE -ne 0) {
    throw "flutter build failed for $Target with exit code $LASTEXITCODE"
  }
}

try {
  Push-Location $projectRoot

  Invoke-FlutterBuild -BuildDir 'build_master_debug' -Target 'lib/main_master.dart'
  Invoke-FlutterBuild -BuildDir 'build_student_debug' -Target 'lib/main_student.dart'
} finally {
  flutter config --build-dir=build | Out-Host
  Pop-Location
}

$masterExe = Join-Path $projectRoot 'build_master_debug\windows\x64\runner\Debug\RemoteClassDev.exe'
$studentExe = Join-Path $projectRoot 'build_student_debug\windows\x64\runner\Debug\RemoteClassDev.exe'

if (-not (Test-Path $masterExe)) {
  throw "Master executable was not found: $masterExe"
}
if (-not (Test-Path $studentExe)) {
  throw "Student executable was not found: $studentExe"
}

Start-Process -FilePath $masterExe -WorkingDirectory (Split-Path $masterExe)
Start-Sleep -Seconds 1
Start-Process -FilePath $studentExe -WorkingDirectory (Split-Path $studentExe)
