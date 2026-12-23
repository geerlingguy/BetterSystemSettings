import AppKit
import SwiftUI

extension Pane {
    static let keyboard = Pane(
        id: "keyboard", title: "Keyboard", symbol: "keyboard.fill", color: .gray, category: .hardware,
        searchTerms: [
            "Key repeat", "Delay until repeat", "Function keys", "Keyboard navigation",
            "Autocorrect", "Capitalize words", "Smart quotes", "Smart dashes",
        ],
        content: { AnyView(KeyboardPane()) }
    )
}

struct KeyboardPane: View {
    // Bumped after each write so the form re-reads the preferences.
    @ViewState private var refresh = 0

    // Stored values for each slider stop, in 15 ms units.
    private static let repeatRates = [120, 90, 60, 30, 12, 6, 2]
    private static let repeatDelays = [120, 94, 68, 35, 25, 15]

    var body: some View {
        let _ = refresh
        Form {
            Section {
                stepSlider(tr("Key repeat rate"), "KeyRepeat", "HIDKeyRepeat", Self.repeatRates, fallback: 6, low: tr("Slow"), high: tr("Fast"))
                stepSlider(tr("Delay until repeat"), "InitialKeyRepeat", "HIDInitialKeyRepeat", Self.repeatDelays, fallback: 25, low: tr("Long"), high: tr("Short"))
                Toggle("Hold a key to repeat it instead of showing accents", isOn: pref("ApplePressAndHoldEnabled", true).inverted)
            }
            Section {
                Toggle("Use F1, F2, etc. keys as standard function keys", isOn: pref("com.apple.keyboard.fnState", false))
                Toggle("Keyboard navigation", isOn: keyboardNavigation)
            }
            Section("Text") {
                Toggle("Correct spelling automatically", isOn: pref("NSAutomaticSpellingCorrectionEnabled", true))
                Toggle("Capitalize words automatically", isOn: pref("NSAutomaticCapitalizationEnabled", true))
                Toggle("Add period with double-space", isOn: pref("NSAutomaticPeriodSubstitutionEnabled", true))
                Toggle("Use smart quotes", isOn: pref("NSAutomaticQuoteSubstitutionEnabled", true))
                Toggle("Use smart dashes", isOn: pref("NSAutomaticDashSubstitutionEnabled", true))
            }
        }
        .formStyle(.grouped)
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in refresh += 1 }
    }

    private var keyboardNavigation: Binding<Bool> {
        let mode = pref("AppleKeyboardUIMode", 0)
        return Binding(get: { mode.wrappedValue != 0 }, set: { mode.wrappedValue = $0 ? 2 : 0 })
    }

    private func stepSlider(
        _ title: String, _ key: String, _ hidKey: String, _ stops: [Int], fallback: Int, low: String, high: String
    ) -> some View {
        let stored = pref(key, fallback)
        let index = Binding<Double>(
            get: {
                let nearest = stops.indices.min { abs(stops[$0] - stored.wrappedValue) < abs(stops[$1] - stored.wrappedValue) }
                return Double(nearest ?? 0)
            },
            set: {
                let units = stops[Int($0.rounded())]
                stored.wrappedValue = units
                // Applies the timing now (in nanoseconds); the stored value covers the next login.
                Shell.run("/usr/bin/hidutil", "property", "--set", "{\"\(hidKey)\":\(units * 15_000_000)}")
            }
        )
        return Slider(value: index, in: 0...Double(stops.count - 1), step: 1) {
            Text(title)
        } minimumValueLabel: {
            Text(low)
        } maximumValueLabel: {
            Text(high)
        }
    }

    private func pref<T>(_ key: String, _ fallback: T) -> Binding<T> {
        Defaults.binding(key, Defaults.global, default: fallback) { refresh += 1 }
    }
}
