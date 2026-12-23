import AppKit
import SwiftUI

extension Pane {
    static let accessibility = Pane(
        id: "accessibility", title: "Accessibility", symbol: "accessibility", color: .blue, category: .system,
        searchTerms: [
            "Reduce motion", "Reduce transparency", "Increase contrast", "Differentiate without color",
            "Pointer size", "Cursor size", "Shake mouse pointer to locate",
        ],
        content: { AnyView(AccessibilityPane()) }
    )
}

struct AccessibilityPane: View {
    // Bumped after each write so the form re-reads the preferences.
    @ViewState private var refresh = 0

    private let domain = "com.apple.universalaccess"

    var body: some View {
        let _ = refresh
        Form {
            Section("Display") {
                Toggle("Reduce motion", isOn: flag("reduceMotion", "AXInterfaceReduceMotionStatusDidChange"))
                Toggle("Reduce transparency", isOn: flag("reduceTransparency", "AXInterfaceReduceTransparencyStatusDidChange"))
                Toggle("Increase contrast", isOn: flag("increaseContrast", "AXInterfaceIncreaseContrastStatusDidChange"))
                Toggle("Differentiate without color", isOn: flag("differentiateWithoutColor", "AXInterfaceDifferentiateWithoutColorStatusDidChange"))
            }
            Section {
                Slider(value: pointerSize, in: 1...4) {
                    Text("Pointer size")
                } minimumValueLabel: {
                    Text("Normal")
                } maximumValueLabel: {
                    Text("Large")
                }
                Toggle("Shake mouse pointer to locate", isOn: Defaults.binding(
                    "CGDisableCursorLocationMagnification", Defaults.global, default: false
                ) { refresh += 1 }.inverted)
            } header: {
                Text("Pointer")
            } footer: {
                Text("Some changes only reach apps that are opened afterward. VoiceOver, Zoom, and the other features aren't implemented yet.")
            }
        }
        .formStyle(.grouped)
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in refresh += 1 }
    }

    private var pointerSize: Binding<Double> {
        Binding(
            get: { Defaults.value("mouseDriverCursorSize", domain, default: 1.0) },
            set: {
                Defaults.set($0, "mouseDriverCursorSize", domain)
                Self.setCursorScale($0)
                refresh += 1
            }
        )
    }

    // Private SkyLight call; the preference alone only applies at the next login.
    private static func setCursorScale(_ scale: Double) {
        typealias MainConnection = @convention(c) () -> Int32
        typealias SetScale = @convention(c) (Int32, Float) -> Int32
        guard let skyLight = dlopen("/System/Library/PrivateFrameworks/SkyLight.framework/SkyLight", RTLD_LAZY),
              let connection = dlsym(skyLight, "SLSMainConnectionID"),
              let set = dlsym(skyLight, "SLSSetCursorScale") else { return }
        _ = unsafeBitCast(set, to: SetScale.self)(unsafeBitCast(connection, to: MainConnection.self)(), Float(scale))
    }

    private func flag(_ key: String, _ notification: String) -> Binding<Bool> {
        Defaults.binding(key, domain, default: false) {
            DistributedNotificationCenter.default().postNotificationName(.init(notification), object: nil, deliverImmediately: true)
            refresh += 1
        }
    }
}
