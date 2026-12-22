# URLy Bird

A small macOS menu-bar app that you set as your default browser. Every link you click is tidied up and sent to the right browser **and** profile, container or space, either automatically by your rules or through a quick keyboard picker.

- **Targets:** Zen spaces, Firefox/Zen profiles and containers, Chrome/Brave/Edge/Vivaldi profiles, Safari, any other browser, and native apps (Zoom, Teams, Spotify, Figma, Linear, Notion).
- **Rules:** match on domain, host, URL prefix or regex, on the app the link came from, and on day and time. The first match wins. Hold ⌥ while clicking to always get the picker.
- **Clean links:** unwraps Outlook SafeLinks, Google, LinkedIn, Facebook, Instagram, YouTube and Slack redirects, and strips tracking parameters (`utm_*`, `fbclid`, `gclid`, ...). Offline, no network calls.
- **Picker:** appears at the cursor. Use `1-9` or a letter to open, `⇧` + key to open and always use that target for the site, `⌘C` to copy, `esc` to cancel.
- **Command palette:** `⌥⌘L` (configurable). Paste or type a link, or search recent links. Pick with `⌘1-9`.
- **App window:** open URLy Bird to paste a link and pick where it goes, browse and search recent links, and get to Settings. It shows when you start the app yourself, not when a link starts it.
- **Menu bar item** (can be hidden in Settings → General): quick actions (open the window or palette, open or clean the link on the clipboard) and the last 10 links, to open again somewhere else or copy the clean or original link.

## Build and install

Requires macOS 15+ and Xcode (Swift 6).

```sh
scripts/bundle.sh   # builds, signs ad hoc, installs to ~/Applications/URLy Bird.app
```

Then open URLy Bird, click **Make Default** in its window (or Settings → General), and confirm the system prompt.

Open points and manual checks are tracked in [TODO.md](TODO.md).

Tests: `swift test`. `URLYBIRD_LIVE=1 swift test --filter ZenLiveCheck` prints the targets found in your real Zen profile (read-only).

Icon: `swift scripts/make-icon.swift` regenerates `Resources/AppIcon.icns`.

## Zen spaces

Zen can't be told from outside to open a link in a given space, but it can open a link in a *container*, and switch to the space that uses that container:

1. Give each space a default container (space settings in Zen).
2. Turn on "Switch to workspace where container is set as default when opening container tabs" (`zen.workspaces.force-container-workspace`).
3. Install the [Open external links in a container](https://addons.mozilla.org/firefox/addon/open-url-in-container/) add-on.
4. The first time, Zen may ask which app should open `ext+container` links: pick the add-on ("Open URL in a container") and tick "Always". You can check this under Zen Settings → Applications.

URLy Bird then shows targets like "Zen · Work" and opens `ext+container:name=Work&url=...` in Zen.

Quick check: `open -b app.zen-browser.zen 'ext+container:name=Work&url=https://example.com'` should land in your Work space.

## Config

Everything you set in Settings is saved to `~/.config/urlybird/config.json`: pretty-printed with sorted keys, so it diffs well. Editing it by hand works too, because the app reloads when the file changes. If the file is invalid, the app keeps the last good version and shows the error in the menu bar.

Targets are stored by app bundle id plus parameters, and profile *names* are used instead of folder names (`app.zen-browser.zen?container=Work&space=Work`). The default profile is left out, so the same config works on more than one Mac.

**chezmoi:** add the file with `chezmoi add ~/.config/urlybird/config.json`. After changing settings in the app, run `chezmoi re-add` to bring the change back into your dotfiles.

Recent links live in `~/Library/Application Support/URLyBird/history.json` and are not synced.

## Architecture

A SwiftPM package with four layers. Dependencies only point down:

| Target | Role |
|---|---|
| `URLyBird` | The app: picker/palette panel, main window, menu bar item, settings. Never branches on browser type. |
| `URLyBirdPlatform` | macOS side effects: launching, receiving links, hotkey, config/history files. |
| `URLyBirdBrowsers` | One `BrowserAdapter` per browser family: discovers profiles, containers and spaces, and describes launches as `LaunchCommand` values. |
| `URLyBirdCore` | Models and logic: config, refine pipeline, rules, routing, history. Foundation only. |

### Adding a browser

- **A Chromium or Firefox fork:** add one row (`bundleId` + data folder under `~/Library/Application Support`) to `ChromiumAdapter.members` or `GeckoAdapter.members`.
- **A browser with its own model (Arc, Orion, Safari profiles, ...):** add a type conforming to `BrowserAdapter` in `Sources/URLyBirdBrowsers/Adapters/`, register it in `BrowserRegistry.defaultAdapters` (before `GenericAdapter`), and add a fixture and test in `Tests/URLyBirdBrowsersTests/`.
- **A native app:** add a `NativeAppPreset` row to `NativeAppAdapter.presets`, with an optional URL transform.

Unknown browsers still work through `GenericAdapter` (plain open).
