#!/usr/bin/env bash
# Build URLy Bird in release mode, assemble the .app bundle, ad-hoc sign it
# and install it to ~/Applications.
set -euo pipefail

root="$(cd "$(dirname "$0")/.." && pwd)"
cd "$root"

app_name="URLy Bird"
dist="$root/dist"
app="$dist/$app_name.app"
install_dir="$HOME/Applications"
lsregister="/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister"

swift build -c release --product URLyBird
bin="$(swift build -c release --show-bin-path)/URLyBird"

rm -rf "$app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp "$bin" "$app/Contents/MacOS/URLyBird"
cp "$root/Resources/Info.plist" "$app/Contents/Info.plist"
if [ -f "$root/Resources/AppIcon.icns" ]; then
  cp "$root/Resources/AppIcon.icns" "$app/Contents/Resources/AppIcon.icns"
fi

codesign --force --deep --sign - "$app"

mkdir -p "$install_dir"
rm -rf "$install_dir/$app_name.app"
cp -R "$app" "$install_dir/"
"$lsregister" -f "$install_dir/$app_name.app"

echo "Installed: $install_dir/$app_name.app"
