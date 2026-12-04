#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."

work=$(mktemp -d "${TMPDIR:-/tmp}/meeting-bell-icon.XXXXXX")
trap 'rm -rf "$work"' EXIT
iconset="$work/AppIcon.iconset"
mkdir -p "$iconset" Resources

sips -s format png design/AppIcon.svg --out "$iconset/icon_512x512@2x.png" >/dev/null
while read -r name width height; do
    sips -z "$height" "$width" "$iconset/icon_512x512@2x.png" --out "$iconset/$name" >/dev/null
done <<'ICONS'
icon_16x16.png 16 16
icon_16x16@2x.png 32 32
icon_32x32.png 32 32
icon_32x32@2x.png 64 64
icon_128x128.png 128 128
icon_128x128@2x.png 256 256
icon_256x256.png 256 256
icon_256x256@2x.png 512 512
icon_512x512.png 512 512
ICONS

iconutil -c icns "$iconset" -o Resources/AppIcon.icns
