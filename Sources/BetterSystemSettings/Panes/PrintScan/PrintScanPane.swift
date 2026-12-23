import AppKit
import SwiftUI

extension Pane {
    static let printers = Pane(
        id: "printers", title: "Print & Scan", symbol: "printer.fill", color: .brown, category: .hardware,
        searchTerms: ["Printers", "Default printer", "Add printer", "Print queue", "Pause printing", "Quit printer app"],
        content: { AnyView(PrintScanPane()) }
    )
}

struct PrintScanPane: View {
    @ViewState private var printers: [Printer] = []
    @ViewState private var defaultPrinter = ""

    var body: some View {
        Form {
            Section("Printers") {
                if printers.isEmpty {
                    Text("No printers are set up.").foregroundStyle(.secondary)
                }
                ForEach(printers) { printer in
                    LabeledContent {
                        Menu("Options") {
                            Button("Make Default") { run("/usr/sbin/lpadmin", "-d", printer.name) }
                                .disabled(printer.name == defaultPrinter)
                            Button(printer.paused ? tr("Resume Printing") : tr("Pause Printing")) {
                                run(printer.paused ? "/usr/sbin/cupsenable" : "/usr/sbin/cupsdisable", printer.name)
                            }
                            Button("Cancel All Jobs") { run("/usr/bin/cancel", "-a", printer.name) }
                            Divider()
                            Button("Remove Printer", role: .destructive) { run("/usr/sbin/lpadmin", "-x", printer.name) }
                        }
                        .fixedSize()
                    } label: {
                        Text(printer.name.replacingOccurrences(of: "_", with: " "))
                        Text([printer.name == defaultPrinter ? tr("Default") : nil, printer.status, printer.address]
                            .compactMap { $0 }.joined(separator: " · "))
                    }
                }
            }
            Section {
                Toggle("Quit the printer application when its jobs finish", isOn: Defaults.binding(
                    "Quit When Finished", "com.apple.print.PrintingPrefs", default: false
                ) { load() })
            }
            Section {
                Button("Add Printer…") {
                    NSWorkspace.shared.open(URL(fileURLWithPath: "/System/Library/CoreServices/AddPrinter.app"))
                }
            }
        }
        .formStyle(.grouped)
        .onAppear(perform: load)
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in load() }
    }

    private func run(_ path: String, _ arguments: String...) {
        _ = Shell.execute(path, arguments)
        load()
    }

    private func load() {
        printers = Printer.all()
        // Prints "system default destination: NAME".
        defaultPrinter = Shell.run("/usr/bin/lpstat", "-d").split(separator: ":").dropFirst().first?
            .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
    }
}

struct Printer: Identifiable {
    let name: String
    let status: String
    let paused: Bool
    var address = ""
    var id: String { name }

    static func all() -> [Printer] {
        // Lines look like "printer NAME is idle.  enabled since ..." or "printer NAME disabled since ...".
        var printers = Shell.run("/usr/bin/lpstat", "-p").split(separator: "\n").compactMap { line -> Printer? in
            let words = line.split(separator: " ")
            guard words.count >= 3, words[0] == "printer" else { return nil }
            let paused = words[2] == "disabled"
            let status = paused ? tr("Paused") : line.contains("now printing") ? tr("Printing") : tr("Idle")
            return Printer(name: String(words[1]), status: status, paused: paused)
        }
        // Lines look like "device for NAME: URI".
        for line in Shell.run("/usr/bin/lpstat", "-v").split(separator: "\n") where line.hasPrefix("device for ") {
            let parts = line.dropFirst(11).split(separator: ":", maxSplits: 1)
            if parts.count == 2, let index = printers.firstIndex(where: { $0.name == parts[0] }) {
                printers[index].address = parts[1].trimmingCharacters(in: .whitespaces)
            }
        }
        return printers
    }
}
