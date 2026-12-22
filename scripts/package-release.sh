#!/usr/bin/env bash
# Build the Release app and package it as a drag-to-install disk image.
#
#   scripts/package-release.sh [DIST] [VERSION]
#
# Writes Stats-<version>-arm64.dmg and SHA256SUMS to DIST (default: dist), which
# must be empty or not exist. VERSION, when given, must match project.yml.
#
# SIGNING_IDENTITY  codesign identity; default: the first "Developer ID
#                   Application" one in the keychain, else ad hoc ("-").
# NOTARY_KEY_PATH, NOTARY_KEY_ID, NOTARY_ISSUER_ID
#                   App Store Connect team API key. With all three the image is
#                   notarized and stapled.
# REQUIRE_NOTARIZED=1  fail instead of producing an image that isn't notarized.

set -euo pipefail

fail() {
  printf 'error: %s\n' "$*" >&2
  exit 1
}

cd "$(dirname -- "$0")/.."
dist=${1:-dist}
expected=${2:-}
app=build/Build/Products/Release/Stats.app

mkdir -p "$dist"
[[ -z $(ls -A "$dist") ]] || fail "$dist is not empty"

identity=${SIGNING_IDENTITY:-}
if [[ -z $identity ]]; then
  identity=$(security find-identity -v -p codesigning |
    awk '/"Developer ID Application: /{ print $2; exit }')
fi
identity=${identity:--}

notarize=
if [[ -n ${NOTARY_KEY_PATH:-} && -n ${NOTARY_KEY_ID:-} && -n ${NOTARY_ISSUER_ID:-} ]]; then
  [[ $identity != - ]] || fail 'notarization needs a Developer ID Application identity'
  notarize=1
elif [[ ${REQUIRE_NOTARIZED:-} == 1 ]]; then
  fail 'a release must be notarized: set NOTARY_KEY_PATH, NOTARY_KEY_ID and NOTARY_ISSUER_ID'
fi

xcodegen generate
xcodebuild build -quiet -scheme Stats -configuration Release \
  -destination 'generic/platform=macOS' -derivedDataPath build

version=$(/usr/libexec/PlistBuddy -c 'Print CFBundleShortVersionString' "$app/Contents/Info.plist")
[[ -z $expected || $version == "$expected" ]] ||
  fail "built version $version, expected $expected"

stage=$(mktemp -d)
trap 'rm -rf "$stage"' EXIT
ditto "$app" "$stage/Stats.app"
ln -s /Applications "$stage/Applications"

# Notarization needs a secure timestamp, which ad hoc signatures cannot have.
timestamp=--timestamp
[[ $identity != - ]] || timestamp=--timestamp=none
# Re-signing without entitlements also drops the get-task-allow entitlement that
# Xcode adds to local builds and the notary service rejects.
codesign --force --options runtime "$timestamp" --sign "$identity" "$stage/Stats.app"
codesign --verify --deep --strict "$stage/Stats.app"

dmg="$dist/Stats-$version-arm64.dmg"
hdiutil create -quiet -volname Stats -srcfolder "$stage" -format UDZO "$dmg"
hdiutil verify -quiet "$dmg"

if [[ $identity != - ]]; then
  codesign --force "$timestamp" --sign "$identity" "$dmg"
fi

if [[ -n $notarize ]]; then
  credentials=(--key "$NOTARY_KEY_PATH" --key-id "$NOTARY_KEY_ID" --issuer "$NOTARY_ISSUER_ID")
  result=$(xcrun notarytool submit "$dmg" "${credentials[@]}" --wait --timeout 30m --output-format json) ||
    { printf '%s\n' "$result" >&2; fail 'notarytool failed'; }
  # notarytool can exit 0 for a rejected submission, so read the status.
  status=$(plutil -extract status raw -o - - <<<"$result")
  if [[ $status != Accepted ]]; then
    xcrun notarytool log "$(plutil -extract id raw -o - - <<<"$result")" "${credentials[@]}" >&2 || true
    fail "notarization ended as $status"
  fi
  xcrun stapler staple "$dmg"
  spctl --assess --type open --context context:primary-signature --verbose "$dmg"
else
  echo 'warning: not notarized, so other Macs will block the first launch' >&2
fi

(cd "$dist" && shasum -a 256 ./*.dmg | sed 's# \./# #' >SHA256SUMS)
echo "$dmg"
