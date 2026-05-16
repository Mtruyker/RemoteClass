#!/usr/bin/env bash
set -euo pipefail

if ! command -v rpmbuild >/dev/null 2>&1; then
  echo "rpmbuild is required to build the RedOS package." >&2
  exit 1
fi

project_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
version="$(awk '/^version:/ {print $2}' "$project_root/pubspec.yaml" | cut -d+ -f1)"
dist_root="$project_root/dist"
package_root="$dist_root/linux/student_redos_rpm"
topdir="$package_root/rpmbuild"
payload="$topdir/SOURCES/payload"
bundle_dir="$project_root/build/linux/x64/release/bundle"
rpm="$dist_root/remoteclass-student-redos-${version}-1.x86_64.rpm"

bash "$project_root/scripts/build_student_redos.sh"

rm -rf "$package_root" "$rpm"
mkdir -p \
  "$payload/opt/remoteclass/student" \
  "$payload/usr/bin" \
  "$payload/usr/share/applications" \
  "$payload/etc/xdg/autostart" \
  "$topdir/BUILD" \
  "$topdir/BUILDROOT" \
  "$topdir/RPMS" \
  "$topdir/SPECS" \
  "$topdir/SRPMS" \
  "$dist_root"

cp -a "$bundle_dir/." "$payload/opt/remoteclass/student/"
ln -s /opt/remoteclass/student/RemoteClassStudent "$payload/usr/bin/remoteclass-student"

cat > "$payload/usr/share/applications/remoteclass-student.desktop" <<'DESKTOP'
[Desktop Entry]
Type=Application
Name=RemoteClass Student
Comment=Student client for RemoteClass
Exec=/opt/remoteclass/student/RemoteClassStudent
Terminal=false
Categories=Education;Network;
StartupWMClass=RemoteClassStudent
DESKTOP

cp "$payload/usr/share/applications/remoteclass-student.desktop" \
  "$payload/etc/xdg/autostart/remoteclass-student.desktop"

cat > "$topdir/SPECS/remoteclass-student.spec" <<SPEC
Name: remoteclass-student
Version: $version
Release: 1%{?dist}
Summary: RemoteClass Student Service for RedOS
License: Proprietary
Requires: gtk3, libstdc++
BuildArch: x86_64

%description
Student client for classroom management.

%prep

%build

%install
rm -rf %{buildroot}
mkdir -p %{buildroot}
cp -a %{_sourcedir}/payload/. %{buildroot}/

%files
/opt/remoteclass/student
/usr/bin/remoteclass-student
/usr/share/applications/remoteclass-student.desktop
/etc/xdg/autostart/remoteclass-student.desktop
SPEC

rpmbuild --define "_topdir $topdir" -bb "$topdir/SPECS/remoteclass-student.spec"

built_rpm="$(find "$topdir/RPMS" -type f -name 'remoteclass-student-*.rpm' | head -n 1)"
if [[ -z "$built_rpm" || ! -f "$built_rpm" ]]; then
  echo "Package was not created under $topdir/RPMS" >&2
  exit 1
fi

cp "$built_rpm" "$rpm"
echo "RedOS Student package created: $rpm"
