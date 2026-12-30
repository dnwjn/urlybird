<div align="center">

<img src="docs/images/banner.png" alt="URLy Bird: every link, tidied up and opened in the right browser, profile, container or space">

[![Release](https://img.shields.io/github/v/release/dnwjn/urlybird?style=flat-square)](../../releases)
[![License: GPL v3](https://img.shields.io/badge/license-GPL--3.0-blue?style=flat-square)](LICENSE)
![Platform: macOS 15+](https://img.shields.io/badge/platform-macOS%2015%2B-lightgrey?style=flat-square)

[**Download the latest release**](https://github.com/dnwjn/urlybird/releases/latest)

</div>

URLy Bird is a small macOS menu-bar app that you set as your default browser. Work links go to your work profile, music to Spotify, the rest wherever you pick: automatically by your rules, or through a quick keyboard picker at your cursor. On the way, it strips tracking parameters and unwraps redirect links, all on your Mac.

## Features

- **Targets:** Zen spaces, Firefox/Zen profiles and containers, Chrome/Brave/Edge/Vivaldi profiles, Safari, any other browser, and native apps (Zoom, Teams, Spotify, Figma, Linear, Notion).
- **Rules:** match on domain, host, URL prefix or regex, on the app the link came from, and on day and time. The first match wins. Hold ⌥ while clicking to always get the picker.
- **Clean links:** unwraps Outlook SafeLinks, Google, LinkedIn, Facebook, Instagram, YouTube and Slack redirects, and strips tracking parameters (`utm_*`, `fbclid`, `gclid`, ...). On your Mac, no network calls.
- **Picker:** appears at the cursor. Use `1-9` or a letter to open, `⇧` + key to open and always use that target for the site, `⌘C` to copy, `esc` to cancel.
- **Command palette:** `⌥⌘L` (configurable). Paste or type a link, or search recent links. Pick with `⌘1-9`.
- **App window:** open URLy Bird to paste a link and pick where it goes, browse and search recent links, and get to Settings. It shows when you start the app yourself, not when a link starts it.
- **Menu bar item** (can be hidden in Settings → General): quick actions (open the window or palette, open or clean the link on the clipboard) and the last 10 links, to open again somewhere else or copy the clean or original link.

<table>
  <tr>
    <td align="center" valign="top"><img src="docs/images/picker.png" width="360" alt="The picker: a cleaned Wikipedia link above a list of targets with shortcut keys"><br><sub>The picker, at your cursor</sub></td>
    <td align="center" valign="top"><img src="docs/images/palette.png" width="400" alt="The command palette listing recent links"><br><sub>The palette, from anywhere with ⌥⌘L</sub></td>
  </tr>
  <tr>
    <td align="center" valign="top"><img src="docs/images/rules.png" width="400" alt="Settings, Rules tab: rules by domain, source app, time, regex and URL prefix"><br><sub>Rules, checked top to bottom</sub></td>
    <td align="center" valign="top"><img src="docs/images/window.png" width="360" alt="The app window with a link field and recent links, each with where it was opened"><br><sub>The app window and recent links</sub></td>
  </tr>
</table>

## Install

Requires macOS 15 or later.

1. Download `URLyBird-<version>.dmg` from the latest [release](https://github.com/dnwjn/urlybird/releases/latest), open it and drag **URLy Bird.app** to **Applications**. (Or download the `.zip`, unzip it and move the app to `/Applications`.)
2. Optional: check the download against `SHA256SUMS` with `shasum -a 256 -c SHA256SUMS --ignore-missing` in the download folder.
3. Open it. The app isn't signed with an Apple Developer ID yet, so macOS blocks the first launch. Either:
   - open **System Settings → Privacy & Security**, scroll to the message about URLy Bird and click **Open Anyway**, or
   - run `xattr -dr com.apple.quarantine "/Applications/URLy Bird.app"` in Terminal, then open it again.
4. Click **Make Default** in its window (or Settings → General) and confirm the system prompt.

Using Zen? Set up [Zen spaces](docs/zen-spaces.md) to send links to a space.

### Updates

Choose **Check for Updates...** in the menu bar item's menu or the app menu. If there's a newer version, URLy Bird shows what changed and offers **Install and Relaunch**. Turn on **Check for updates automatically** in Settings → General to be told without asking; it's off by default. Updates are checked against the release's signature before they're installed, and only the very first install needs the steps in 3.

To uninstall, pick another default browser in System Settings → Desktop & Dock, quit URLy Bird and delete the app. Its data is listed under [Privacy](docs/privacy.md).

## Privacy

URLy Bird makes no network requests unless you check for updates, and links are cleaned on your Mac. Your settings and recent links stay in two local files, and browser data is only read, never written. Details: [Privacy](docs/privacy.md).

## Documentation

- [Zen spaces](docs/zen-spaces.md): send links to a Zen space through its container.
- [Configuration](docs/configuration.md): the config file, editing it by hand, and syncing it with chezmoi.
- [Privacy](docs/privacy.md): what is stored, read and sent, and how to follow the logs.
- [Known limitations](docs/known-limitations.md)
- [Development](docs/development.md): build from source, tests, architecture, adding a browser.
- [Releasing](docs/releasing.md): for maintainers.

## License

URLy Bird is free software under the [GNU General Public License v3.0](LICENSE). Security issues: see [SECURITY.md](SECURITY.md).
