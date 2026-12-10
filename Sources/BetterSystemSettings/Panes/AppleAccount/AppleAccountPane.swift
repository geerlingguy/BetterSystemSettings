import SwiftUI

extension Pane {
    static let appleAccount = Pane(
        id: "apple-account", title: "Apple Account", symbol: "person.crop.circle.fill", color: .gray, category: .internet,
        searchTerms: ["iCloud", "Apple ID"],
        content: { AnyView(AppleAccountPane()) }
    )
}

struct AppleAccountPane: View {
    private let account = AppleAccount.current()

    var body: some View {
        Form {
            SystemSettingsNotice(paneID: "com.apple.systempreferences.AppleIDSettings")
            Section {
                if let account {
                    LabeledContent("Name", value: NSFullUserName())
                    LabeledContent("Apple Account", value: account.email ?? tr("Signed in"))
                } else {
                    // No link on record doesn't prove the Mac is signed out.
                    Text("Account details aren't available to this app.").foregroundStyle(.secondary)
                }
            }
        }
        .formStyle(.grouped)
    }
}

// The Apple Account linked to this Mac user, read from the user's directory record.
struct AppleAccount {
    let email: String?

    static func current() -> AppleAccount? {
        let email = linkedEmail()
        // A linked user also carries an alias that starts with this prefix.
        let linked = attribute("RecordName").contains { $0.hasPrefix("com.apple.idms.appleid") }
        return email != nil || linked ? AppleAccount(email: email) : nil
    }

    // `dscl -plist` prints a dictionary with one array of strings for the attribute.
    private static func attribute(_ name: String) -> [String] {
        let output = Shell.run("/usr/bin/dscl", "-plist", ".", "-read", "/Users/\(NSUserName())", name)
        let plist = try? PropertyListSerialization.propertyList(from: Data(output.utf8), format: nil) as? [String: Any]
        return plist?.values.first as? [String] ?? []
    }

    // LinkedIdentity holds a nested property list: appleid.apple.com > linked identities > full name.
    private static func linkedEmail() -> String? {
        for value in attribute("LinkedIdentity") {
            guard let plist = try? PropertyListSerialization.propertyList(from: Data(value.utf8), format: nil) as? [String: Any],
                  let provider = plist["appleid.apple.com"] as? [String: Any],
                  let identity = (provider["linked identities"] as? [[String: Any]])?.first else { continue }
            if let email = identity["full name"] as? String ?? identity["name"] as? String { return email }
        }
        return nil
    }
}
