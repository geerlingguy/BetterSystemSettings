import CoreWLAN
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
    @ViewState private var services: [NetworkService] = []
    @ViewState private var selected = ""
    @ViewState private var settings = NetworkSettings()
    @ViewState private var saved = NetworkSettings()
    @ViewState private var message = ""
    @ViewState private var ordering = false
    @ViewState private var deleting = false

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
                            Button(String(format: service.enabled ? tr("Make “%@” Inactive") : tr("Make “%@” Active"), service.name)) {
                                Network.set("-setnetworkserviceenabled", service.name, [service.enabled ? "off" : "on"])
                                reload()
                            }
                        }
                        Button("Set Service Order…") { ordering = true }
                        if service != nil {
                            Divider()
                            Button("Delete Service…", role: .destructive) { deleting = true }
                        }
                    } label: {
                        Image(systemName: "ellipsis.circle")
                    }
                    .menuStyle(.borderlessButton)
                    .fixedSize()
                    .accessibilityLabel("Service actions")
                    Spacer()
                    if service?.enabled != true { Text(message).foregroundStyle(.red) }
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
        // Picks up changes made elsewhere, such as in System Settings, without disturbing unsaved edits.
        .task {
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(2))
                let latest = await Task.detached { Network.services() }.value
                if latest != services {
                    services = latest
                    if service == nil { selected = latest.first?.name ?? "" }
                }
            }
        }
        .confirmationDialog("Delete “\(selected)”?", isPresented: $deleting) {
            Button("Delete", role: .destructive) {
                let result = Shell.execute("/usr/sbin/networksetup", ["-removenetworkservice", selected])
                reload()
                if result.status != 0 { message = result.output.trimmingCharacters(in: .whitespacesAndNewlines) }
            }
        } message: {
            Text("This removes the service and its settings. You can add it again in System Settings.")
        }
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
        Section("Hardware") {
            LabeledContent("MAC address", value: saved.macAddress)
            LabeledContent("Link speed", value: saved.speed)
            if settings.wifiOn == nil {
                LabeledContent("Duplex", value: saved.duplex)
            }
            LabeledContent("MTU", value: saved.mtu)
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
        let setsIPv4 = settings.manual && (!saved.manual || ipv4 != [saved.address, saved.mask, saved.router])
        // Checks the addresses only when they changed, so a network without a router can still get new DNS servers.
        guard (dns + search).allSatisfy(\.isHostLike), !setsIPv4 || ipv4.allSatisfy(\.isHostLike) else {
            message = tr("Addresses can only contain letters, numbers, dots, colons, and hyphens.")
            return
        }
        if setsIPv4 {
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
    @ViewState var names: [String]
    let onSave: ([String]) -> Void
    @ViewState private var selected: String?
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

struct NetworkService: Identifiable, Equatable {
    let name: String
    let port: String
    let device: String
    let enabled: Bool
    let connected: Bool
    var id: String { name }

    var status: String { !enabled ? tr("Inactive") : connected ? tr("Connected") : tr("Not connected") }
    var statusColor: Color { !enabled ? .gray : connected ? .green : .red }
}

struct NetworkSettings: Equatable {
    var macAddress = ""
    var speed = tr("Unknown")
    var duplex = tr("Unknown")
    var mtu = tr("Unknown")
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
            // networksetup prints "(null)" for a value that isn't set, such as the router on a network without one.
            guard parts.count == 2, parts[1] != "(null)" else { continue }
            switch parts[0] {
            case "IP address": settings.address = parts[1]
            case "Subnet mask": settings.mask = parts[1]
            case "Router": settings.router = parts[1]
            case "Ethernet Address", "Wi-Fi ID": settings.macAddress = parts[1]
            default: break
            }
        }
        // Prints "Active: 1000baseT <full-duplex>", or "Active: none" with no link.
        if let media = Network.run("-getMedia", service.device).split(separator: "\n").first(where: { $0.hasPrefix("Active:") }) {
            let words = media.dropFirst(7).split(separator: " ")
            if let type = words.first, type != "none" { settings.speed = Network.speed(String(type)) }
            if media.contains("full-duplex") { settings.duplex = tr("Full") }
            if media.contains("half-duplex") { settings.duplex = tr("Half") }
        }
        // Prints "Active MTU: 1500 (Current Setting: 1500)".
        let mtu = Network.run("-getMTU", service.device).split(separator: " ")
        if mtu.count >= 3, mtu[0] == "Active", Int(mtu[2]) != nil { settings.mtu = String(mtu[2]) }
        settings.dns = Network.list("-getdnsservers", service.name)
        settings.search = Network.list("-getsearchdomains", service.name)
        if service.port == "Wi-Fi" {
            settings.wifiOn = Network.run("-getairportpower", service.device).contains(": On")
            // Wi-Fi has no fixed media type, so its speed is the current transmit rate.
            let rate = CWWiFiClient.shared().interface(withName: service.device)?.transmitRate() ?? 0
            settings.speed = rate > 0 ? "\(Int(rate)) Mbit/s" : tr("Unknown")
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

    // Turns a media type like "1000baseT" or "10Gbase-T" into a speed, keeping the type alongside.
    static func speed(_ media: String) -> String {
        let digits = media.prefix { $0.isNumber }
        guard var megabits = Double(digits) else { return media == "autoselect" ? tr("Automatic") : media }
        if media.dropFirst(digits.count).hasPrefix("G") { megabits *= 1000 }
        let speed = megabits >= 1000 ? "\(megabits / 1000) Gbit/s" : "\(Int(megabits)) Mbit/s"
        return "\(speed.replacingOccurrences(of: ".0 ", with: " ")) (\(media))"
    }

    // The tool prints a sentence instead of a list when nothing is set.
    static func list(_ flag: String, _ service: String) -> String {
        let output = run(flag, service)
        return output.hasPrefix("There aren't") ? "" : output.split(separator: "\n").joined(separator: ", ")
    }
}
