import AppKit
import SwiftUI

extension Pane {
    static let dock = Pane(
        id: "dock", title: "Dock", symbol: "dock.rectangle", color: .black, category: .personal,
        searchTerms: [
            "Dock size", "Magnification", "Position on screen", "Minimize effect",
            "Automatically hide the Dock", "Recent applications", "Hidden applications",
        ],
        content: { AnyView(DockPane()) }
    )
}

struct DockPane: View {
    private let domain = "com.apple.dock"

    @ViewState private var size = 48.0
    @ViewState private var magnify = false
    @ViewState private var magnifiedSize = 64.0
    @ViewState private var position = "bottom"
    @ViewState private var minimizeEffect = "genie"
    @ViewState private var minimizeIntoIcon = false
    @ViewState private var animateOpening = true
    @ViewState private var autohide = false
    @ViewState private var showIndicators = true
    @ViewState private var showRecents = true
    @ViewState private var dimHidden = false

    var body: some View {
        Form {
            Section {
                slider(tr("Size"), $size, "tilesize")
                Toggle("Magnification", isOn: setting($magnify, "magnification"))
                slider(tr("Magnified size"), $magnifiedSize, "largesize")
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
                Toggle("Dim icons of hidden applications", isOn: setting($dimHidden, "showhidden"))
            }
        }
        .formStyle(.grouped)
        .onAppear(perform: load)
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in load() }
    }

    // Writes only on user changes, so loading state never touches the Dock.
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
        Slider(value: setting(value, key), in: Self.sizes) {
            Text(title)
        } minimumValueLabel: {
            Text("Small")
        } maximumValueLabel: {
            Text("Large")
        }
    }

    private static let sizes = 16.0...128.0

    private static func fraction(_ size: Double) -> Float {
        Float((size - sizes.lowerBound) / (sizes.upperBound - sizes.lowerBound))
    }

    private static func size(_ fraction: Float?, default fallback: Double) -> Double {
        fraction.map { sizes.lowerBound + Double($0) * (sizes.upperBound - sizes.lowerBound) } ?? fallback
    }

    private func apply(_ value: Any, _ key: String) {
        Defaults.set(value, key, domain)
        switch (key, value) {
        case ("tilesize", let size as Double): CoreDock.set("TileSize", size: Self.fraction(size))
        case ("largesize", let size as Double): CoreDock.set("MagnificationSize", size: Self.fraction(size))
        case ("magnification", let on as Bool): CoreDock.set("MagnificationEnabled", enabled: on)
        case ("autohide", let on as Bool): CoreDock.set("AutoHideEnabled", enabled: on)
        case ("minimize-to-application", let on as Bool): CoreDock.set("MinimizeInPlace", enabled: on)
        case ("launchanim", let on as Bool): CoreDock.set("LaunchAnimationsEnabled", enabled: on)
        // Orientation is 2 bottom, 3 left, 4 right; pinning 0 leaves it alone.
        case ("orientation", let side as String): CoreDock.set("OrientationAndPinning", codes: ["bottom": 2, "left": 3, "right": 4][side] ?? 2, 0)
        // Effect is 1 genie, 2 scale.
        case ("mineffect", let effect as String): CoreDock.set("Effect", code: effect == "scale" ? 2 : 1)
        // The remaining keys have no live call, so the Dock restarts.
        default: Shell.run("/usr/bin/killall", "Dock")
        }
    }

    private func load() {
        size = Self.size(CoreDock.tileSize, default: Defaults.value("tilesize", domain, default: 48.0))
        magnify = Defaults.value("magnification", domain, default: false)
        magnifiedSize = Self.size(CoreDock.magnificationSize, default: Defaults.value("largesize", domain, default: 64.0))
        position = Defaults.value("orientation", domain, default: "bottom")
        minimizeEffect = Defaults.value("mineffect", domain, default: "genie")
        minimizeIntoIcon = Defaults.value("minimize-to-application", domain, default: false)
        animateOpening = Defaults.value("launchanim", domain, default: true)
        autohide = Defaults.value("autohide", domain, default: false)
        showIndicators = Defaults.value("show-process-indicators", domain, default: true)
        showRecents = Defaults.value("show-recents", domain, default: true)
        dimHidden = Defaults.value("showhidden", domain, default: false)
    }
}
