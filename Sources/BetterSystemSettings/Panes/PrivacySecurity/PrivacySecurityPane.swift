import SwiftUI

extension Pane {
    static let privacySecurity = Pane(
        id: "privacy-security", title: "Privacy & Security", symbol: "hand.raised.fill", color: .blue, category: .personal,
        searchTerms: ["FileVault", "Firewall", "Gatekeeper", "System Integrity Protection"],
        content: { AnyView(PrivacySecurityPane()) }
    )
}

struct PrivacySecurityPane: View {
    @State private var statuses: [(name: String, value: String)] = []

    // Each tool's output contains one of these words when the feature is on.
    private static let checks: [(name: String, path: String, arguments: [String], on: String)] = [
        ("FileVault", "/usr/bin/fdesetup", ["status"], "is On"),
        ("Firewall", "/usr/libexec/ApplicationFirewall/socketfilterfw", ["--getglobalstate"], "enabled"),
        ("Gatekeeper", "/usr/sbin/spctl", ["--status"], "enabled"),
        ("System Integrity Protection", "/usr/bin/csrutil", ["status"], "enabled"),
    ]

    var body: some View {
        Form {
            Section {
                Text("These settings can only be configured in [System Settings](x-apple.systempreferences:com.apple.settings.PrivacySecurity.extension).")
            }
            Section {
                ForEach(statuses, id: \.name) { LabeledContent($0.name, value: $0.value) }
            }
        }
        .formStyle(.grouped)
        .task {
            statuses = await Task.detached {
                Self.checks.map { check in
                    let result = Shell.execute(check.path, check.arguments)
                    return (check.name, result.status != 0 ? "Unknown" : result.output.contains(check.on) ? "On" : "Off")
                }
            }.value
        }
    }
}
