#!/usr/bin/env bash
# Build URLy Bird in release mode for Apple silicon and Intel, assemble
# dist/URLy Bird.app, stamp its version and ad hoc sign it. Prints the app's
# path last. Used by scripts/install.sh and by CI.
#
# Environment:
#   URLYBIRD_VERSION  release version X.Y.Z (CI sets it from the tag); strict.
#                     Unset: the tag on HEAD if it is vX.Y.Z, else 0.0.0-dev.
#   URLYBIRD_BUILD    build number; default: the commit count.
#   URLYBIRD_ED_PUBLIC_KEY, URLYBIRD_FEED_URL
#                     replace Sparkle's public key and feed URL in the built
#                     bundle only (for testing updates locally).
set -euo pipefail

root="$(cd "$(dirname "$0")/.." && pwd)"
cd "$root"

app_name="URLy Bird"
dist="$root/dist"
app="$dist/$app_name.app"
plist="$app/Contents/Info.plist"
strict='^[0-9]+\.[0-9]+\.[0-9]+$'

die() { echo "build-app: $*" >&2; exit 1; }

if [ -n "${URLYBIRD_VERSION:-}" ]; then
  [[ "$URLYBIRD_VERSION" =~ $strict ]] || die "URLYBIRD_VERSION must be X.Y.Z, got '$URLYBIRD_VERSION'"
  # A shallow clone counts too few commits, and updates would never look newer.
  [ "$(git rev-parse --is-shallow-repository)" = "false" ] || die "shallow clone: fetch the full history for a release build"
  version="$URLYBIRD_VERSION"
else
  tag="$(git describe --tags --exact-match --match 'v[0-9]*' 2>/dev/null || true)"
  if [[ "${tag#v}" =~ $strict ]]; then version="${tag#v}"; else version="0.0.0-dev"; fi
fi
build="${URLYBIRD_BUILD:-$(git rev-list --count HEAD)}"

arch=(--arch arm64 --arch x86_64)
swift build -c release "${arch[@]}" --product URLyBird
bin_dir="$(swift build -c release "${arch[@]}" --show-bin-path)"

rm -rf "$app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources" "$app/Contents/Frameworks"
cp "$bin_dir/URLyBird" "$app/Contents/MacOS/URLyBird"
[ -d "$bin_dir/Sparkle.framework" ] || die "Sparkle.framework not found in $bin_dir"
# ditto keeps the framework's symlinks and executable bits.
ditto "$bin_dir/Sparkle.framework" "$app/Contents/Frameworks/Sparkle.framework"
install_name_tool -add_rpath "@executable_path/../Frameworks" "$app/Contents/MacOS/URLyBird"
cp "$root/Resources/Info.plist" "$plist"
if [ -f "$root/Resources/AppIcon.icns" ]; then
  cp "$root/Resources/AppIcon.icns" "$app/Contents/Resources/AppIcon.icns"
fi
cp "$root/Resources/BirdGlyph.pdf" "$root/Resources/BirdGlyph-Large.pdf" "$app/Contents/Resources/"

/usr/libexec/PlistBuddy -c "Set :CFBundleShortVersionString $version" -c "Set :CFBundleVersion $build" "$plist"
if [ -n "${URLYBIRD_ED_PUBLIC_KEY:-}" ]; then
  /usr/libexec/PlistBuddy -c "Set :SUPublicEDKey $URLYBIRD_ED_PUBLIC_KEY" "$plist"
fi
if [ -n "${URLYBIRD_FEED_URL:-}" ]; then
  /usr/libexec/PlistBuddy -c "Set :SUFeedURL $URLYBIRD_FEED_URL" "$plist"
fi
key="$(/usr/libexec/PlistBuddy -c "Print :SUPublicEDKey" "$plist")"
if [ "$key" = "SPARKLE_PUBLIC_KEY_MISSING" ] && [ -n "${URLYBIRD_VERSION:-}" ]; then
  die "release build without Sparkle's public key: set SUPublicEDKey in Resources/Info.plist"
fi

codesign --force --deep --sign - "$app"

echo "Built $app_name $version ($build)" >&2
echo "$app"
