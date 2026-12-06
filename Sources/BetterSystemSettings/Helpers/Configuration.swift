import AppKit
import UniformTypeIdentifiers

// Exports the preferences this app manages to a property list, and applies one back.
enum Configuration {
    static let formatVersion = 1
    private static let globalName = "NSGlobalDomain"
    private static let trackpad = [
        "Clicking", "TrackpadRightClick", "TrackpadCornerSecondaryClick", "FirstClickThreshold", "SecondClickThreshold",
        "ActuationStrength", "ForceSuppressed", "TrackpadPinch", "TrackpadTwoFingerDoubleTapGesture", "TrackpadRotate",
        "TrackpadThreeFingerDrag", "TrackpadThreeFingerHorizSwipeGesture", "TrackpadThreeFingerVertSwipeGesture",
    ]

    // Every key that is exported and that an import may write, by preferences domain.
    static let catalog: [String: [String]] = [
        globalName: [
            "AppleInterfaceStyle", "AppleAccentColor", "AppleHighlightColor", "NSTableViewDefaultSizeMode",
            "AppleReduceDesktopTinting", "AppleShowScrollBars", "AppleScrollerPagingBehavior",
            "NSCloseAlwaysConfirmsChanges", "NSQuitAlwaysKeepsWindows", "NSDocumentSaveNewDocumentsToCloud",
            "NSNavPanelExpandedStateForSaveMode", "NSNavPanelExpandedStateForSaveMode2",
            "PMPrintingExpandedStateForPrint", "PMPrintingExpandedStateForPrint2",
            "KeyRepeat", "InitialKeyRepeat", "ApplePressAndHoldEnabled", "com.apple.keyboard.fnState", "AppleKeyboardUIMode",
            "NSAutomaticSpellingCorrectionEnabled", "NSAutomaticCapitalizationEnabled", "NSAutomaticPeriodSubstitutionEnabled",
            "NSAutomaticQuoteSubstitutionEnabled", "NSAutomaticDashSubstitutionEnabled",
            "com.apple.mouse.scaling", "com.apple.scrollwheel.scaling", "com.apple.mouse.doubleClickThreshold",
            "com.apple.trackpad.scaling", "com.apple.mouse.tapBehavior", "com.apple.trackpad.enableSecondaryClick",
            "com.apple.sound.beep.sound", "com.apple.sound.beep.volume", "com.apple.sound.beep.feedback",
            "com.apple.sound.uiaudio.enabled", "AppleSpacesSwitchOnActivate", "AppleICUForce24HourTime",
            "AppleShowAllExtensions", "com.apple.springing.enabled", "com.apple.springing.delay",
            "CGDisableCursorLocationMagnification",
        ],
        "com.apple.dock": [
            "tilesize", "magnification", "largesize", "orientation", "mineffect", "minimize-to-application", "launchanim",
            "autohide", "show-process-indicators", "show-recents", "showhidden", "mru-spaces", "expose-group-apps",
            "expose-animation-duration",
        ] + ["tl", "tr", "bl", "br"].flatMap { ["wvous-\($0)-corner", "wvous-\($0)-modifier"] },
        "com.apple.spaces": ["spans-displays"],
        "com.apple.finder": [
            "NewWindowTarget", "NewWindowTargetPath", "FXPreferredViewStyle", "FXDefaultSearchScope",
            "ShowHardDrivesOnDesktop", "ShowExternalHardDrivesOnDesktop", "ShowRemovableMediaOnDesktop",
            "ShowMountedServersOnDesktop", "ShowStatusBar", "ShowPathbar", "_FXShowPosixPathInTitle",
            "FXEnableExtensionChangeWarning", "AppleShowAllFiles",
        ],
        "com.apple.desktopservices": ["DSDontWriteNetworkStores", "DSDontWriteUSBStores"],
        "com.apple.screencapture": ["location", "type", "name", "include-date", "disable-shadow", "show-thumbnail"],
        "com.apple.menuextra.clock": ["IsAnalog", "ShowAMPM", "ShowDate", "ShowDayOfWeek", "ShowSeconds", "FlashDateSeparators"],
        "com.apple.universalaccess": [
            "reduceMotion", "reduceTransparency", "increaseContrast", "differentiateWithoutColor", "mouseDriverCursorSize",
        ],
        "com.apple.print.PrintingPrefs": ["Quit When Finished"],
        "com.apple.AppleMultitouchTrackpad": trackpad,
        "com.apple.driver.AppleBluetoothMultitouch.trackpad": trackpad,
    ]

    private static func domain(_ name: String) -> String { name == globalName ? Defaults.global : name }

    // Only keys that are currently set are exported.
    static func export() -> [String: Any] {
        var settings: [String: [String: Any]] = [:]
        for (name, keys) in catalog {
            for key in keys {
                if let value = Defaults.read(key, domain(name)) { settings[name, default: [:]][key] = value }
            }
        }
        return [
            "formatVersion": formatVersion,
            "appVersion": Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "",
            "exported": Date(),
            "settings": settings,
        ]
    }

    // Writes the keys this version knows about; anything else in the file is skipped.
    static func apply(_ file: [String: Any]) -> (applied: Int, skipped: Int) {
        var applied = 0, skipped = 0
        for (name, values) in file["settings"] as? [String: [String: Any]] ?? [:] {
            for (key, value) in values {
                if catalog[name]?.contains(key) == true {
                    Defaults.set(value, key, domain(name))
                    applied += 1
                } else {
                    skipped += 1
                }
            }
        }
        return (applied, skipped)
    }

    @MainActor static func exportToFile() {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.propertyList]
        panel.nameFieldStringValue = "Better System Settings.plist"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            try PropertyListSerialization.data(fromPropertyList: export(), format: .xml, options: 0).write(to: url)
        } catch {
            NSAlert(error: error).runModal()
        }
    }

    @MainActor static func importFromFile() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.propertyList]
        guard panel.runModal() == .OK, let url = panel.url else { return }
        guard let data = try? Data(contentsOf: url),
              let file = try? PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any],
              let version = file["formatVersion"] as? Int, version <= formatVersion else {
            alert("This file can't be imported.", "It isn't a Better System Settings configuration, or it was made by a newer version.")
            return
        }
        let confirm = NSAlert()
        confirm.messageText = "Import settings from “\(url.lastPathComponent)”?"
        confirm.informativeText = "The settings in this file replace your current ones. Settings not in the file are left alone."
        confirm.addButton(withTitle: "Import")
        confirm.addButton(withTitle: "Cancel")
        guard confirm.runModal() == .alertFirstButtonReturn else { return }
        let result = apply(file)
        alert(
            "Imported \(result.applied) settings.",
            (result.skipped > 0 ? "Skipped \(result.skipped) that this version doesn't know. " : "")
                + "Some changes take effect after you log out and back in."
        )
    }

    @MainActor private static func alert(_ message: String, _ detail: String) {
        let alert = NSAlert()
        alert.messageText = message
        alert.informativeText = detail
        alert.runModal()
    }
}
