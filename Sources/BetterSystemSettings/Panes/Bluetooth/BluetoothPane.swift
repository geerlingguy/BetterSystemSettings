import SwiftUI

extension Pane {
    static let bluetooth = Pane(
        id: "bluetooth", title: "Bluetooth", symbol: "dot.radiowaves.left.and.right", color: .indigo, category: .internet,
        searchTerms: ["Bluetooth devices", "Wireless", "Headphones", "Paired devices"],
        content: { AnyView(BluetoothPane()) }
    )
}

struct BluetoothPane: View {
    @State private var report: Bluetooth.Report?

    var body: some View {
        Form {
            Section {
                LabeledContent("Bluetooth", value: report.map { $0.isOn ? "On" : "Off" } ?? "…")
            }
            Section {
                if report?.devices.isEmpty == true {
                    Text("No paired devices.").foregroundStyle(.secondary)
                }
                ForEach(report?.devices ?? []) { device in
                    LabeledContent {
                        Text(device.connected ? "Connected" : "Not connected")
                    } label: {
                        Text(device.name)
                        Text(device.detail)
                    }
                }
            } header: {
                Text("Devices")
            } footer: {
                Text("Turning Bluetooth on or off, pairing, and connecting devices aren't implemented yet.")
            }
        }
        .formStyle(.grouped)
        .task {
            report = await Task.detached { Bluetooth.report() }.value
        }
    }
}

// Read-only Bluetooth state from `system_profiler`.
enum Bluetooth {
    struct Report {
        let isOn: Bool
        let devices: [Device]
    }

    struct Device: Identifiable {
        let name: String
        let detail: String
        let connected: Bool
        var id: String { name + detail }
    }

    // Devices are grouped under connected and not-connected keys, each a list of one-entry dictionaries.
    static func report() -> Report {
        let output = Shell.run("/usr/sbin/system_profiler", "SPBluetoothDataType", "-json")
        let json = try? JSONSerialization.jsonObject(with: Data(output.utf8)) as? [String: Any]
        let section = (json?["SPBluetoothDataType"] as? [[String: Any]])?.first ?? [:]
        let controller = section["controller_properties"] as? [String: Any]
        var devices: [Device] = []
        for (key, connected) in [("device_connected", true), ("device_not_connected", false)] {
            for entry in section[key] as? [[String: Any]] ?? [] {
                for (name, value) in entry {
                    let info = value as? [String: Any] ?? [:]
                    let detail = [info["device_minorType"], info["device_batteryLevelMain"].map { "Battery \($0)" }]
                        .compactMap { $0 as? String }.joined(separator: " · ")
                    devices.append(Device(name: name, detail: detail, connected: connected))
                }
            }
        }
        return Report(isOn: controller?["controller_state"] as? String == "attrib_on", devices: devices)
    }
}
