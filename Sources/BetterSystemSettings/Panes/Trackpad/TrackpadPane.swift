import AppKit
import SwiftUI

extension Pane {
    static let trackpad = Pane(
        id: "trackpad", title: "Trackpad", symbol: "hand.point.up.left.fill", color: .mint, category: .hardware,
        searchTerms: [
            "Tracking speed", "Tap to click", "Secondary click", "Click pressure", "Quiet Click", "Force Click", "Look up",
            "Scroll direction", "Natural scrolling", "Pinch to zoom", "Smart zoom", "Rotate", "Three finger drag",
            "Gestures", "Swipe between pages", "Notification Center", "Mission Control", "App Exposé", "Show Desktop",
        ],
        content: { AnyView(TrackpadPane()) }
    )
}

struct TrackpadPane: View {
    // Bumped after each write so the form re-reads the preferences.
    @ViewState private var refresh = 0
    @ViewState private var tab = 0
    // The row under the pointer picks which gesture the preview plays.
    @ViewState private var hovered: TrackpadGesture?

    // Built-in and Bluetooth trackpads keep the same keys in separate domains.
    private static let domains = ["com.apple.AppleMultitouchTrackpad", "com.apple.driver.AppleBluetoothMultitouch.trackpad"]
    private static let defaults: [TrackpadGesture] = [.point, .scroll, .swipeApps]
    private let dock = "com.apple.dock"

    var body: some View {
        let _ = refresh
        Form {
            Section {
                VStack(spacing: 12) {
                    TrackpadPreview(gesture: hovered ?? Self.defaults[tab]).frame(height: 150)
                    Picker("Settings", selection: $tab) {
                        Text("Point & Click").tag(0)
                        Text("Scroll & Zoom").tag(1)
                        Text("More Gestures").tag(2)
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                    .onChange(of: tab) { hovered = nil }
                }
                .listRowInsets(EdgeInsets())
                .listRowBackground(Color.clear)
            }
            Section {
                switch tab {
                case 0: pointAndClick
                case 1: scrollAndZoom
                default: moreGestures
                }
            }
        }
        .formStyle(.grouped)
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in refresh += 1 }
    }

    @ViewBuilder
    private var pointAndClick: some View {
        row(.point) {
            StepSlider(title: tr("Tracking speed"), value: trackingSpeed, stops: InputSettings.trackingStops, low: tr("Slow"), high: tr("Fast"))
        }
        row(.click) {
            StepSlider(title: tr("Click"), value: clickPressure, stops: [0, 1, 2], low: tr("Light click"), high: tr("Firm"))
        }
        row(.click) { Toggle("Quiet Click", isOn: quietClick) }
        row(.click) {
            Toggle(isOn: flag("ForceSuppressed", false).inverted) {
                Text("Force Click and haptic feedback")
                Text("Press firmly for Quick Look, Look Up, and variable-speed media controls.")
            }
        }
        row(.lookUp) {
            Picker("Look up & data detectors", selection: lookUp) {
                Text("Off").tag(0)
                Text("Force Click with One Finger").tag(1)
                Text("Tap with Three Fingers").tag(2)
            }
        }
        row(.secondaryClick) {
            Picker("Secondary click", selection: secondaryClick) {
                Text("Off").tag(0)
                Text("Click with two fingers").tag(1)
                Text("Click in bottom right corner").tag(2)
                Text("Click in bottom left corner").tag(3)
            }
        }
        row(.tap) {
            Toggle(isOn: flag("Clicking", false) {
                Defaults.set($0 ? 1 : 0, "com.apple.mouse.tapBehavior", Defaults.global)
            }) {
                Text("Tap to click")
                Text("Tap with one finger")
            }
        }
    }

    @ViewBuilder
    private var scrollAndZoom: some View {
        row(.scroll) {
            Toggle(isOn: Binding(
                get: { InputSettings.naturalScrolling },
                set: {
                    InputSettings.setNaturalScrolling($0)
                    refresh += 1
                }
            )) {
                Text("Natural scrolling")
                Text("Content tracks finger movement")
            }
        }
        row(.zoom) {
            Toggle(isOn: flag("TrackpadPinch", true)) {
                Text("Zoom in or out")
                Text("Pinch with two fingers")
            }
        }
        row(.smartZoom) {
            Toggle(isOn: flag("TrackpadTwoFingerDoubleTapGesture", true)) {
                Text("Smart zoom")
                Text("Double-tap with two fingers")
            }
        }
        row(.rotate) {
            Toggle(isOn: flag("TrackpadRotate", true)) {
                Text("Rotate")
                Text("Rotate with two fingers")
            }
        }
    }

