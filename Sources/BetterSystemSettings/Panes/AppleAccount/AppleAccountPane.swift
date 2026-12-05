import SwiftUI

extension Pane {
    static let appleAccount = Pane(
        id: "apple-account", title: "Apple Account", symbol: "person.crop.circle.fill", color: .gray, category: .internet,
        searchTerms: ["iCloud", "Apple ID", "iCloud Drive"],
        content: { AnyView(AppleAccountPane()) }
    )
}

struct AppleAccountPane: View {
    private enum State {
        case signedIn([String: Any])
        case signedOut
        // macOS refused to let this app read the file.
        case unreadable
    }

    // The signed-in iCloud account, as macOS records it in the MobileMeAccounts preferences file.
    private static func load() -> State {
        let path = NSHomeDirectory() + "/Library/Preferences/MobileMeAccounts.plist"
        guard FileManager.default.fileExists(atPath: path) else { return .signedOut }
        guard let data = FileManager.default.contents(atPath: path),
              let preferences = try? PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any]
        else { return .unreadable }
        return (preferences["Accounts"] as? [[String: Any]])?.first.map(State.signedIn) ?? .signedOut
    }

    private let state = load()

    private var account: [String: Any]? {
        if case .signedIn(let account) = state { return account }
        return nil
    }

    // Friendlier names for the service identifiers macOS stores.
    private static let serviceNames = [
        "MOBILE_DOCUMENTS": "iCloud Drive", "PHOTO_STREAM": "Photos", "CLOUDPHOTO": "Photos",
        "MAIL_AND_NOTES": "Mail", "BOOKMARKS": "Safari", "KEYCHAIN_SYNC": "Passwords & Keychain",
        "FIND_MY_MAC": "Find My Mac", "BACK_TO_MY_MAC": "Back to My Mac",
    ]

    var body: some View {
        Form {
            SystemSettingsNotice(paneID: "com.apple.systempreferences.AppleIDSettings")
            Section {
                if let account {
                    LabeledContent("Name", value: account["DisplayName"] as? String ?? "")
                    LabeledContent("Apple Account", value: account["AccountID"] as? String ?? "")
                } else if case .unreadable = state {
                    Text("Account details aren't available to this app.").foregroundStyle(.secondary)
                } else {
                    Text("Not signed in.").foregroundStyle(.secondary)
                }
            }
            if !services.isEmpty {
                Section("iCloud") {
                    ForEach(services, id: \.name) { LabeledContent($0.name, value: $0.enabled ? "On" : "Off") }
                }
            }
        }
        .formStyle(.grouped)
    }

    private var services: [(name: String, enabled: Bool)] {
        let entries = account?["Services"] as? [[String: Any]] ?? []
        var seen = Set<String>()
        return entries.compactMap { entry -> (name: String, enabled: Bool)? in
            guard let identifier = entry["Name"] as? String else { return nil }
            let name = Self.serviceNames[identifier] ?? identifier.replacingOccurrences(of: "_", with: " ").capitalized
            guard seen.insert(name).inserted else { return nil }
            return (name, entry["Enabled"] as? Bool ?? false)
        }
        .sorted { $0.name < $1.name }
    }
}
