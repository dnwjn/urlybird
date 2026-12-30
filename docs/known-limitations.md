# Known limitations

- **Zen windows:** with several Zen windows open, a link for a space opens in the window you used last, and that window switches to the link's space. URLy Bird can't pick the window that already shows the space: Zen offers no way to choose one from outside, and bringing a specific window to the front would need the Accessibility permission.
- **Zen focus:** after opening a link in a Zen space, Zen may not have keyboard focus until you click its window. This comes from the container add-on or the space switch, not from URLy Bird.
- **Container links from web pages:** the "Open external links in a container" add-on lets any web page open a link in a container you name, such as Banking. That is how the add-on works; decide whether it's acceptable before giving sensitive containers a space.
- **Source app for files:** for HTML files and `file://` links, the source app is guessed from the frontmost app, so a rule that checks the source app can match the wrong app.
- **Figma and Linear** get the plain `https://` link. This hasn't been checked with the apps.
