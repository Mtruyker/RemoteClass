$ErrorActionPreference = 'Stop'

flutter config --build-dir=build_master_debug | Out-Host
try {
  flutter run -d windows -t lib/main_master.dart
} finally {
  flutter config --build-dir=build | Out-Host
}
