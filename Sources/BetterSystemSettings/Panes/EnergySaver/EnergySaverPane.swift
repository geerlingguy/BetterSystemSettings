import SwiftUI

extension Pane {
    static let energy = Pane(
        id: "energy", title: "Energy Saver", symbol: "bolt.fill", color: .green, category: .hardware,
        searchTerms: [
            "Sleep", "Display sleep", "Battery", "Power adapter", "Wake for network access",
            "Power Nap", "Low Power Mode", "Power failure",
        ],
        content: { AnyView(EnergySaverPane()) }
    )
}

struct EnergySaverPane: View {
    // Each power source's settings as `pmset` reports them.
    @ViewState private var profiles: [(name: String, settings: [String: Int])] = []
    @ViewState private var selected = ""
    // Unapplied changes, by power source.
    @ViewState private var edits: [String: [String: Int]] = [:]

    private static let flags = ["AC Power": "-c", "Battery Power": "-b", "UPS Power": "-u"]
    private static let titles = ["AC Power": tr("Power Adapter"), "Battery Power": tr("Battery"), "UPS Power": tr("UPS")]
    // Minutes; 0 means never.
    private static let minuteStops: [Double] = [1, 2, 3, 5, 10, 15, 20, 30, 45, 60, 90, 120, 180, 0]

    var body: some View {
        Form {
            if profiles.count > 1 {
                Picker("Power source", selection: $selected) {
                    ForEach(profiles, id: \.name) { Text(Self.titles[$0.name] ?? $0.name).tag($0.name) }
                }
                .pickerStyle(.segmented)
            }
            Section {
                minutes(tr("Turn display off after"), "displaysleep")
                minutes(tr("Put computer to sleep after"), "sleep")
                toggle(tr("Put hard disks to sleep when possible"), "disksleep", on: 10)
                toggle(tr("Wake for network access"), "womp")
                toggle(tr("Start up automatically after a power failure"), "autorestart")
                toggle(tr("Enable Power Nap"), "powernap")
                toggle(tr("Low Power Mode"), "lowpowermode")
            }
            Section {
                HStack {
                    Spacer()
                    Button("Revert") { edits = [:] }
                    Button("Apply…", action: apply)
                }
                .disabled(edits.isEmpty)
            }
        }
        .formStyle(.grouped)
        .onAppear(perform: load)
    }

    // Rows only appear for settings this Mac and power source support.
    private func value(_ key: String) -> Int? {
        edits[selected]?[key] ?? profiles.first { $0.name == selected }?.settings[key]
    }

    private func set(_ key: String, _ value: Int) {
        edits[selected, default: [:]][key] = value
    }

    @ViewBuilder
    private func minutes(_ title: String, _ key: String) -> some View {
        if let value = value(key) {
            StepSlider(
                title: "\(title): \(value == 0 ? tr("Never") : String(format: tr("%lld min"), value))",
                value: Binding(get: { Double(value) }, set: { set(key, Int($0)) }),
                stops: Self.minuteStops, low: String(format: tr("%lld min"), 1), high: tr("Never")
            )
        }
    }

    @ViewBuilder
    private func toggle(_ title: String, _ key: String, on: Int = 1) -> some View {
        if let value = value(key) {
            Toggle(title, isOn: Binding(get: { value != 0 }, set: { set(key, $0 ? on : 0) }))
        }
    }

    private func load() {
        var parsed: [(name: String, settings: [String: Int])] = []
        for line in Shell.run("/usr/bin/pmset", "-g", "custom").split(separator: "\n") {
            if line.hasSuffix(":") {
                parsed.append((String(line.dropLast()), [:]))
            } else if let last = line.split(separator: " ").last, let value = Int(last), !parsed.isEmpty {
                let key = line.split(separator: " ").dropLast().joined(separator: " ")
                parsed[parsed.count - 1].settings[key] = value
            }
        }
        profiles = parsed
        if !parsed.contains(where: { $0.name == selected }) { selected = parsed.first?.name ?? "" }
    }

    private func apply() {
        let commands = edits.compactMap { source, values in
            Self.flags[source].map { flag in
                "/usr/bin/pmset \(flag) " + values.map { "\($0.key) \($0.value)" }.joined(separator: " ")
            }
        }
        if Shell.runAsRoot(commands.joined(separator: "; ")) { edits = [:] }
        load()
    }
}
