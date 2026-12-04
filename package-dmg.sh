#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"

app_path=${1:?Usage: ./package-dmg.sh APP_PATH OUTPUT_DMG}
output=${2:?Usage: ./package-dmg.sh APP_PATH OUTPUT_DMG}
[[ "$app_path" == *.app && -d "$app_path" ]] || { echo "App bundle not found: $app_path" >&2; exit 1; }

app_filename=$(basename "$app_path")
volume_name=${app_filename%.app}
work=$(mktemp -d "${TMPDIR:-/tmp}/meeting-bell-dmg.XXXXXX")
mounted=""
cleanup() {
    if [[ -n "$mounted" ]]; then hdiutil detach "$mounted" -quiet >/dev/null 2>&1 || true; fi
    rm -rf "$work"
}
trap cleanup EXIT

stage="$work/root"
mount="/Volumes/$volume_name"
writable="$work/writable.dmg"
[[ ! -e "$mount" ]] || { echo "Volume already exists: $mount" >&2; exit 1; }
mkdir -p "$stage/.background" "$(dirname "$output")"
ditto "$app_path" "$stage/$app_filename"
ln -s /Applications "$stage/Applications"

# Finder uses the @2x image automatically on Retina displays.
sips -s format png packaging/dmg-background.svg --out "$stage/.background/background@2x.png" >/dev/null
sips -z 400 600 "$stage/.background/background@2x.png" --out "$stage/.background/background.png" >/dev/null

hdiutil create -volname "$volume_name" -srcfolder "$stage" -fs HFS+ -format UDRW "$writable" >/dev/null
hdiutil attach "$writable" -mountpoint "$mount" -nobrowse -readwrite >/dev/null
mounted="$mount"

osascript - "$volume_name" "$app_filename" <<'APPLESCRIPT'
on run argv
    set volumeName to item 1 of argv
    set appName to item 2 of argv
    tell application "Finder"
        tell disk volumeName
            open
            set current view of container window to icon view
            set toolbar visible of container window to false
            set statusbar visible of container window to false
            set bounds of container window to {100, 100, 700, 500}
            set viewOptions to icon view options of container window
            set arrangement of viewOptions to not arranged
            set icon size of viewOptions to 96
            set text size of viewOptions to 14
            set background picture of viewOptions to file ".background:background.png"
            set position of item appName of container window to {160, 200}
            set position of item "Applications" of container window to {440, 200}
            close
            open
            update without registering applications
            delay 1
            close
        end tell
    end tell
end run
APPLESCRIPT

sync
for attempt in 1 2 3 4 5; do
    if hdiutil detach "$mounted" -quiet; then
        mounted=""
        break
    fi
    /bin/sleep 1
done
[[ -z "$mounted" ]] || { echo "Could not detach the installer volume" >&2; exit 1; }

hdiutil convert "$writable" -format UDZO -imagekey zlib-level=9 -ov -o "$output" >/dev/null
hdiutil verify "$output" >/dev/null
echo "Created $output"
