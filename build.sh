#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
bundle="build/Meeting Bell.app"
mkdir -p "$bundle/Contents/MacOS" build/module-cache
slices=()
for arch in arm64 x86_64; do
    slice="build/MeetingBell-$arch"
    swiftc -O -target "$arch-apple-macosx14.0" -module-cache-path build/module-cache \
        main.swift ConferenceLink.swift -o "$slice"
    slices+=("$slice")
done
lipo -create "${slices[@]}" -output "$bundle/Contents/MacOS/MeetingBell"
cp Info.plist "$bundle/Contents/"
codesign --force --sign - "$bundle"
codesign --verify --strict "$bundle"
lipo "$bundle/Contents/MacOS/MeetingBell" -verify_arch arm64 x86_64
