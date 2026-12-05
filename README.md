# Better System Settings

A System Preferences-style settings app for macOS 26+: a grid of top-level icons, search that highlights the matching icons, and the most useful settings inside each pane.

Panes that aren't built yet show "Not implemented yet". See [PLAN.md](PLAN.md) for what's next.

Press ⌘F or ⌘L to jump to the search field: type to spotlight matching icons, then press Return to open the best match.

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

Every push to `main` and every pull request also builds the app in GitHub Actions; the zipped app is attached to the workflow run as the `BetterSystemSettings` artifact.

## Release

Push a version tag like `0.1.0` and GitHub Actions builds the app with that version number and publishes a GitHub Release with `BetterSystemSettings.zip` attached.

## Add a pane

1. Create `Sources/BetterSystemSettings/Panes/<Name>/<Name>Pane.swift` (copy `Panes/Dock/DockPane.swift`).
2. Define `static let <name>` in an `extension Pane`, with its symbol, color, search terms, and view.
3. Swap its placeholder entry in `Registry.swift` for `.<name>`.

Panes read live system state every time they appear and never cache it.
