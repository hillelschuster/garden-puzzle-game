# Store package

Ready for the owner to look over. Nothing here has been uploaded anywhere.

- [listing.md](listing.md): names and descriptions.
- [privacy-policy.md](privacy-policy.md): dated, with the support address. The app links to it here.
- [support.md](support.md): the help page for the App Store's support link.
- `icon-512.png`, `feature-graphic.png`: rebuild with `make_graphics.py`.
- `screenshots/play/` and `screenshots/apple/`: copied from CI's pictures (`build/screens/store/`,
  made by `tools/ci/screenshots.sh`). Take them again after any change to how a screen looks.

Before a release upload: a signed release build (an app bundle with the owner's own upload key;
CI only makes a debug APK today), the app id and name settled, and the steps under "Only the owner
can do" in ../docs/HANDOFF.md.
