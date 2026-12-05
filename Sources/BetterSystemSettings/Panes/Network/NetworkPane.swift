import SwiftUI

extension Pane {
    static let network = Pane(
        id: "network", title: "Network", symbol: "network", color: .blue, category: .internet,
        searchTerms: [
            "Wi-Fi", "Ethernet", "IP address", "DHCP", "Subnet mask", "Router", "DNS servers",
            "Search domains", "MAC address",
        ],
        content: { AnyView(NetworkPane()) }
    )
}

struct NetworkPane: View {
    @State private var services: [NetworkService] = []
    @State private var selected = ""
    @State private var settings = NetworkSettings()
    @State private var saved = NetworkSettings()
    @State private var message = ""

    private var service: NetworkService? { services.first { $0.name == selected } }

    var body: some View {
        Form {
            Section {
                Picker("Service", selection: $selected) {
                    ForEach(services) { Text($0.name).tag($0.name) }
                }
                if let service {
                    LabeledContent("Status") {
                        HStack(spacing: 6) {
                            Circle().fill(saved.connected ? Color.green : Color.red).frame(width: 9, height: 9)
                            Text(saved.connected ? "Connected" : "Not connected")
                        }
                    }
                    LabeledContent("Interface", value: "\(service.port) (\(service.device))")
                    LabeledContent("MAC address", value: saved.macAddress)
                    if settings.wifiOn != nil {
                        Toggle("Wi-Fi", isOn: Binding(get: { settings.wifiOn ?? false }, set: { settings.wifiOn = $0 }))
                    }
                }
            }
            Section("IPv4") {
                Picker("Configure IPv4", selection: $settings.manual) {
                    Text("Using DHCP").tag(false)
                    Text("Manually").tag(true)
                }
                Group {
                    TextField("IP address", text: $settings.address)
                    TextField("Subnet mask", text: $settings.mask)
                    TextField("Router", text: $settings.router)
                }
                .disabled(!settings.manual)
            }
            Section {
                TextField("DNS servers", text: $settings.dns, prompt: Text("Automatic"))
                TextField("Search domains", text: $settings.search, prompt: Text("None"))
            } header: {
                Text("DNS")
            } footer: {
                Text("Separate entries with commas. Leave DNS servers empty to use the ones your network provides.")
            }
            Section {
                HStack {
                    Text(message).foregroundStyle(.red)
                    Spacer()
                    Button("Revert") { settings = saved }
                    Button("Apply", action: apply)
                }
                .disabled(settings == saved)
            }
        }
        .formStyle(.grouped)
        .onAppear {
            services = Network.services()
            if service == nil { selected = services.first?.name ?? "" }
            load()
        }
        .onChange(of: selected) { load() }
    }

    private func load() {
        message = ""
        saved = service.map(NetworkSettings.current) ?? NetworkSettings()
        settings = saved
    }

    private func apply() {
        guard let service else { return }
        let ipv4 = [settings.address, settings.mask, settings.router]
        let dns = settings.dns.commaSeparated
        let search = settings.search.commaSeparated
        guard (dns + search).allSatisfy(\.isHostLike), !settings.manual || ipv4.allSatisfy(\.isHostLike) else {
            message = "Addresses can only contain letters, numbers, dots, colons, and hyphens."
            return
        }
        if settings.manual, settings.manual != saved.manual || ipv4 != [saved.address, saved.mask, saved.router] {
            Network.set("-setmanual", service.name, ipv4)
        } else if !settings.manual, saved.manual {
            Network.set("-setdhcp", service.name, [])
        }
        if settings.dns != saved.dns { Network.set("-setdnsservers", service.name, dns.isEmpty ? ["empty"] : dns) }
        if settings.search != saved.search { Network.set("-setsearchdomains", service.name, search.isEmpty ? ["empty"] : search) }
        if let wifiOn = settings.wifiOn, wifiOn != saved.wifiOn {
            Network.set("-setairportpower", service.device, [wifiOn ? "on" : "off"])
        }
        load()
    }
}

struct NetworkService: Identifiable {
    let name: String
    let port: String
    let device: String
    var id: String { name }
}

struct NetworkSettings: Equatable {
    var connected = false
    var macAddress = ""
    var manual = false
    var address = ""
    var mask = ""
    var router = ""
    var dns = ""
    var search = ""
    // nil for services that aren't Wi-Fi.
    var wifiOn: Bool?

    static func current(_ service: NetworkService) -> NetworkSettings {
        var settings = NetworkSettings()
        let info = Network.run("-getinfo", service.name)
        settings.manual = info.hasPrefix("Manual")
        for line in info.split(separator: "\n") {
            let parts = line.split(separator: ":", maxSplits: 1).map { $0.trimmingCharacters(in: .whitespaces) }
            guard parts.count == 2 else { continue }
            switch parts[0] {
            case "IP address": settings.address = parts[1]
            case "Subnet mask": settings.mask = parts[1]
            case "Router": settings.router = parts[1]
            case "Ethernet Address", "Wi-Fi ID": settings.macAddress = parts[1]
            default: break
            }
        }
        settings.dns = Network.list("-getdnsservers", service.name)
        settings.search = Network.list("-getsearchdomains", service.name)
        settings.connected = Shell.run("/sbin/ifconfig", service.device).contains("status: active")
        if service.port == "Wi-Fi" {
            settings.wifiOn = Network.run("-getairportpower", service.device).contains(": On")
        }
        return settings
    }
}

// Thin wrapper over the `networksetup` tool.
enum Network {
    static func run(_ arguments: String...) -> String {
        Shell.execute("/usr/sbin/networksetup", arguments).output
    }

    static func set(_ flag: String, _ target: String, _ values: [String]) {
        _ = Shell.execute("/usr/sbin/networksetup", [flag, target] + values)
    }

    // Each service is "(1) Name" followed by "(Hardware Port: Port, Device: en0)".
    static func services() -> [NetworkService] {
        var services: [NetworkService] = []
        var name: String?
        for line in run("-listnetworkserviceorder").split(separator: "\n") {
            if line.hasPrefix("(Hardware Port: "), let service = name {
                let fields = line.dropFirst(16).dropLast().components(separatedBy: ", Device: ")
                if fields.count == 2, !fields[1].isEmpty {
                    services.append(NetworkService(name: service, port: fields[0], device: fields[1]))
                }
                name = nil
            } else if line.hasPrefix("("), let end = line.firstIndex(of: ")") {
                name = line[line.index(after: end)...].trimmingCharacters(in: .whitespaces)
            }
        }
        return services
    }

    // The tool prints a sentence instead of a list when nothing is set.
    static func list(_ flag: String, _ service: String) -> String {
        let output = run(flag, service)
        return output.hasPrefix("There aren't") ? "" : output.split(separator: "\n").joined(separator: ", ")
    }
}
