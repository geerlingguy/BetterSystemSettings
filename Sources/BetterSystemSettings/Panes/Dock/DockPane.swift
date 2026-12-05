import AppKit
import SwiftUI

extension Pane {
    static let dock = Pane(
        id: "dock", title: "Dock", symbol: "dock.rectangle", category: .personal,
        searchTerms: [
            "Dock size", "Magnification", "Position on screen", "Minimize effect",
            "Automatically hide the Dock", "Recent applications",
        ],
        settingsID: "com.apple.Desktop-Settings.extension"
    ) { DockPane() }
}

struct DockPane: View {
    private let domain = "com.apple.dock"

    @State private var size = 48.0
    @State private var magnify = false
    @State private var magnifiedSize = 64.0
    @State private var position = "bottom"
    @State private var minimizeEffect = "genie"
    @State private var minimizeIntoIcon = false
    @State private var animateOpening = true
    @State private var autohide = false
    @State private var showIndicators = true
    @State private var showRecents = true

    var body: some View {
        Form {
            Section {
                slider("Size", $size, "tilesize")
                Toggle("Magnification", isOn: setting($magnify, "magnification"))
                slider("Magnified size", $magnifiedSize, "largesize")
                    .disabled(!magnify)
            }
            Section {
                Picker("Position on screen", selection: setting($position, "orientation")) {
                    Text("Left").tag("left")
                    Text("Bottom").tag("bottom")
                    Text("Right").tag("right")
                }
                .pickerStyle(.segmented)
                Picker("Minimize windows using", selection: setting($minimizeEffect, "mineffect")) {
                    Text("Genie effect").tag("genie")
                    Text("Scale effect").tag("scale")
                }
            }
            Section {
                Toggle("Minimize windows into application icon", isOn: setting($minimizeIntoIcon, "minimize-to-application"))
                Toggle("Animate opening applications", isOn: setting($animateOpening, "launchanim"))
                Toggle("Automatically hide and show the Dock", isOn: setting($autohide, "autohide"))
                Toggle("Show indicators for open applications", isOn: setting($showIndicators, "show-process-indicators"))
                Toggle("Show recent applications in Dock", isOn: setting($showRecents, "show-recents"))
            }
        }
        .formStyle(.grouped)
        .onAppear(perform: load)
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in load() }
    }

    // Writes only on user changes, so loading state never restarts the Dock.
    private func setting<T>(_ state: Binding<T>, _ key: String) -> Binding<T> {
        Binding(
            get: { state.wrappedValue },
            set: {
                state.wrappedValue = $0
                apply($0, key)
            }
        )
    }

    private func slider(_ title: String, _ value: Binding<Double>, _ key: String) -> some View {
        Slider(value: value, in: 16...128) {
            Text(title)
        } minimumValueLabel: {
            Text("Small")
        } maximumValueLabel: {
            Text("Large")
        } onEditingChanged: { editing in
            if !editing { apply(value.wrappedValue, key) }
        }
    }

    private func apply(_ value: Any, _ key: String) {
        Defaults.set(value, key, domain)
        Shell.run("/usr/bin/killall", "Dock")
    }

    private func load() {
        size = Defaults.value("tilesize", domain, default: 48.0)
        magnify = Defaults.value("magnification", domain, default: false)
        magnifiedSize = Defaults.value("largesize", domain, default: 64.0)
        position = Defaults.value("orientation", domain, default: "bottom")
        minimizeEffect = Defaults.value("mineffect", domain, default: "genie")
        minimizeIntoIcon = Defaults.value("minimize-to-application", domain, default: false)
        animateOpening = Defaults.value("launchanim", domain, default: true)
        autohide = Defaults.value("autohide", domain, default: false)
        showIndicators = Defaults.value("show-process-indicators", domain, default: true)
        showRecents = Defaults.value("show-recents", domain, default: true)
    }
}
