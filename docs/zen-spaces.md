# Zen spaces

Zen can't be told from outside to open a link in a given space, but it can open a link in a *container*, and switch to the space that uses that container:

1. Give each space a default container (space settings in Zen).
2. Turn on "Switch to workspace where container is set as default when opening container tabs" (`zen.workspaces.force-container-workspace`).
3. Install the [Open external links in a container](https://addons.mozilla.org/firefox/addon/open-url-in-container/) add-on.
4. The first time, Zen may ask which app should open `ext+container` links: pick the add-on ("Open URL in a container") and tick "Always". You can check this under Zen Settings → Applications.

URLy Bird then shows targets like "Zen · Work" and opens `ext+container:name=Work&url=...` in Zen.

Quick check: `open -b app.zen-browser.zen 'ext+container:name=Work&url=https://example.com'` should land in your Work space.

Zen has a few quirks with windows, focus and the container add-on: see [Known limitations](known-limitations.md).
