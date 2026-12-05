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
    @State private var ordering = false

    private var service: NetworkService? { services.first { $0.name == selected } }

    private static let rowHeight: CGFloat = 30

    var body: some View {
        Form {
            Section {
                // Shows three to five services, in the order macOS tries them, and scrolls for more.
                ScrollView {
                    VStack(spacing: 0) {
                        ForEach(services) { row($0) }
                    }
                }
                .frame(height: CGFloat(min(max(services.count, 3), 5)) * Self.rowHeight)
                HStack {
                    Menu {
                        if let service {
                            Button(service.enabled ? "Make “\(service.name)” Inactive" : "Make “\(service.name)” Active") {
                                Network.set("-setnetworkserviceenabled", service.name, [service.enabled ? "off" : "on"])
                                reload()
                            }
                        }
                        Button("Set Service Order…") { ordering = true }
                    } label: {
                        Image(systemName: "ellipsis.circle")
                    }
                    .menuStyle(.borderlessButton)
                    .fixedSize()
                    .accessibilityLabel("Service actions")
                    Spacer()
                }
            }
            if let service, service.enabled {
                details(service)
            } else if service != nil {
                Section {
                    Text("This service is inactive.").foregroundStyle(.secondary)
                }
            }
        }
        .formStyle(.grouped)
        .onAppear(perform: reload)
        .onChange(of: selected) { load() }
        .sheet(isPresented: $ordering) {
            ServiceOrderSheet(names: services.map(\.name)) { names in
                Network.set("-ordernetworkservices", names[0], Array(names.dropFirst()))
                reload()
            }
        }
    }

    private func row(_ service: NetworkService) -> some View {
        Button {
            selected = service.name
        } label: {
            HStack(spacing: 8) {
                Circle().fill(service.statusColor).frame(width: 9, height: 9)
                Text(service.name)
                Spacer()
                Text(service.status).foregroundStyle(.secondary)
            }
            .padding(.horizontal, 8)
            .frame(height: Self.rowHeight)
            .background(
                service.name == selected ? Color.accentColor.opacity(0.2) : Color.clear,
                in: RoundedRectangle(cornerRadius: 6)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder
    private func details(_ service: NetworkService) -> some View {
        Section(service.name) {
            LabeledContent("Interface", value: "\(service.port) (\(service.device))")
            LabeledContent("MAC address", value: saved.macAddress)
            if settings.wifiOn != nil {
                Toggle("Wi-Fi", isOn: Binding(get: { settings.wifiOn ?? false }, set: { settings.wifiOn = $0 }))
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

    private func reload() {
        services = Network.services()
        if service == nil { selected = services.first?.name ?? "" }
        load()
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
        reload()
    }
}

// Reorders services by dragging or with the arrow buttons.
struct ServiceOrderSheet: View {
    @State var names: [String]
    let onSave: ([String]) -> Void
    @State private var selected: String?
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Service Order").font(.headline)
            Text("macOS uses the first connected service in this list. Drag to reorder, or select a service and use the arrows.")
                .font(.callout)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            List(selection: $selected) {
                ForEach(names, id: \.self) { Text($0) }
                    .onMove { names.move(fromOffsets: $0, toOffset: $1) }
            }
            .frame(height: 180)
            HStack {
                Button("Move Up", systemImage: "chevron.up") { move(-1) }
                    .disabled(index == nil || index == 0)
                Button("Move Down", systemImage: "chevron.down") { move(1) }
                    .disabled(index == nil || index == names.count - 1)
                Spacer()
                Button("Cancel") { dismiss() }
                    .keyboardShortcut(.cancelAction)
                Button("OK") {
                    onSave(names)
                    dismiss()
                }
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding()
        .frame(width: 380)
    }

    private var index: Int? { selected.flatMap(names.firstIndex) }

    private func move(_ offset: Int) {
        guard let index else { return }
        names.swapAt(index, index + offset)
    }
}

struct NetworkService: Identifiable {
    let name: String
    let port: String
    let device: String
    let enabled: Bool
    let connected: Bool
    var id: String { name }

    var status: String { !enabled ? "Inactive" : connected ? "Connected" : "Not connected" }
    var statusColor: Color { !enabled ? .gray : connected ? .green : .red }
}

struct NetworkSettings: Equatable {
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

    // Each service is "(1) Name", or "(*) Name" when disabled, followed by "(Hardware Port: Port, Device: en0)".
    static func services() -> [NetworkService] {
        var services: [NetworkService] = []
        var pending: (name: String, enabled: Bool)?
        for line in run("-listnetworkserviceorder").split(separator: "\n") {
            if line.hasPrefix("(Hardware Port: "), let service = pending {
                let fields = line.dropFirst(16).dropLast().components(separatedBy: ", Device: ")
                if fields.count == 2, !fields[1].isEmpty {
                    let connected = service.enabled && Shell.run("/sbin/ifconfig", fields[1]).contains("status: active")
                    services.append(NetworkService(
                        name: service.name, port: fields[0], device: fields[1], enabled: service.enabled, connected: connected
                    ))
                }
                pending = nil
            } else if line.hasPrefix("("), let end = line.firstIndex(of: ")") {
                pending = (line[line.index(after: end)...].trimmingCharacters(in: .whitespaces), !line.hasPrefix("(*)"))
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
