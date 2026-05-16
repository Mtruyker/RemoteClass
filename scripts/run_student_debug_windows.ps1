$ErrorActionPreference = 'Stop'

flutter config --build-dir=build_student_debug | Out-Host
try {
  flutter run -d windows -t lib/main_student.dart
} finally {
  flutter config --build-dir=build | Out-Host
}
