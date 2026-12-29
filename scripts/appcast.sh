#!/usr/bin/env bash
# Write Sparkle's appcast.xml (to stdout) for one release.
# Usage: scripts/appcast.sh <zip> <zip download URL> <notes HTML file> <release page URL> < private-key
# The EdDSA private key is read from standard input, never from an argument.
# Needs Sparkle's tools: run `swift package resolve` first.
set -euo pipefail

[ $# -eq 4 ] || { echo "usage: $0 <zip> <download url> <notes html> <release url> < key" >&2; exit 1; }
zip="$1"
download_url="$2"
notes="$3"
release_url="$4"
[ -f "$zip" ] || { echo "appcast: no zip at $zip" >&2; exit 1; }
[ -f "$notes" ] || { echo "appcast: no notes at $notes" >&2; exit 1; }

root="$(cd "$(dirname "$0")/.." && pwd)"
sign_update="$(find "$root/.build/artifacts" -path '*/Sparkle/bin/sign_update' -type f 2>/dev/null | head -n 1)"
[ -n "$sign_update" ] || { echo "appcast: sign_update not found; run swift package resolve" >&2; exit 1; }

# The version Sparkle compares is the app's own, so read it from the zip.
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
ditto -x -k "$zip" "$work"
plist="$(find "$work" -maxdepth 3 -path '*.app/Contents/Info.plist' | head -n 1)"
[ -n "$plist" ] || { echo "appcast: no app in $zip" >&2; exit 1; }
build="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleVersion' "$plist")"
version="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$plist")"
min_os="$(/usr/libexec/PlistBuddy -c 'Print :LSMinimumSystemVersion' "$plist")"
public_key="$(/usr/libexec/PlistBuddy -c 'Print :SUPublicEDKey' "$plist")"

# Prints: sparkle:edSignature="..." length="..."
signature="$("$sign_update" --ed-key-file - "$zip")"
[[ "$signature" == sparkle:edSignature=* ]] || { echo "appcast: signing failed" >&2; exit 1; }

# The app only installs updates signed by the key it was built with.
ed_signature="${signature#sparkle:edSignature=\"}"
ed_signature="${ed_signature%%\"*}"
swift "$root/scripts/verify-signature.swift" "$public_key" "$ed_signature" "$zip" || {
  echo "appcast: the signing key doesn't match SUPublicEDKey in the app; installs would refuse this update" >&2
  exit 1
}

xml_escape() { sed -e 's/&/\&amp;/g' -e 's/</\&lt;/g' -e 's/>/\&gt;/g' -e 's/"/\&quot;/g' <<<"$1"; }
# Keep the notes inside one CDATA section even if they contain its end marker.
notes_cdata="$(sed 's/]]>/]]]]><![CDATA[>/g' "$notes")"

cat <<EOF
<?xml version="1.0" encoding="utf-8"?>
<rss version="2.0" xmlns:sparkle="http://www.andymatuschak.org/xml-namespaces/sparkle">
  <channel>
    <title>URLy Bird</title>
    <item>
      <title>$(xml_escape "$version")</title>
      <sparkle:version>$(xml_escape "$build")</sparkle:version>
      <sparkle:shortVersionString>$(xml_escape "$version")</sparkle:shortVersionString>
      <sparkle:minimumSystemVersion>$(xml_escape "$min_os")</sparkle:minimumSystemVersion>
      <sparkle:fullReleaseNotesLink>$(xml_escape "$release_url")</sparkle:fullReleaseNotesLink>
      <description><![CDATA[$notes_cdata]]></description>
      <enclosure url="$(xml_escape "$download_url")" $signature type="application/octet-stream"/>
    </item>
  </channel>
</rss>
EOF
