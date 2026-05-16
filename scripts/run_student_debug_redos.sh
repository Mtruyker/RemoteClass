#!/usr/bin/env bash
set -euo pipefail

project_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

cd "$project_root"
export REMOTE_CLASS_APP=student
flutter config --build-dir=build_student_linux_debug
trap 'flutter config --build-dir=build >/dev/null' EXIT
flutter run -d linux -t lib/main_student.dart
