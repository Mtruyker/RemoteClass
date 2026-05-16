#!/usr/bin/env bash
set -euo pipefail

project_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
build_linux="$project_root/build/linux"
binary="$project_root/build/linux/x64/release/bundle/RemoteClassStudent"

rm -rf "$build_linux"

cd "$project_root"
export REMOTE_CLASS_APP=student
flutter build linux -t lib/main_student.dart --release

if [[ ! -x "$binary" ]]; then
  echo "Expected build output was not found: $binary" >&2
  exit 1
fi

echo "RedOS Student build created: $binary"
