#!/bin/bash
set -euo pipefail

project_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
build_dir="$(mktemp -d "${TMPDIR:-/tmp}/earbud-share.XXXXXXXX")"
trap 'rm -rf "$build_dir"' EXIT

app_bundle="$build_dir/Earbud Share.app"
iconset="$build_dir/EarbudShare.iconset"
destination="$project_dir/dist/Earbud Share.app"
mkdir -p "$app_bundle/Contents/MacOS" "$app_bundle/Contents/Resources" "$iconset"

for architecture in arm64 x86_64; do
    xcrun swiftc -swift-version 6 -target "$architecture-apple-macosx14.0" \
        -O -warnings-as-errors \
        "$project_dir/Sources/AudioRouting.swift" \
        "$project_dir/Sources/EarbudShare.swift" \
        -o "$build_dir/EarbudShare-$architecture"
done

xcrun lipo -create "$build_dir/EarbudShare-arm64" "$build_dir/EarbudShare-x86_64" \
    -output "$app_bundle/Contents/MacOS/EarbudShare"

xcrun swift "$project_dir/scripts/MakeIcon.swift" "$build_dir/icon.png"
for size in 16 32 128 256 512; do
    sips -z "$size" "$size" "$build_dir/icon.png" \
        --out "$iconset/icon_${size}x${size}.png" >/dev/null
    double_size="$((size * 2))"
    sips -z "$double_size" "$double_size" "$build_dir/icon.png" \
        --out "$iconset/icon_${size}x${size}@2x.png" >/dev/null
done
iconutil -c icns "$iconset" -o "$app_bundle/Contents/Resources/EarbudShare.icns"

cp "$project_dir/Resources/Info.plist" "$app_bundle/Contents/Info.plist"
cp "$project_dir/LICENSE" "$app_bundle/Contents/Resources/LICENSE"
codesign --force --sign - "$app_bundle"

mkdir -p "$project_dir/dist"
ditto "$app_bundle" "$destination"
codesign --verify --strict --all-architectures "$destination"
printf 'Built %s\n' "$destination"
