import SwiftUI

extension Pane {
    static let users = Pane(
        id: "users", title: "Users & Groups", symbol: "person.2.fill", color: .blue, category: .system,
        searchTerms: ["Accounts", "Guest user", "Administrator", "Login window", "Automatic login"],
        content: { AnyView(UsersPane()) }
    )
}

struct UsersPane: View {
    @ViewState private var users: [UserAccount] = []
    @ViewState private var settings = LoginSettings()
    @ViewState private var saved = LoginSettings()

    var body: some View {
        Form {
            Section("Users") {
                ForEach(users) { user in
                    LabeledContent {
                        Text(user.admin ? tr("Admin") : tr("Standard"))
                    } label: {
                        Text(user.fullName + (user.name == NSUserName() ? " " + tr("(you)") : ""))
                        Text(user.name)
                    }
                }
            }
            Section {
                Toggle("Allow guests to log in to this computer", isOn: $settings.guest)
                Picker("Display login window as", selection: $settings.showNameField) {
                    Text("List of users").tag(false)
                    Text("Name and password").tag(true)
                }
                LabeledContent("Automatic login", value: saved.automaticLogin ?? tr("Off"))
            } header: {
                Text("Login Options")
            } footer: {
                Text("Adding, removing, and changing users, and automatic login, aren't implemented yet.")
            }
            Section {
                HStack {
                    Spacer()
                    Button("Revert") { settings = saved }
                    Button("Apply…", action: apply)
                }
                .disabled(settings == saved)
            }
        }
        .formStyle(.grouped)
        .onAppear(perform: load)
    }

    private func load() {
        users = UserAccount.all()
        saved = LoginSettings.current()
        settings = saved
    }

    private func apply() {
        var commands: [String] = []
        if settings.guest != saved.guest {
            commands.append("/usr/sbin/sysadminctl -guestAccount \(settings.guest ? "on" : "off")")
        }
        if settings.showNameField != saved.showNameField {
            commands.append("/usr/bin/defaults write \(LoginSettings.domain) SHOWFULLNAME -bool \(settings.showNameField)")
        }
        Shell.runAsRoot(commands.joined(separator: "; "))
        load()
    }
}

struct UserAccount: Identifiable {
    let name: String
    let fullName: String
    let admin: Bool
    var id: String { name }

    static func all() -> [UserAccount] {
        let admins = Shell.run("/usr/bin/dscl", ".", "-read", "/Groups/admin", "GroupMembership").split(whereSeparator: \.isWhitespace)
        // Each line is an account name and its user ID; regular accounts start at 501.
        return Shell.run("/usr/bin/dscl", ".", "-list", "/Users", "UniqueID").split(separator: "\n").compactMap { line in
            let fields = line.split(separator: " ")
            guard fields.count == 2, let id = Int(fields[1]), id > 500, !fields[0].hasPrefix("_") else { return nil }
            let name = String(fields[0])
            let fullName = Shell.run("/usr/bin/id", "-F", name).trimmingCharacters(in: .whitespacesAndNewlines)
            return UserAccount(name: name, fullName: fullName.isEmpty ? name : fullName, admin: admins.contains(fields[0]))
        }
    }
}

struct LoginSettings: Equatable {
    static let domain = "/Library/Preferences/com.apple.loginwindow"

    var guest = false
    var showNameField = false
    var automaticLogin: String?

    static func current() -> LoginSettings {
        let preferences = NSDictionary(contentsOfFile: domain + ".plist")
        return LoginSettings(
            guest: preferences?["GuestEnabled"] as? Bool ?? false,
            showNameField: preferences?["SHOWFULLNAME"] as? Bool ?? false,
            automaticLogin: preferences?["autoLoginUser"] as? String
        )
    }
}
