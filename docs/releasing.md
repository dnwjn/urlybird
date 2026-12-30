# Releasing

For maintainers. Once: run `swift package resolve`, then `.build/artifacts/sparkle/Sparkle/bin/generate_keys`. It keeps the private key in your login keychain and prints the public key, which goes in `SUPublicEDKey` in `Resources/Info.plist`. Export the private key with `generate_keys -x <file>`, add the file's contents as the repository secret `SPARKLE_PRIVATE_KEY`, keep a copy in a password manager, and delete the file. **If the private key is lost, existing installs can't be updated**: users would have to download the new version by hand.

Each release:

1. Preview the notes: `git cliff --unreleased --strip all`.
2. Tag and push: `git tag v0.2.0 && git push origin v0.2.0`. The Release workflow tests, builds and packages, and creates a **draft** release with the DMG, zip, `SHA256SUMS` and notes from the commits since the last tag.
3. Edit the draft's notes on GitHub and publish it. The Appcast workflow then signs the zip and attaches `appcast.xml`, and from then on the app offers the update.

To redo a release, delete the draft and the tag (`git push --delete origin v0.2.0`) first. Never delete a published release's `appcast.xml` without publishing a newer one.
