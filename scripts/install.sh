#!/usr/bin/env bash
# Build URLy Bird (scripts/build-app.sh) and install it to ~/Applications.
set -euo pipefail

root="$(cd "$(dirname "$0")/.." && pwd)"
install_dir="$HOME/Applications"
lsregister="/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister"

app="$("$root/scripts/build-app.sh" | tail -n 1)"
name="$(basename "$app")"

mkdir -p "$install_dir"
rm -rf "${install_dir:?}/$name"
ditto "$app" "$install_dir/$name"
"$lsregister" -f "$install_dir/$name"

echo "Installed: $install_dir/$name"
