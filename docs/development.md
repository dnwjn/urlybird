# Development

## Build from source

Requires macOS 15+ and Xcode (Swift 6).

```sh
scripts/install.sh   # builds, signs ad hoc, installs to ~/Applications/URLy Bird.app
```

`scripts/build-app.sh` only builds `dist/URLy Bird.app` (for Apple silicon and Intel); `scripts/package.sh` turns that into the DMG, zip and `SHA256SUMS` of a release.

Tests: `swift test`. `URLYBIRD_LIVE=1 swift test --filter ZenLiveCheck` prints the targets found in your real Zen profile (read-only).

Icon: `swift scripts/make-icon.swift` regenerates `Resources/AppIcon.icns` and the glyphs for the menu bar, picker and palette (`Resources/BirdGlyph.pdf`, `Resources/BirdGlyph-Large.pdf`). Then `swift scripts/make-banner.swift` regenerates the README banner and `docs/images/social-preview.png`; upload the latter by hand in the repository's Settings → General → Social preview.

Releases: see [Releasing](releasing.md).

## Architecture

A SwiftPM package with four layers. Dependencies only point down:

| Target | Role |
|---|---|
| `URLyBird` | The app: picker/palette panel, main window, menu bar item, settings, updates (the only target that uses [Sparkle](https://sparkle-project.org), the one dependency). Never branches on browser type. |
| `URLyBirdPlatform` | macOS side effects: launching, receiving links, hotkey, config/history files. |
| `URLyBirdBrowsers` | One `BrowserAdapter` per browser family: discovers profiles, containers and spaces, and describes launches as `LaunchCommand` values. |
| `URLyBirdCore` | Models and logic: config, refine pipeline, rules, routing, history. Foundation only. |

## Adding a browser

- **A Chromium or Firefox fork:** add one row (`bundleId` + data folder under `~/Library/Application Support`) to `ChromiumAdapter.members` or `GeckoAdapter.members`.
- **A browser with its own model (Arc, Orion, Safari profiles, ...):** add a type conforming to `BrowserAdapter` in `Sources/URLyBirdBrowsers/Adapters/`, register it in `BrowserRegistry.defaultAdapters` (before `GenericAdapter`), and add a fixture and test in `Tests/URLyBirdBrowsersTests/`.
- **A native app:** add a `NativeAppPreset` row to `NativeAppAdapter.presets`, with an optional URL transform.

Unknown browsers still work through `GenericAdapter` (plain open).
