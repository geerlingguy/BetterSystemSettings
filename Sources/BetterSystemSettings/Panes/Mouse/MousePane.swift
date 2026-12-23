import AppKit
import SwiftUI

extension Pane {
    static let mouse = Pane(
        id: "mouse", title: "Mouse", symbol: "computermouse.fill", color: .teal, category: .hardware,
        searchTerms: ["Tracking speed", "Scrolling speed", "Scroll direction", "Natural scrolling", "Double-click speed"],
        content: { AnyView(MousePane()) }
    )
}

struct MousePane: View {
    // Bumped after each write so the form re-reads the preferences.
    @ViewState private var refresh = 0

    private static let scrollStops = [0, 0.125, 0.215, 0.3125, 0.5, 0.75, 1, 1.7]
    // Seconds allowed between clicks, slowest first.
    private static let doubleClickStops = [5, 4, 3, 2, 1.5, 1.1, 0.8, 0.5, 0.35, 0.25, 0.15]

    var body: some View {
        let _ = refresh
        Form {
            Section {
                StepSlider(
                    title: tr("Tracking speed"), value: pref("com.apple.mouse.scaling", 0.6875, hidKey: "HIDMouseAcceleration"),
                    stops: InputSettings.trackingStops, low: tr("Slow"), high: tr("Fast")
                )
                StepSlider(
                    title: tr("Scrolling speed"), value: pref("com.apple.scrollwheel.scaling", 0.3125, hidKey: "HIDScrollAcceleration"),
                    stops: Self.scrollStops, low: tr("Slow"), high: tr("Fast")
                )
                StepSlider(
                    title: tr("Double-click speed"), value: pref("com.apple.mouse.doubleClickThreshold", 0.5),
                    stops: Self.doubleClickStops, low: tr("Slow"), high: tr("Fast")
                )
            }
            Section {
                Toggle("Natural scrolling", isOn: Binding(
                    get: { InputSettings.naturalScrolling },
                    set: {
                        InputSettings.setNaturalScrolling($0)
                        refresh += 1
                    }
                ))
            }
        }
        .formStyle(.grouped)
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in refresh += 1 }
    }

    private func pref(_ key: String, _ fallback: Double, hidKey: String? = nil) -> Binding<Double> {
        Defaults.binding(key, Defaults.global, default: fallback) {
            if let hidKey {
                InputSettings.setAcceleration(hidKey, Defaults.value(key, Defaults.global, default: fallback))
            }
            refresh += 1
        }
    }
}
