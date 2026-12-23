import SwiftUI

extension Pane {
    static let timeMachine = Pane(
        id: "time-machine", title: "Time Machine", symbol: "clock.arrow.circlepath", color: .teal, category: .system,
        searchTerms: ["Backup", "Back up now", "Backup disk", "Back up automatically"],
        content: { AnyView(TimeMachinePane()) }
    )
}

struct TimeMachinePane: View {
    @ViewState private var automatic = false
    @ViewState private var running = false
    @ViewState private var destinations: [(name: String, detail: String)] = []
    private let timer = Timer.publish(every: 3, on: .main, in: .common).autoconnect()

    var body: some View {
        Form {
            Section {
                Toggle("Back up automatically", isOn: Binding(
                    get: { automatic },
                    set: {
                        Shell.runAsRoot("/usr/bin/tmutil \($0 ? "enable" : "disable")")
                        load()
                    }
                ))
                LabeledContent("Status", value: running ? tr("Backing up…") : tr("Idle"))
                Button(running ? tr("Stop Backup") : tr("Back Up Now")) {
                    Shell.run("/usr/bin/tmutil", running ? "stopbackup" : "startbackup")
                    load()
                }
                .disabled(destinations.isEmpty)
            }
            Section {
                if destinations.isEmpty {
                    Text("No backup disk is set up.").foregroundStyle(.secondary)
                }
                ForEach(destinations, id: \.name) { LabeledContent($0.name, value: $0.detail) }
            } header: {
                Text("Backup Disks")
            } footer: {
                Text("Choosing a backup disk and browsing backups aren't implemented yet.")
            }
        }
        .formStyle(.grouped)
        .onAppear(perform: load)
        .onReceive(timer) { _ in load() }
    }

    private func load() {
        let preferences = NSDictionary(contentsOfFile: "/Library/Preferences/com.apple.TimeMachine.plist")
        automatic = preferences?["AutoBackup"] as? Bool ?? false
        running = Shell.run("/usr/bin/tmutil", "status").contains("Running = 1")
        // Each disk is a block of "Key : Value" lines starting with its name.
        var disks: [(name: String, detail: String)] = []
        for line in Shell.run("/usr/bin/tmutil", "destinationinfo").split(separator: "\n") {
            let parts = line.split(separator: ":", maxSplits: 1).map { $0.trimmingCharacters(in: .whitespaces) }
            guard parts.count == 2 else { continue }
            if parts[0] == "Name" {
                disks.append((parts[1], ""))
            } else if ["Kind", "Mount Point", "URL"].contains(parts[0]), !disks.isEmpty {
                disks[disks.count - 1].detail += (disks[disks.count - 1].detail.isEmpty ? "" : " · ") + parts[1]
            }
        }
        destinations = disks
    }
}
