#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
if [[ -f .env ]]; then
    set -a
    source .env
    set +a
fi
tag=${1:?Usage: ./release.sh TAG ACTIONS_RUN_ID}
run=${2:?Pass the successful tagged Build and test run ID}
: "${SIGNING_IDENTITY:?Set to your Developer ID Application certificate name}"
: "${NOTARY_PROFILE:?Set to your local notarytool Keychain profile name}"
repo=kreuzhofer/meeting-bell
commit=$(git rev-parse "$tag^{commit}")
metadata=$(gh api "repos/$repo/actions/runs/$run" --jq '[.path,.event,.head_branch,.head_sha,.conclusion] | join(" ")')
[[ "$metadata" == ".github/workflows/build.yml push $tag $commit success" ]] || {
    echo 'Expected a successful build.yml push run for the specified release tag and commit.' >&2
    exit 1
}
stage=$(mktemp -d)
candidate_mount=""
cleanup() {
    if [[ -n "$candidate_mount" ]]; then hdiutil detach "$candidate_mount" -quiet >/dev/null 2>&1 || true; fi
    rm -rf "$stage"
}
trap cleanup EXIT
gh run download "$run" -R "$repo" -n macos-universal-candidate -D "$stage"
candidate_mount="$stage/candidate"
mkdir "$candidate_mount"
hdiutil attach "$stage/Meeting Bell.dmg" -nobrowse -readonly -mountpoint "$candidate_mount" >/dev/null
ditto "$candidate_mount/Meeting Bell.app" "$stage/Meeting Bell.app"
hdiutil detach "$candidate_mount" -quiet
candidate_mount=""
app="$stage/Meeting Bell.app"
version=$(/usr/libexec/PlistBuddy -c 'Print CFBundleShortVersionString' "$app/Contents/Info.plist")
[[ "$tag" == "v$version" && "$SIGNING_IDENTITY" == "Developer ID Application: "* ]]
archs=$(lipo -archs "$app/Contents/MacOS/MeetingBell")
for required in arm64 x86_64; do
    [[ " $archs " == *" $required "* ]] || { echo "Missing $required slice" >&2; exit 1; }
done
codesign --force --options runtime --timestamp --entitlements entitlements.plist --sign "$SIGNING_IDENTITY" "$app"
codesign --verify --strict --verbose=2 "$app"
ditto -c -k --keepParent "$app" "$stage/submission.zip"
xcrun notarytool submit "$stage/submission.zip" --keychain-profile "$NOTARY_PROFILE" --wait
xcrun stapler staple "$app"
xcrun stapler validate "$app"
spctl --assess --type execute --verbose=2 "$app"
archive="Meeting-Bell-$version-macOS-universal.dmg"
./package-dmg.sh "$app" "$stage/$archive"
codesign --force --timestamp --sign "$SIGNING_IDENTITY" "$stage/$archive"
codesign --verify --strict --verbose=2 "$stage/$archive"
xcrun notarytool submit "$stage/$archive" --keychain-profile "$NOTARY_PROFILE" --wait
xcrun stapler staple "$stage/$archive"
xcrun stapler validate "$stage/$archive"
spctl --assess --type open --context context:primary-signature --verbose=2 "$stage/$archive"
(cd "$stage" && shasum -a 256 "$archive" > SHA256SUMS)
gh release create "$tag" --verify-tag -R "$repo" --title "Meeting Bell $version" --generate-notes "$stage/$archive" "$stage/SHA256SUMS"
