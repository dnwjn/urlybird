#!/usr/bin/env bash
# Package a built app for a release:
#   dist/URLyBird-<version>.dmg  the app and an Applications shortcut, for people
#   dist/URLyBird-<version>.zip  the app alone, for Sparkle (and a future cask)
#   dist/SHA256SUMS              checksums of both
# Usage: scripts/package.sh "<path to URLy Bird.app>" <version>
set -euo pipefail

[ $# -eq 2 ] || { echo "usage: $0 <app> <version>" >&2; exit 1; }
app="$1"
version="$2"
[ -d "$app" ] || { echo "package: no app at $app" >&2; exit 1; }

root="$(cd "$(dirname "$0")/.." && pwd)"
dist="$root/dist"
dmg="URLyBird-$version.dmg"
zip="URLyBird-$version.zip"
mkdir -p "$dist"
rm -f "$dist/$dmg" "$dist/$zip" "$dist/SHA256SUMS"

# Sparkle's recommended zip for apps that aren't notarized.
ditto -c -k --sequesterRsrc --keepParent "$app" "$dist/$zip"

staging="$(mktemp -d)"
trap 'rm -rf "$staging"' EXIT
ditto "$app" "$staging/$(basename "$app")"
ln -s /Applications "$staging/Applications"
hdiutil create -quiet -volname "URLy Bird" -srcfolder "$staging" -format UDZO -ov "$dist/$dmg"

(cd "$dist" && shasum -a 256 "$dmg" "$zip" > SHA256SUMS)

echo "$dist/$dmg"
echo "$dist/$zip"
echo "$dist/SHA256SUMS"
