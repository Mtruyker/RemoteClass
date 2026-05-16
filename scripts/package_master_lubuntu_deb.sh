#!/usr/bin/env bash
set -euo pipefail

if ! command -v dpkg-deb >/dev/null 2>&1; then
  echo "dpkg-deb is required to build the Lubuntu package." >&2
  exit 1
fi

project_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
version="$(awk '/^version:/ {print $2}' "$project_root/pubspec.yaml" | cut -d+ -f1)"
arch="$(dpkg --print-architecture 2>/dev/null || echo amd64)"
dist_root="$project_root/dist"
package_root="$dist_root/linux/master_lubuntu_deb"
staging="$package_root/pkg"
bundle_dir="$project_root/build/linux/x64/release/bundle"
deb="$dist_root/remoteclass-master-lubuntu_${version}_${arch}.deb"

bash "$project_root/scripts/build_master_lubuntu.sh"

rm -rf "$package_root" "$deb"
mkdir -p \
  "$staging/DEBIAN" \
  "$staging/opt/remoteclass/master" \
  "$staging/usr/bin" \
  "$staging/usr/share/applications" \
  "$dist_root"

cp -a "$bundle_dir/." "$staging/opt/remoteclass/master/"
ln -s /opt/remoteclass/master/RemoteClassMaster "$staging/usr/bin/remoteclass-master"

cat > "$staging/usr/share/applications/remoteclass-master.desktop" <<'DESKTOP'
[Desktop Entry]
Type=Application
Name=RemoteClass Master
Comment=Teacher console for RemoteClass
Exec=/opt/remoteclass/master/RemoteClassMaster
Terminal=false
Categories=Education;Network;
StartupWMClass=RemoteClassMaster
DESKTOP

cat > "$staging/DEBIAN/control" <<CONTROL
Package: remoteclass-master
Version: $version
Section: education
Priority: optional
Architecture: $arch
Maintainer: RemoteClass
Depends: libgtk-3-0, libstdc++6
Description: RemoteClass Master Console for Lubuntu
 Teacher console for classroom management.
CONTROL

dpkg-deb --build "$staging" "$deb"

if [[ ! -f "$deb" ]]; then
  echo "Package was not created: $deb" >&2
  exit 1
fi

echo "Lubuntu Master package created: $deb"
