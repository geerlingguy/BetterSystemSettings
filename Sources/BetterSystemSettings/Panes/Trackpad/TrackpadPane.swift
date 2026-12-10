import AppKit
import SwiftUI

extension Pane {
    static let trackpad = Pane(
        id: "trackpad", title: "Trackpad", symbol: "hand.point.up.left.fill", color: .mint, category: .hardware,
        searchTerms: [
            "Tracking speed", "Tap to click", "Secondary click", "Click pressure", "Silent clicking", "Force Click",
            "Scroll direction", "Natural scrolling", "Pinch to zoom", "Smart zoom", "Rotate", "Three finger drag",
        ],
        content: { AnyView(TrackpadPane()) }
    )
}

struct TrackpadPane: View {
    // Bumped after each write so the form re-reads the preferences.
    @State private var refresh = 0

    // Built-in and Bluetooth trackpads keep the same keys in separate domains.
    private static let domains = ["com.apple.AppleMultitouchTrackpad", "com.apple.driver.AppleBluetoothMultitouch.trackpad"]

    var body: some View {
        let _ = refresh
        Form {
            Section("Point & Click") {
                StepSlider(title: tr("Tracking speed"), value: trackingSpeed, stops: InputSettings.trackingStops, low: tr("Slow"), high: tr("Fast"))
                Toggle("Tap to click", isOn: flag("Clicking", false) {
                    Defaults.set($0 ? 1 : 0, "com.apple.mouse.tapBehavior", Defaults.global)
                })
                Picker("Secondary click", selection: secondaryClick) {
                    Text("Off").tag(0)
                    Text("Click with two fingers").tag(1)
                    Text("Click in bottom right corner").tag(2)
                    Text("Click in bottom left corner").tag(3)
                }
                Picker("Click pressure", selection: clickPressure) {
                    Text("Light click").tag(0)
                    Text("Medium").tag(1)
                    Text("Firm").tag(2)
                }
                Toggle("Silent clicking", isOn: silentClicking)
                Toggle("Force Click and haptic feedback", isOn: flag("ForceSuppressed", false).inverted)
            }
            Section("Scroll & Zoom") {
                Toggle("Natural scrolling", isOn: Binding(
                    get: { InputSettings.naturalScrolling },
                    set: {
                        InputSettings.setNaturalScrolling($0)
                        refresh += 1
                    }
                ))
                Toggle("Zoom in or out with a pinch", isOn: flag("TrackpadPinch", true))
                Toggle("Smart zoom with a two-finger double-tap", isOn: flag("TrackpadTwoFingerDoubleTapGesture", true))
                Toggle("Rotate with two fingers", isOn: flag("TrackpadRotate", true))
            }
            Section("Dragging") {
                Toggle("Three finger drag", isOn: flag("TrackpadThreeFingerDrag", false) {
                    // Three-finger swipes conflict with dragging, so they turn off with it.
                    if $0 {
                        write(0, "TrackpadThreeFingerHorizSwipeGesture")
                        write(0, "TrackpadThreeFingerVertSwipeGesture")
                    }
                })
            }
        }
        .formStyle(.grouped)
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in refresh += 1 }
    }

    private var trackingSpeed: Binding<Double> {
        Binding(
            get: { Defaults.value("com.apple.trackpad.scaling", Defaults.global, default: 0.6875) },
            set: {
                Defaults.set($0, "com.apple.trackpad.scaling", Defaults.global)
                InputSettings.setAcceleration("HIDTrackpadAcceleration", $0)
                refresh += 1
            }
        )
    }

    private var clickPressure: Binding<Int> {
        Binding(
            get: { Defaults.value("FirstClickThreshold", Self.domains[0], default: 1) },
            set: {
                write($0, "FirstClickThreshold")
                write($0, "SecondClickThreshold")
                changed()
            }
        )
    }

    // Corner is stored as 0 off, 1 bottom left, 2 bottom right.
    private var secondaryClick: Binding<Int> {
        Binding(
            get: {
                switch Defaults.value("TrackpadCornerSecondaryClick", Self.domains[0], default: 0) {
                case 2: 2
                case 1: 3
                default: Defaults.value("TrackpadRightClick", Self.domains[0], default: true) ? 1 : 0
                }
            },
            set: {
                write($0 == 1, "TrackpadRightClick")
                write([2: 2, 3: 1][$0] ?? 0, "TrackpadCornerSecondaryClick")
                Defaults.set($0 != 0, "com.apple.trackpad.enableSecondaryClick", Defaults.global)
                changed()
            }
        )
    }

    // Strength 0 clicks without sound, 1 is the normal click.
    private var silentClicking: Binding<Bool> {
        Binding(
            get: { Defaults.value("ActuationStrength", Self.domains[0], default: 1) == 0 },
            set: {
                write($0 ? 0 : 1, "ActuationStrength")
                changed()
            }
        )
    }

    private func flag(_ key: String, _ fallback: Bool, also: @escaping (Bool) -> Void = { _ in }) -> Binding<Bool> {
        Binding(
            get: { Defaults.value(key, Self.domains[0], default: fallback) },
            set: {
                write($0, key)
                also($0)
                changed()
            }
        )
    }

    private func write(_ value: Any, _ key: String) {
        for domain in Self.domains { Defaults.set(value, key, domain) }
    }

    private func changed() {
        InputSettings.activate()
        refresh += 1
    }
}
