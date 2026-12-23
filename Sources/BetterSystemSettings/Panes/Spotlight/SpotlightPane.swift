import SwiftUI

extension Pane {
    static let spotlight = Pane(
        id: "spotlight", title: "Spotlight", symbol: "magnifyingglass", color: .blue, category: .personal,
        searchTerms: ["Search", "Indexing", "Rebuild index", "mdutil"],
        content: { AnyView(SpotlightPane()) }
    )
}

struct SpotlightPane: View {
    // Whether each volume is indexed, as `mdutil` reports it.
    @ViewState private var saved: [String: Bool] = [:]
    @ViewState private var edits: [String: Bool] = [:]

    var body: some View {
        Form {
            Section {
                ForEach(saved.keys.sorted(), id: \.self) { volume in
                    Toggle(volume == "/" ? tr("Startup disk") : volume, isOn: Binding(
                        get: { edits[volume] ?? saved[volume] ?? false },
                        set: { edits[volume] = $0 == saved[volume] ? nil : $0 }
                    ))
                }
            } header: {
                Text("Index These Volumes")
            } footer: {
                Text("Search categories aren't implemented yet.")
            }
            Section {
                HStack {
                    Button("Rebuild Index…") {
                        Shell.runAsRoot("/usr/bin/mdutil -E /")
                        load()
                    }
                    Spacer()
                    Button("Revert") { edits = [:] }.disabled(edits.isEmpty)
                    Button("Apply…", action: apply).disabled(edits.isEmpty)
                }
            }
        }
        .formStyle(.grouped)
        .onAppear(perform: load)
    }

    // Output alternates "/path:" lines with an indented "Indexing enabled." or "Indexing disabled." line.
    private func load() {
        var volumes: [String: Bool] = [:]
        var volume: String?
        for line in Shell.run("/usr/bin/mdutil", "-a", "-s").split(separator: "\n") {
            if line.hasPrefix("/"), line.hasSuffix(":") {
                volume = String(line.dropLast())
            } else if let path = volume, line.contains("Indexing"), !path.hasPrefix("/System/Volumes/") {
                volumes[path] = line.contains("enabled")
                volume = nil
            }
        }
        saved = volumes
        edits = [:]
    }

    private func apply() {
        let commands = edits.map { "/usr/bin/mdutil -i \($0.value ? "on" : "off") \(Shell.quote($0.key))" }
        Shell.runAsRoot(commands.joined(separator: "; "))
        load()
    }
}
