#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
bundle="build/Meeting Bell.app"
mkdir -p "$bundle/Contents/MacOS" "$bundle/Contents/Resources" build/module-cache
slices=()
for arch in arm64 x86_64; do
    slice="build/MeetingBell-$arch"
    swiftc -O -target "$arch-apple-macosx14.0" -module-cache-path build/module-cache \
        main.swift ConferenceLink.swift AlertPlayer.swift -o "$slice"
    slices+=("$slice")
done
lipo -create "${slices[@]}" -output "$bundle/Contents/MacOS/MeetingBell"
cp Info.plist "$bundle/Contents/"
cp Resources/AppIcon.icns "$bundle/Contents/Resources/"
codesign --force --sign - "$bundle"
codesign --verify --strict "$bundle"
archs=$(lipo -archs "$bundle/Contents/MacOS/MeetingBell")
for required in arm64 x86_64; do
    [[ " $archs " == *" $required "* ]] || { echo "Missing $required slice" >&2; exit 1; }
done
