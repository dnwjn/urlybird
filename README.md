# URLy Bird

A small macOS menu-bar app that you set as your default browser. Every link you click is tidied up and sent to the right browser **and** profile, container or space, either automatically by your rules or through a quick keyboard picker.

- **Targets:** Zen spaces, Firefox/Zen profiles and containers, Chrome/Brave/Edge/Vivaldi profiles, Safari, any other browser, and native apps (Zoom, Teams, Spotify, Figma, Linear, Notion).
- **Rules:** match on domain, host, URL prefix or regex, on the app the link came from, and on day and time. The first match wins. Hold ⌥ while clicking to always get the picker.
- **Clean links:** unwraps Outlook SafeLinks, Google, LinkedIn, Facebook, Instagram, YouTube and Slack redirects, and strips tracking parameters (`utm_*`, `fbclid`, `gclid`, ...). On your Mac, no network calls.
- **Picker:** appears at the cursor. Use `1-9` or a letter to open, `⇧` + key to open and always use that target for the site, `⌘C` to copy, `esc` to cancel.
- **Command palette:** `⌥⌘L` (configurable). Paste or type a link, or search recent links. Pick with `⌘1-9`.
- **App window:** open URLy Bird to paste a link and pick where it goes, browse and search recent links, and get to Settings. It shows when you start the app yourself, not when a link starts it.
- **Menu bar item** (can be hidden in Settings → General): quick actions (open the window or palette, open or clean the link on the clipboard) and the last 10 links, to open again somewhere else or copy the clean or original link.

## Install

Requires macOS 15 or later.

