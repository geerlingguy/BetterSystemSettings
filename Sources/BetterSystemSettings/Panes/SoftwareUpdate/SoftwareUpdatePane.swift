import SwiftUI

extension Pane {
    static let softwareUpdate = Pane(
        id: "software-update", title: "Software Update", symbol: "arrow.triangle.2.circlepath", color: .gray, category: .system,
        searchTerms: ["macOS version", "Check for updates", "Automatic updates", "App Store updates"],
        content: { AnyView(SoftwareUpdatePane()) }
    )
}

struct SoftwareUpdatePane: View {
    @ViewState private var settings = UpdateSettings()
    @ViewState private var saved = UpdateSettings()
    @ViewState private var checking = false

    var body: some View {
        Form {
            Section {
                LabeledContent("This Mac", value: "macOS " + ProcessInfo.processInfo.operatingSystemVersionString)
                if saved.available.isEmpty {
                    LabeledContent("Updates", value: tr("Your Mac is up to date"))
                }
                ForEach(saved.available, id: \.self) { LabeledContent("Available", value: $0) }
                LabeledContent("Last checked", value: saved.lastChecked?.formatted(date: .abbreviated, time: .shortened) ?? tr("Never"))
                Button(checking ? tr("Checking…") : tr("Check Now"), action: check).disabled(checking)
            } footer: {
                Text("Installing updates isn't implemented yet.")
            }
            Section("Automatic Updates") {
                Toggle("Check for updates", isOn: $settings.check)
                Toggle("Download new updates when available", isOn: $settings.download)
                Toggle("Install macOS updates", isOn: $settings.installSystem)
                Toggle("Install application updates from the App Store", isOn: $settings.installApps)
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
        saved = UpdateSettings.current()
        settings = saved
    }

    private func check() {
        checking = true
        Task {
            _ = await Task.detached { Shell.run("/usr/sbin/softwareupdate", "-l") }.value
            checking = false
            load()
        }
    }

    private func apply() {
        func write(_ domain: String, _ key: String, _ value: Bool) -> String {
            "/usr/bin/defaults write \(domain) \(key) -bool \(value)"
        }
        var commands: [String] = []
        if settings.check != saved.check { commands.append(write(UpdateSettings.domain, "AutomaticCheckEnabled", settings.check)) }
        if settings.download != saved.download { commands.append(write(UpdateSettings.domain, "AutomaticDownload", settings.download)) }
        if settings.installSystem != saved.installSystem {
            commands.append(write(UpdateSettings.domain, "AutomaticallyInstallMacOSUpdates", settings.installSystem))
        }
        if settings.installApps != saved.installApps { commands.append(write(UpdateSettings.storeDomain, "AutoUpdate", settings.installApps)) }
        Shell.runAsRoot(commands.joined(separator: "; "))
        load()
    }
}

struct UpdateSettings: Equatable {
    static let domain = "/Library/Preferences/com.apple.SoftwareUpdate"
    static let storeDomain = "/Library/Preferences/com.apple.commerce"

    var check = true
    var download = false
    var installSystem = false
    var installApps = false
    var available: [String] = []
    var lastChecked: Date?

    static func current() -> UpdateSettings {
        let update = NSDictionary(contentsOfFile: domain + ".plist")
        let store = NSDictionary(contentsOfFile: storeDomain + ".plist")
        let recommended = update?["RecommendedUpdates"] as? [[String: Any]] ?? []
        return UpdateSettings(
            check: update?["AutomaticCheckEnabled"] as? Bool ?? true,
            download: update?["AutomaticDownload"] as? Bool ?? false,
            installSystem: update?["AutomaticallyInstallMacOSUpdates"] as? Bool ?? false,
            installApps: store?["AutoUpdate"] as? Bool ?? false,
            available: recommended.compactMap { $0["Display Name"] as? String },
            lastChecked: update?["LastFullSuccessfulDate"] as? Date
        )
    }
}
