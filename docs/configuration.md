# Configuration

Everything you set in Settings is saved to `~/.config/urlybird/config.json`: pretty-printed with sorted keys, so it diffs well. Editing it by hand works too, because the app reloads when the file changes. If the file is invalid, the app keeps the last good version and shows the error in the menu bar.

Targets are stored by app bundle id plus parameters, and profile *names* are used instead of folder names (`app.zen-browser.zen?container=Work&profile=default&space=Work`). Firefox and Zen targets always name their profile, so making another profile the default doesn't change where your rules go. On a Mac that doesn't have that profile, a target opens in the default profile's container or space of the same name, so one config works on more than one Mac. Configs from before version 2 (no `profile` for the default) are updated once when the app starts.

**chezmoi:** add the file with `chezmoi add ~/.config/urlybird/config.json`. After changing settings in the app, run `chezmoi re-add` to bring the change back into your dotfiles.

Recent links live in `~/Library/Application Support/URLyBird/history.json` and are not synced.