    @ViewBuilder
    private var moreGestures: some View {
        row(.swipePages) {
            Toggle(isOn: Defaults.binding("AppleEnableSwipeNavigateWithScrolls", Defaults.global, default: true) { refresh += 1 }) {
                Text("Swipe between pages")
                Text("Scroll left or right with two fingers")
            }
        }
        row(.swipeApps) {
            Toggle(isOn: swipe("Horiz")) {
                Text("Swipe between full-screen applications")
                Text("Swipe left or right with three or four fingers")
            }
        }
        row(.notificationCenter) {
            Toggle(isOn: Binding(
                get: { Defaults.value("TrackpadTwoFingerFromRightEdgeSwipeGesture", Self.domains[0], default: 3) != 0 },
                set: {
                    write($0 ? 3 : 0, "TrackpadTwoFingerFromRightEdgeSwipeGesture")
                    changed()
                }
            )) {
                Text("Notification Center")
                Text("Swipe left from the right edge with two fingers")
            }
        }
        row(.missionControl) {
            Toggle(isOn: dockGesture("showMissionControlGestureEnabled", true)) {
                Text("Mission Control")
                Text("Swipe up with three or four fingers")
            }
        }
        row(.appExpose) {
            Toggle(isOn: dockGesture("showAppExposeGestureEnabled", false)) {
                Text("App Exposé")
                Text("Swipe down with three or four fingers")
            }
        }
        row(.showDesktop) {
            Toggle(isOn: dockGesture("showDesktopGestureEnabled", true)) {
                Text("Show Desktop")
                Text("Spread with thumb and three fingers")
            }
        }
        row(.drag) {
            Toggle(isOn: flag("TrackpadThreeFingerDrag", false) {
                // Three-finger swipes conflict with dragging, so they move to four fingers.
                if $0 {
                    write(0, "TrackpadThreeFingerHorizSwipeGesture")
                    write(0, "TrackpadThreeFingerVertSwipeGesture")
                }
            }) {
                Text("Three finger drag")
                Text("Move windows and select text with three fingers")
            }
        }
    }

    // Plays the row's gesture in the preview while the pointer is over it.
    private func row<Content: View>(_ gesture: TrackpadGesture, @ViewBuilder _ content: () -> Content) -> some View {
        content()
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
            .onHover { inside in
                if inside { hovered = gesture } else if hovered == gesture { hovered = nil }
            }
    }

    // 0 off, 1 Force Click, 2 three-finger tap.
    private var lookUp: Binding<Int> {
        Binding(
            get: {
                if Defaults.value("TrackpadThreeFingerTapGesture", Self.domains[0], default: 0) == 2 { return 2 }
                return Defaults.value("com.apple.trackpad.forceClick", Defaults.global, default: true) ? 1 : 0
            },
            set: {
                write($0 == 2 ? 2 : 0, "TrackpadThreeFingerTapGesture")
                Defaults.set($0 == 1, "com.apple.trackpad.forceClick", Defaults.global)
                changed()
            }
        )
    }

    // Three- and four-finger swipes on one axis; three fingers stay free while they drag.
    private func swipe(_ axis: String) -> Binding<Bool> {
        Binding(
            get: {
                Defaults.value("TrackpadThreeFinger\(axis)SwipeGesture", Self.domains[0], default: 2) == 2
                    || Defaults.value("TrackpadFourFinger\(axis)SwipeGesture", Self.domains[0], default: 2) == 2
            },
            set: {
                setSwipe(axis, $0)
                changed()
            }
        )
    }

    private func setSwipe(_ axis: String, _ on: Bool) {
        let dragging = Defaults.value("TrackpadThreeFingerDrag", Self.domains[0], default: false)
        write(on && !dragging ? 2 : 0, "TrackpadThreeFinger\(axis)SwipeGesture")
        write(on ? 2 : 0, "TrackpadFourFinger\(axis)SwipeGesture")
    }

    // Gestures the Dock handles; it only reads them at launch.
    private func dockGesture(_ key: String, _ fallback: Bool) -> Binding<Bool> {
        Binding(
            get: { Defaults.value(key, dock, default: fallback) },
            set: {
                Defaults.set($0, key, dock)
                if key == "showDesktopGestureEnabled" {
                    write($0 ? 2 : 0, "TrackpadFourFingerPinchGesture")
                    write($0 ? 2 : 0, "TrackpadFiveFingerPinchGesture")
                } else {
                    let vertical = Defaults.value("showMissionControlGestureEnabled", dock, default: true)
                        || Defaults.value("showAppExposeGestureEnabled", dock, default: false)
                    setSwipe("Vert", vertical)
                }
                Shell.run("/usr/bin/killall", "Dock")
                changed()
            }
        )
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

    private var clickPressure: Binding<Double> {
        Binding(
            get: { Double(Defaults.value("FirstClickThreshold", Self.domains[0], default: 1)) },
            set: {
                write(Int($0), "FirstClickThreshold")
                write(Int($0), "SecondClickThreshold")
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
    private var quietClick: Binding<Bool> {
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