1. Download `URLyBird-<version>.dmg` from the latest [release](https://github.com/dnwjn/urlybird/releases/latest), open it and drag **URLy Bird.app** to **Applications**. (Or download the `.zip`, unzip it and move the app to `/Applications`.)
2. Optional: check the download against `SHA256SUMS` with `shasum -a 256 -c SHA256SUMS --ignore-missing` in the download folder.
3. Open it. The app isn't signed with an Apple Developer ID yet, so macOS blocks the first launch. Either:
   - open **System Settings → Privacy & Security**, scroll to the message about URLy Bird and click **Open Anyway**, or
   - run `xattr -dr com.apple.quarantine "/Applications/URLy Bird.app"` in Terminal, then open it again.
4. Click **Make Default** in its window (or Settings → General) and confirm the system prompt.

### Updates

Choose **Check for Updates...** in the menu bar item's menu or the app menu. If there's a newer version, URLy Bird shows what changed and offers **Install and Relaunch**. Turn on **Check for updates automatically** in Settings → General to be told without asking; it's off by default. Updates are checked against the release's signature before they're installed, and only the very first install needs the steps in 3.

To uninstall, pick another default browser in System Settings → Desktop & Dock, quit URLy Bird and delete the app. Its data is listed under [Privacy](#privacy).

## Build from source

Requires macOS 15+ and Xcode (Swift 6).

```sh
scripts/install.sh   # builds, signs ad hoc, installs to ~/Applications/URLy Bird.app
```

`scripts/build-app.sh` only builds `dist/URLy Bird.app` (for Apple silicon and Intel); `scripts/package.sh` turns that into the DMG, zip and `SHA256SUMS` of a release.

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

Targets are stored by app bundle id plus parameters, and profile *names* are used instead of folder names (`app.zen-browser.zen?container=Work&profile=default&space=Work`). Firefox and Zen targets always name their profile, so making another profile the default doesn't change where your rules go. On a Mac that doesn't have that profile, a target opens in the default profile's container or space of the same name, so one config works on more than one Mac. Configs from before version 2 (no `profile` for the default) are updated once when the app starts.

**chezmoi:** add the file with `chezmoi add ~/.config/urlybird/config.json`. After changing settings in the app, run `chezmoi re-add` to bring the change back into your dotfiles.

Recent links live in `~/Library/Application Support/URLyBird/history.json` and are not synced.

## Privacy

URLy Bird makes no network requests unless you choose **Check for Updates...** or turn on **Check for updates automatically**. Links are cleaned on your Mac.

- **Updates:** a check fetches `appcast.xml` from the latest GitHub release; installing an update downloads its zip from GitHub. GitHub sees these like any download (your IP address and the app's version); nothing about your links or settings is sent, and Sparkle's system profile is off. **Report a Bug...** opens GitHub's issue form with only the app and macOS versions filled in.
- **Settings** are in `~/.config/urlybird/config.json`.
- **Recent links** (original and cleaned link, source app, target) are in `~/Library/Application Support/URLyBird/history.json`. Settings → Links sets how many are kept; 0 keeps none and clears the list.
- **Clipboard:** the palette, **Add Rule** and **Try a link** fill in a link from the clipboard. On macOS 15.4 and later they first check, without reading it, whether the clipboard holds a link, so the clipboard is only read when it does. **Open Link from Clipboard...** and **Clean Link on Clipboard** read it when you choose them. Newer macOS versions may ask once whether URLy Bird may paste from other apps.
- **Logs:** see below. Hosts, source apps and target names are logged as private.
- **Browser data** is only read, never written: Firefox and Zen `profiles.ini`, `containers.json` and Zen's `zen-sessions.jsonlz4`, and Chromium's `Local State`, to list profiles, containers and spaces.

### Logs

```sh
/usr/bin/log stream --style compact --predicate 'subsystem == "dev.urlybird.URLyBird"'
```

Each link prints `link to <private> from <private> → <decision>`. macOS hides private values unless private data logging is turned on, for example with a configuration profile that sets `Enable-Private-Data` for `com.apple.system.logging`. Turn it off again when you're done.

## Known limitations

- **Zen windows:** with several Zen windows open, a link for a space opens in the window you used last, and that window switches to the link's space. URLy Bird can't pick the window that already shows the space: Zen offers no way to choose one from outside, and bringing a specific window to the front would need the Accessibility permission.
- **Zen focus:** after opening a link in a Zen space, Zen may not have keyboard focus until you click its window. This comes from the container add-on or the space switch, not from URLy Bird.
- **Container links from web pages:** the "Open external links in a container" add-on lets any web page open a link in a container you name, such as Banking. That is how the add-on works; decide whether it's acceptable before giving sensitive containers a space.
- **Source app for files:** for HTML files and `file://` links, the source app is guessed from the frontmost app, so a rule that checks the source app can match the wrong app.
- **Figma and Linear** get the plain `https://` link. This hasn't been checked with the apps.

## Releasing

For maintainers. Once: run `swift package resolve`, then `.build/artifacts/sparkle/Sparkle/bin/generate_keys`. It keeps the private key in your login keychain and prints the public key, which goes in `SUPublicEDKey` in `Resources/Info.plist`. Export the private key with `generate_keys -x <file>`, add the file's contents as the repository secret `SPARKLE_PRIVATE_KEY`, keep a copy in a password manager, and delete the file. **If the private key is lost, existing installs can't be updated**: users would have to download the new version by hand.

Each release:

1. Preview the notes: `git cliff --unreleased --strip all`.
2. Tag and push: `git tag v0.2.0 && git push origin v0.2.0`. The Release workflow tests, builds and packages, and creates a **draft** release with the DMG, zip, `SHA256SUMS` and notes from the commits since the last tag.
3. Edit the draft's notes on GitHub and publish it. The Appcast workflow then signs the zip and attaches `appcast.xml`, and from then on the app offers the update.

To redo a release, delete the draft and the tag (`git push --delete origin v0.2.0`) first. Never delete a published release's `appcast.xml` without publishing a newer one.

## License

URLy Bird is free software under the [GNU General Public License v3.0](LICENSE). Security issues: see [SECURITY.md](SECURITY.md).

## Architecture

A SwiftPM package with four layers. Dependencies only point down:

| Target | Role |
|---|---|
| `URLyBird` | The app: picker/palette panel, main window, menu bar item, settings, updates (the only target that uses [Sparkle](https://sparkle-project.org), the one dependency). Never branches on browser type. |
| `URLyBirdPlatform` | macOS side effects: launching, receiving links, hotkey, config/history files. |
| `URLyBirdBrowsers` | One `BrowserAdapter` per browser family: discovers profiles, containers and spaces, and describes launches as `LaunchCommand` values. |
| `URLyBirdCore` | Models and logic: config, refine pipeline, rules, routing, history. Foundation only. |

### Adding a browser

- **A Chromium or Firefox fork:** add one row (`bundleId` + data folder under `~/Library/Application Support`) to `ChromiumAdapter.members` or `GeckoAdapter.members`.
- **A browser with its own model (Arc, Orion, Safari profiles, ...):** add a type conforming to `BrowserAdapter` in `Sources/URLyBirdBrowsers/Adapters/`, register it in `BrowserRegistry.defaultAdapters` (before `GenericAdapter`), and add a fixture and test in `Tests/URLyBirdBrowsersTests/`.
- **A native app:** add a `NativeAppPreset` row to `NativeAppAdapter.presets`, with an optional URL transform.

Unknown browsers still work through `GenericAdapter` (plain open).
