import AppKit
import SwiftUI

extension Pane {
    static let finder = Pane(
        id: "finder", title: "Finder", symbol: "face.smiling", color: .blue,
        appIcon: "/System/Library/CoreServices/Finder.app", category: .personal,
        searchTerms: [
            "New Finder windows", "Desktop icons", "Hard disks", "Filename extensions", "Hidden files",
            "Status bar", "Path bar", "Search scope", "View style", "Column view", "Spring-loading",
            ".DS_Store", "Library folder",
        ],
        content: { AnyView(FinderPane()) }
    )
}

struct FinderPane: View {
    // Bumped after each write so the form re-reads the preferences.
    @State private var refresh = 0
    // Finder only reads its settings at launch.
    @State private var needsRelaunch = false

    private let finder = "com.apple.finder"
    private let services = "com.apple.desktopservices"
    private static let library = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library")
    private static let targets = [("Computer", "PfCm"), ("Home", "PfHm"), ("Desktop", "PfDe"), ("Documents", "PfDo")]

    var body: some View {
        let _ = refresh
        Form {
            Section {
                Picker("New Finder windows show", selection: newWindowTarget) {
                    ForEach(Self.targets, id: \.1) { Text($0.0).tag($0.1) }
                    if let other = otherTarget { Text(other).tag("PfLo") }
                    Divider()
                    Text("Other…").tag("choose")
                }
                Picker("Default view", selection: flag("FXPreferredViewStyle", "icnv")) {
                    Text("Icons").tag("icnv")
                    Text("List").tag("Nlsv")
                    Text("Columns").tag("clmv")
                    Text("Gallery").tag("glyv")
                }
                Picker("When performing a search", selection: flag("FXDefaultSearchScope", "SCev")) {
                    Text("Search This Mac").tag("SCev")
                    Text("Search the current folder").tag("SCcf")
                    Text("Use the previous search scope").tag("SCsp")
                }
            }
            Section("Show on the desktop") {
                Toggle("Hard disks", isOn: flag("ShowHardDrivesOnDesktop", false))
                Toggle("External disks", isOn: flag("ShowExternalHardDrivesOnDesktop", true))
                Toggle("CDs, DVDs, and iPods", isOn: flag("ShowRemovableMediaOnDesktop", true))
                Toggle("Connected servers", isOn: flag("ShowMountedServersOnDesktop", false))
            }
            Section("Windows") {
                Toggle("Show status bar", isOn: flag("ShowStatusBar", false))
                Toggle("Show path bar", isOn: flag("ShowPathbar", false))
                Toggle("Show full path in window title", isOn: flag("_FXShowPosixPathInTitle", false))
            }
            Section("Files") {
                Toggle("Show all filename extensions", isOn: flag("AppleShowAllExtensions", false, Defaults.global))
                Toggle("Show warning before changing an extension", isOn: flag("FXEnableExtensionChangeWarning", true))
                Toggle("Show hidden files", isOn: flag("AppleShowAllFiles", false))
                Toggle("Show the Library folder in the home folder", isOn: showLibrary)
                Toggle("Create .DS_Store files on network volumes", isOn: flag("DSDontWriteNetworkStores", false, services).inverted)
                Toggle("Create .DS_Store files on USB volumes", isOn: flag("DSDontWriteUSBStores", false, services).inverted)
            }
            Section("Spring-loading") {
                Toggle("Spring-loaded folders and windows", isOn: flag("com.apple.springing.enabled", true, Defaults.global))
                Slider(value: flag("com.apple.springing.delay", 0.5, Defaults.global), in: 0...1) {
                    Text("Delay")
                } minimumValueLabel: {
                    Text("Short")
                } maximumValueLabel: {
                    Text("Long")
                }
            }
            Section {
                HStack {
                    Text("Changes take effect when Finder relaunches.").foregroundStyle(.secondary)
                    Spacer()
                    Button("Relaunch Finder") {
                        Shell.run("/usr/bin/killall", "Finder")
                        needsRelaunch = false
                    }
                    .disabled(!needsRelaunch)
                }
            }
        }
        .formStyle(.grouped)
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in refresh += 1 }
    }

    private func flag<T>(_ key: String, _ fallback: T, _ domain: String = "com.apple.finder") -> Binding<T> {
        Defaults.binding(key, domain, default: fallback) {
            needsRelaunch = true
            refresh += 1
        }
    }

    // Name of a custom new-window folder, if one is set.
    private var otherTarget: String? {
        guard Defaults.value("NewWindowTarget", finder, default: "PfHm") == "PfLo",
              let url = URL(string: Defaults.value("NewWindowTargetPath", finder, default: "")) else { return nil }
        return url.lastPathComponent
    }

    private var newWindowTarget: Binding<String> {
        Binding(
            get: { Defaults.value("NewWindowTarget", finder, default: "PfHm") },
            set: { setTarget($0) }
        )
    }

    private func setTarget(_ target: String) {
        let home = FileManager.default.homeDirectoryForCurrentUser
        var folder: URL?
        switch target {
        case "PfHm": folder = home
        case "PfDe": folder = home.appendingPathComponent("Desktop")
        case "PfDo": folder = home.appendingPathComponent("Documents")
        case "choose":
            let panel = NSOpenPanel()
            panel.canChooseDirectories = true
            panel.canChooseFiles = false
            guard panel.runModal() == .OK, let url = panel.url else { return }
            folder = url
        default: break
        }
        Defaults.set(target == "choose" ? "PfLo" : target, "NewWindowTarget", finder)
        Defaults.set(folder.map { $0.absoluteString }, "NewWindowTargetPath", finder)
        needsRelaunch = true
        refresh += 1
    }

    private var showLibrary: Binding<Bool> {
        Binding(
            get: { (try? Self.library.resourceValues(forKeys: [.isHiddenKey]).isHidden) != true },
            set: {
                Shell.run("/usr/bin/chflags", $0 ? "nohidden" : "hidden", Self.library.path)
                refresh += 1
            }
        )
    }
}
