# Better System Settings

<img src="images/icon.png" width="150" height="150" alt="Better System Settings icon">

A System Preferences-style settings app for macOS 26+.

## Why

Apple killed System Preferences during the iOS-ification era of macOS, starting with macOS 13 Ventura in 2022.

System Settings replaced it with a tablet-style sidebar of settings options, ruining decades of user familiarity with distinct icons, simple categories, and easy searchability.

System Settings is _still_ broken for desktop users—I feel lucky when I can actually find a setting I want. This project is an attempt to see what a modern macOS-style System Preferences could look like.

## Download

[Download the latest release](https://github.com/geerlingguy/BetterSystemSettings/releases/latest), unzip it, and move the app to your Applications folder. It needs macOS 26 or later on Apple silicon.

On first open, macOS will ask you whether you want to Open the app, since it was downloaded from the Internet. Click **Open**.

Some Preference panes aren't fully implemented. See [PLAN.md](PLAN.md) for what's next.

## Usage

Press ⌘F to jump to the search field, and type to highlight matching icons. Press Tab or the arrow keys to move between matches, then press Return to open the selected pane.

⌘[ and ⌘] go back and forward through the panes you've visited, and ⌘L or Escape returns to the icon grid.

## Screenshots

![Icon grid](images/grid.png)

![Searching for "scroll"](images/search.png)

![Desktop & Screen Saver pane](images/desktop.png)

## Build

Requires macOS 26 and Xcode 26 (or just the CLI tools) or later.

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

## Translations

The app follows the system language. English is built in; other languages live in `Support/Localization/<language>.lproj/Localizable.strings`, keyed by the English text. German, Spanish, and French are included so far.

- Strings passed straight to SwiftUI views (`Text("…")`, `Toggle("…", …)`) are translated automatically. Wrap any other user-facing string in `tr("…")`.
- `python3 scripts/check-localization.py` lists strings a language is missing or no longer uses, and CI fails if there are any.
- To add a language, copy `de.lproj`, rename it (for example `fr.lproj`), and translate the values. Match the names macOS itself uses for settings.
- To see the app in another language: `open build/BetterSystemSettings.app --args -AppleLanguages "(de)"`.

## Add a pane

1. Create `Sources/BetterSystemSettings/Panes/<Name>/<Name>Pane.swift` (copy `Panes/Dock/DockPane.swift`).
2. Define `static let <name>` in an `extension Pane`, with its symbol, color, search terms, and view (set `appIcon` to use an app's icon instead of a tile).
3. Swap its placeholder entry in `Registry.swift` for `.<name>`.
4. Add the pane's strings and search terms to each translation file (see Translations).

Panes read live system state every time they appear and never cache it.

Use `@ViewState` instead of `@State` in views. In the macOS 27 SDK, `@State` needs a compiler plugin that only Xcode has, and the build with the Command Line Tools fails (see `Helpers/ViewState.swift`).

## License

MIT.

## Author

[Jeff Geerling](https://www.jeffgeerling.com), using AI assistance.
