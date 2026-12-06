# Better System Settings

<img src="images/icon.png" width="150" height="150" alt="Better System Settings icon">

A System Preferences-style settings app for macOS 26+: a grid of top-level icons, search that highlights the matching icons, and the most useful settings inside each pane.

## Download

[Download the latest release](https://github.com/geerlingguy/BetterSystemSettings/releases/latest), unzip it, and move the app to your Applications folder. It needs macOS 26 or later on Apple silicon.

The first time you open it, macOS asks whether to open an app downloaded from the internet. Click **Open**.

Panes that aren't built yet show "Not implemented yet". See [PLAN.md](PLAN.md) for what's next.

Press ⌘F to jump to the search field: type to spotlight matching icons (brightest on the one Return opens), press Tab or the arrow keys to move between matches, then press Return to open the selected one. ⌘[ and ⌘] go back and forward through the panes you've visited, and ⌘L or Escape returns to the icon grid.

File > Export… saves the settings this app manages to a property list, and File > Import… applies one. This is a draft feature: see the pull request for open questions.

## Why

Apple killed System Preferences during the iOS-ification era of macOS, starting with macOS 13 Ventura in 2022. System Settings replaced it with a tablet-style sidebar of settings options, ruining decades of user familiarity with large icons, simple categories, and easy searchability. System Settings is still broken for desktop users—I feel lucky when I can actually find a setting I want. I usually end up searching Google to find where a setting exists now! So this project is an attempt to see what a modern macOS-style System Preferences could look like.

## Screenshots

![Icon grid](images/grid.png)

![Searching for "scroll"](images/search.png)

![Dock pane](images/dock.png)

## Build

Requires macOS 26 and Xcode 26 (or its command line tools).

```sh
./scripts/build-app.sh
open build/BetterSystemSettings.app
```

Or open `Package.swift` in Xcode and run.

The app icon is drawn by `scripts/make-icon.py` (needs Pillow), which rewrites `Support/AppIcon.icns` and `images/icon.png`.

Every pull request also builds the app in GitHub Actions; the zipped app is attached to the workflow run as the `BetterSystemSettings` artifact.

## Release

Push a version tag like `0.1.0` and GitHub Actions builds the app with that version number, signs it with a Developer ID certificate, has Apple notarize it, and publishes a GitHub Release with `BetterSystemSettings.zip` attached.

Signing needs these repository secrets:

- `DEVELOPER_ID_P12`: the Developer ID Application certificate and its private key, exported as a `.p12` and base64-encoded
- `DEVELOPER_ID_P12_PASSWORD`: the `.p12` export password
- `NOTARY_KEY_ID`, `NOTARY_ISSUER_ID`, `NOTARY_KEY_P8`: an App Store Connect API key for notarization

## Add a pane

1. Create `Sources/BetterSystemSettings/Panes/<Name>/<Name>Pane.swift` (copy `Panes/Dock/DockPane.swift`).
2. Define `static let <name>` in an `extension Pane`, with its symbol, color, search terms, and view (set `appIcon` to use an app's icon instead of a tile).
3. Swap its placeholder entry in `Registry.swift` for `.<name>`.

Panes read live system state every time they appear and never cache it.

## License

MIT.

## Author

[Jeff Geerling](https://www.jeffgeerling.com), using AI assistance.
