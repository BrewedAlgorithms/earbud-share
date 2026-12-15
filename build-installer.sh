#!/bin/bash
set -euo pipefail

project_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
build_dir="$(mktemp -d "${TMPDIR:-/tmp}/earbud-share-installer.XXXXXXXX")"
trap 'rm -rf "$build_dir"' EXIT

"$project_dir/build.sh"
app="$project_dir/dist/Earbud Share.app"
info="$app/Contents/Info.plist"
version="$(plutil -extract CFBundleShortVersionString raw "$info")"
bundle_id="$(plutil -extract CFBundleIdentifier raw "$info")"
minimum_os="$(plutil -extract LSMinimumSystemVersion raw "$info")"

mkdir "$build_dir/payload"
ditto "$app" "$build_dir/payload/Earbud Share.app"
component="$build_dir/Earbud Share.pkg"
pkgbuild --root "$build_dir/payload" \
    --component-plist "$project_dir/Resources/InstallerComponents.plist" \
    --install-location /Applications --identifier "$bundle_id.pkg" \
    --version "$version" "$component"

requirements="$build_dir/requirements.plist"
plutil -create xml1 "$requirements"
plutil -insert os -json "[\"$minimum_os\"]" "$requirements"
plutil -insert arch -json '["arm64", "x86_64"]' "$requirements"

name="Earbud-Share-$version.pkg"
productbuild --product "$requirements" --package "$component" \
    --identifier "$bundle_id.installer" --version "$version" "$build_dir/$name"
mv "$build_dir/$name" "$project_dir/dist/$name"
printf 'Built %s\n' "$project_dir/dist/$name"
