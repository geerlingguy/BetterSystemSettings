import SwiftUI

extension Pane {
    static let sharing = Pane(
        id: "sharing", title: "Sharing", symbol: "folder.fill.badge.person.crop", color: .orange, category: .internet,
        searchTerms: [
            "Computer name", "Hostname", "File sharing", "SMB", "Screen sharing", "VNC", "Remote login", "SSH",
        ],
        content: { AnyView(SharingPane()) }
    )
}

struct SharingPane: View {
    @ViewState private var settings = SharingSettings()
    @ViewState private var saved = SharingSettings()
    @ViewState private var message = ""

    var body: some View {
        Form {
            Section {
                TextField("Computer name", text: $settings.computerName)
                LabeledContent("Local hostname") {
                    HStack(spacing: 2) {
                        TextField("Local hostname", text: $settings.localHostName)
                            .labelsHidden()
                            .multilineTextAlignment(.trailing)
                        Text(".local").foregroundStyle(.secondary)
                    }
                }
            }
            Section("Services") {
                ForEach(SharingSettings.services, id: \.label) { service in
                    Toggle(isOn: Binding(
                        get: { settings.enabled[service.label] ?? false },
                        set: { settings.enabled[service.label] = $0 }
                    )) {
                        Text(tr(service.title))
                        if saved.enabled[service.label] == true {
                            Text(service.address(saved.localHostName)).textSelection(.enabled)
                        }
                    }
                }
            }
            if !saved.sharedFolders.isEmpty {
                Section("Shared Folders") {
                    ForEach(saved.sharedFolders, id: \.path) { folder in
                        LabeledContent(folder.name, value: folder.path)
                    }
                }
            }
            Section {
                HStack {
                    Text(message).foregroundStyle(.red)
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
        saved = SharingSettings.current()
        settings = saved
    }

    private func apply() {
        let hostName = settings.localHostName
        guard !hostName.isEmpty, hostName.isHostLike, !hostName.contains("."), !hostName.contains(":") else {
            message = tr("The local hostname can only contain letters, numbers, and hyphens.")
            return
        }
        message = ""
        var commands: [String] = []
        if settings.computerName != saved.computerName {
            commands.append("/usr/sbin/scutil --set ComputerName \(Shell.quote(settings.computerName))")
        }
        if hostName != saved.localHostName {
            commands.append("/usr/sbin/scutil --set LocalHostName \(Shell.quote(hostName))")
        }
        for service in SharingSettings.services where settings.enabled[service.label] != saved.enabled[service.label] {
            let target = "system/\(service.label)"
            if settings.enabled[service.label] == true {
                commands.append("/bin/launchctl enable \(target); /bin/launchctl bootstrap system \(service.plist)")
            } else {
                commands.append("/bin/launchctl bootout \(target); /bin/launchctl disable \(target)")
            }
        }
        Shell.runAsRoot(commands.joined(separator: "; "))
        load()
    }
}

struct SharingSettings: Equatable {
    struct Service {
        let title: String
        // The launchd job behind the service, and the file that defines it.
        let label: String
        let plist: String
        let address: (String) -> String
    }

    static let services = [
        Service(
            title: "File Sharing", label: "com.apple.smbd",
            plist: "/System/Library/LaunchDaemons/com.apple.smbd.plist",
            address: { "smb://\($0).local" }
        ),
        Service(
            title: "Screen Sharing", label: "com.apple.screensharing",
            plist: "/System/Library/LaunchDaemons/com.apple.screensharing.plist",
            address: { "vnc://\($0).local" }
        ),
        Service(
            title: "Remote Login", label: "com.openssh.sshd",
            plist: "/System/Library/LaunchDaemons/ssh.plist",
            address: { "ssh \(NSUserName())@\($0).local" }
        ),
    ]

    var computerName = ""
    var localHostName = ""
    var enabled: [String: Bool] = [:]
    var sharedFolders: [SharedFolder] = []

    struct SharedFolder: Equatable {
        let name: String
        let path: String
    }

    static func current() -> SharingSettings {
        var settings = SharingSettings()
        settings.computerName = name("ComputerName")
        settings.localHostName = name("LocalHostName")
        for service in services {
            // `launchctl print` succeeds only while the job is loaded.
            settings.enabled[service.label] = Shell.execute("/bin/launchctl", ["print", "system/\(service.label)"]).status == 0
        }
        // `sharing -l` lists each folder as unindented "name:" and "path:" lines.
        var folderName: String?
        for line in Shell.run("/usr/sbin/sharing", "-l").split(separator: "\n") {
            if line.hasPrefix("name:") {
                folderName = line.dropFirst(5).trimmingCharacters(in: .whitespaces)
            } else if line.hasPrefix("path:"), let name = folderName {
                settings.sharedFolders.append(SharedFolder(name: name, path: line.dropFirst(5).trimmingCharacters(in: .whitespaces)))
                folderName = nil
            }
        }
        return settings
    }

    private static func name(_ key: String) -> String {
        Shell.run("/usr/sbin/scutil", "--get", key).trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
