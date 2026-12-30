# Privacy

URLy Bird makes no network requests unless you choose **Check for Updates...** or turn on **Check for updates automatically**. Links are cleaned on your Mac.

- **Updates:** a check fetches `appcast.xml` from the latest GitHub release; installing an update downloads its zip from GitHub. GitHub sees these like any download (your IP address and the app's version); nothing about your links or settings is sent, and Sparkle's system profile is off. **Report a Bug...** opens GitHub's issue form with only the app and macOS versions filled in.
- **Settings** are in `~/.config/urlybird/config.json`.
- **Recent links** (original and cleaned link, source app, target) are in `~/Library/Application Support/URLyBird/history.json`. Settings → Links sets how many are kept; 0 keeps none and clears the list.
- **Clipboard:** the palette, **Add Rule** and **Try a link** fill in a link from the clipboard. On macOS 15.4 and later they first check, without reading it, whether the clipboard holds a link, so the clipboard is only read when it does. **Open Link from Clipboard...** and **Clean Link on Clipboard** read it when you choose them. Newer macOS versions may ask once whether URLy Bird may paste from other apps.
- **Logs:** see below. Hosts, source apps and target names are logged as private.
- **Browser data** is only read, never written: Firefox and Zen `profiles.ini`, `containers.json` and Zen's `zen-sessions.jsonlz4`, and Chromium's `Local State`, to list profiles, containers and spaces.

To uninstall, pick another default browser in System Settings → Desktop & Dock, quit URLy Bird and delete the app, then delete the two files above if you don't want to keep them.

## Logs

```sh
/usr/bin/log stream --style compact --predicate 'subsystem == "dev.urlybird.URLyBird"'
```

Each link prints `link to <private> from <private> → <decision>`. macOS hides private values unless private data logging is turned on, for example with a configuration profile that sets `Enable-Private-Data` for `com.apple.system.logging`. Turn it off again when you're done.
