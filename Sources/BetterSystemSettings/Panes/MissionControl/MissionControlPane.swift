import AppKit
import SwiftUI

extension Pane {
    static let missionControl = Pane(
        id: "mission-control", title: "Mission Control", symbol: "rectangle.3.group.fill", color: .purple, category: .personal,
        searchTerms: ["Spaces", "Hot corners", "Exposé", "Group windows by application", "Displays have separate Spaces", "Animation speed"],
        content: { AnyView(MissionControlPane()) }
    )
}

struct MissionControlPane: View {
    // Bumped after each write so the form re-reads the preferences.
    @ViewState private var refresh = 0

    private let dock = "com.apple.dock"
    private let spaces = "com.apple.spaces"
    // The value when this pane first opened; a different one is waiting on a logout.
    private static let spansAtOpen = Defaults.value("spans-displays", "com.apple.spaces", default: false)

    private static let corners = [(tr("Top left"), "tl"), (tr("Top right"), "tr"), (tr("Bottom left"), "bl"), (tr("Bottom right"), "br")]
    // Values the Dock stores for each hot corner action.
    private static let actions = [
        ("–", 1), (tr("Mission Control"), 2), (tr("Application Windows"), 3), (tr("Desktop"), 4), (tr("Notification Center"), 12),
        (tr("Start Screen Saver"), 5), (tr("Disable Screen Saver"), 6), (tr("Put Display to Sleep"), 10), (tr("Lock Screen"), 13),
        (tr("Quick Note"), 14),
    ]

    var body: some View {
        let _ = refresh
        Form {
            Section {
                Toggle("Automatically rearrange Spaces based on most recent use", isOn: dockFlag("mru-spaces", true))
                Toggle("When switching to an application, switch to a Space with open windows", isOn: Defaults.binding(
                    "AppleSpacesSwitchOnActivate", Defaults.global, default: true
                ) { refresh += 1 })
                Toggle("Group windows by application", isOn: dockFlag("expose-group-apps", false))
                Toggle("Displays have separate Spaces", isOn: Defaults.binding(
                    "spans-displays", spaces, default: false
                ) { refresh += 1 }.inverted)
            }
            Section {
                Picker("Animation speed", selection: animation) {
                    Text("Default").tag(0.0)
                    Text("Fast").tag(0.15)
                    Text("Fastest").tag(0.05)
                }
            }
            Section("Hot Corners") {
                ForEach(Self.corners, id: \.1) { name, key in
                    Picker(name, selection: corner(key)) {
                        ForEach(Self.actions, id: \.1) { Text($0.0).tag($0.1) }
                    }
                }
            }
        }
        .formStyle(.grouped)
        .safeAreaInset(edge: .top, spacing: 0) {
            if Defaults.value("spans-displays", spaces, default: false) != Self.spansAtOpen {
                PendingNotice(message: tr("Separate Spaces for displays takes effect after you log out."))
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in refresh += 1 }
    }

    private func dockFlag(_ key: String, _ fallback: Bool) -> Binding<Bool> {
        Defaults.binding(key, dock, default: fallback, changed: restartDock)
    }

    // Seconds; the key is absent at the default speed.
    private var animation: Binding<Double> {
        Binding(
            get: { Defaults.value("expose-animation-duration", dock, default: 0.0) },
            set: {
                Defaults.set($0 == 0 ? nil : $0, "expose-animation-duration", dock)
                restartDock()
            }
        )
    }

    private func corner(_ key: String) -> Binding<Int> {
        Binding(
            // Unset corners read as 0, which means the same as 1.
            get: { max(1, Defaults.value("wvous-\(key)-corner", dock, default: 1)) },
            set: {
                Defaults.set($0, "wvous-\(key)-corner", dock)
                Defaults.set(0, "wvous-\(key)-modifier", dock)
                restartDock()
            }
        )
    }

    // The Dock owns Mission Control and only reads these settings at launch.
    private func restartDock() {
        Shell.run("/usr/bin/killall", "Dock")
        refresh += 1
    }
}
