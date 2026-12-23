import AppKit
import SwiftUI

extension Pane {
    static let dateTime = Pane(
        id: "date-time", title: "Date & Time", symbol: "clock.fill", color: .orange, category: .system,
        searchTerms: [
            "Time zone", "Time server", "NTP", "24-hour clock", "Menu bar clock", "Show seconds",
            "Set date and time automatically", "Clock offset",
        ],
        content: { AnyView(DateTimePane()) }
    )
}

struct DateTimePane: View {
    // Bumped after each write so the form re-reads the preferences.
    @ViewState private var refresh = 0
    @ViewState private var settings = TimeSettings()
    @ViewState private var saved = TimeSettings()
    @ViewState private var message = ""
    @ViewState private var checks: [ClockCheck] = []
    @ViewState private var checking = false

    private let clock = "com.apple.menuextra.clock"

    var body: some View {
        let _ = refresh
        Form {
            Section("Menu Bar Clock") {
                Toggle("Use a 24-hour clock", isOn: pref("AppleICUForce24HourTime", Defaults.global, false))
                Picker("Show date", selection: pref("ShowDate", clock, 0)) {
                    Text("When space allows").tag(0)
                    Text("Always").tag(1)
                    Text("Never").tag(2)
                }
                Toggle("Show the day of the week", isOn: pref("ShowDayOfWeek", clock, true))
                Toggle("Display the time with seconds", isOn: pref("ShowSeconds", clock, false))
                Toggle("Show AM/PM", isOn: pref("ShowAMPM", clock, true))
                Toggle("Flash the time separators", isOn: pref("FlashDateSeparators", clock, false))
                Picker("Style", selection: pref("IsAnalog", clock, false)) {
                    Text("Digital").tag(false)
                    Text("Analog").tag(true)
                }
            }
            Section {
                Toggle("Set date and time automatically", isOn: $settings.automatic)
                TextField("Time servers", text: $settings.servers, prompt: Text("time.apple.com"))
                Picker("Time zone", selection: $settings.timeZone) {
                    ForEach(TimeSettings.timeZones(including: settings.timeZone), id: \.self) { Text($0).tag($0) }
                }
                HStack {
                    Text(message).foregroundStyle(.red)
                    Spacer()
                    Button("Revert") { settings = saved }
                    Button("Apply…", action: apply)
                }
                .disabled(settings == saved)
            } header: {
                Text("Date & Time")
            } footer: {
                Text("Separate time servers with commas. macOS syncs to the first one; Check Clock compares your clock against all of them.")
            }
            Section("Clock Check") {
                if !checks.isEmpty { ClockCheckChart(checks: checks) }
                Button(checking ? tr("Checking…") : tr("Check Clock"), action: check)
                    .disabled(checking || settings.hosts == nil)
            }
        }
        .formStyle(.grouped)
        .onAppear(perform: load)
    }

    private func pref<T>(_ key: String, _ domain: String, _ fallback: T) -> Binding<T> {
        Defaults.binding(key, domain, default: fallback) { refresh += 1 }
    }

    private func load() {
        saved = TimeSettings.current()
        settings = saved
    }

    private func apply() {
        guard let hosts = settings.hosts else {
            message = tr("Server names can only contain letters, numbers, dots, colons, and hyphens.")
            return
        }
        message = ""
        var commands: [String] = []
        if settings.timeZone != saved.timeZone {
            commands.append("/usr/sbin/systemsetup -settimezone \(Shell.quote(settings.timeZone))")
        }
        if settings.servers != saved.servers, let first = hosts.first {
            commands.append("/usr/sbin/systemsetup -setnetworktimeserver \(Shell.quote(first))")
            // systemsetup keeps one server, so the full list is written afterward.
            commands.append("printf 'server %s\\n' \(hosts.map(Shell.quote).joined(separator: " ")) > /etc/ntp.conf")
        }
        commands.append("/usr/sbin/systemsetup -setusingnetworktime \(settings.automatic ? "on" : "off")")
        Shell.runAsRoot(commands.joined(separator: "; "))
        load()
    }

    // Measures the clock's offset from each server without changing anything.
    private func check() {
        guard let hosts = settings.hosts else { return }
        checks = hosts.map { ClockCheck(host: $0) }
        checking = true
        Task {
            await withTaskGroup(of: (String, ClockCheck.Result).self) { group in
                for host in hosts {
                    group.addTask { (host, TimeSettings.offset(from: host)) }
                }
                for await (host, result) in group {
                    if let index = checks.firstIndex(where: { $0.host == host }) { checks[index].result = result }
                }
            }
            checking = false
        }
    }
}

struct TimeSettings: Equatable {
    var automatic = true
    var servers = ""
    var timeZone = TimeZone.current.identifier

    // Server names from the text field, or nil if any has unexpected characters.
    var hosts: [String]? {
        let names = servers.commaSeparated
        guard !names.isEmpty, names.allSatisfy(\.isHostLike) else { return nil }
        return NSOrderedSet(array: names).array as? [String]
    }

    static func current() -> TimeSettings {
        let config = (try? String(contentsOfFile: "/etc/ntp.conf", encoding: .utf8)) ?? ""
        let servers = config.split(separator: "\n").compactMap { line -> String? in
            let parts = line.split(separator: " ")
            return parts.count >= 2 && parts[0] == "server" ? String(parts[1]) : nil
        }
        return TimeSettings(automatic: isAutomatic, servers: servers.joined(separator: ", "), timeZone: systemTimeZone)
    }

    // Private CoreTime call; the command line tool needs root even to read this.
    private static var isAutomatic: Bool {
        guard let library = dlopen("/System/Library/PrivateFrameworks/CoreTime.framework/CoreTime", RTLD_LAZY),
              let symbol = dlsym(library, "TMIsAutomaticTimeEnabled") else { return true }
        return unsafeBitCast(symbol, to: (@convention(c) () -> Bool).self)()
    }

    // /etc/localtime links to the zone's file, which updates before this process's cached zone does.
    private static var systemTimeZone: String {
        let link = (try? FileManager.default.destinationOfSymbolicLink(atPath: "/etc/localtime")) ?? ""
        return link.range(of: "zoneinfo/").map { String(link[$0.upperBound...]) } ?? TimeZone.current.identifier
    }

    static func timeZones(including current: String) -> [String] {
        let known = TimeZone.knownTimeZoneIdentifiers
        return known.contains(current) ? known : [current] + known
    }

    // A successful `sntp` line looks like "+0.004321 +/- 0.012345 host address".
    static func offset(from host: String) -> ClockCheck.Result {
        for line in Shell.run("/usr/bin/sntp", "-t", "2", host).split(separator: "\n") {
            let parts = line.split(separator: " ")
            if parts.count >= 3, parts[1] == "+/-", let offset = Double(parts[0]), let error = Double(parts[2]) {
                return .offset(milliseconds: offset * 1000, error: error * 1000)
            }
        }
        return .noResponse
    }
}

struct ClockCheck: Identifiable {
    enum Result {
        case pending
        case noResponse
        // How far the server's time is ahead of this Mac's clock.
        case offset(milliseconds: Double, error: Double)
    }

    let host: String
    var result = Result.pending
    var id: String { host }
}

// One line with the system clock at the center and a dot for each server's offset from it.
struct ClockCheckChart: View {
    let checks: [ClockCheck]

    private static let colors: [Color] = [.blue, .orange, .green, .purple, .pink, .teal, .red, .indigo, .brown, .mint]

    // Milliseconds at each end of the line; never tighter than 100.
    private var range: Double {
        let largest = checks.map { check -> Double in
            if case .offset(let milliseconds, let error) = check.result { return abs(milliseconds) + error }
            return 0
        }.max().map { max($0, 100) } ?? 100
        // Rounds up to 1, 2, or 5 times a power of ten.
        let magnitude = pow(10, floor(log10(max(largest, 1))))
        return [1, 2, 5, 10].map { $0 * magnitude }.first { $0 >= largest } ?? 1
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            VStack(spacing: 2) {
                Text("System time").font(.caption)
                GeometryReader { geometry in
                    let middle = geometry.size.width / 2
                    let height = geometry.size.height
                    let unit = (middle - 6) / range
                    ZStack(alignment: .topLeading) {
                        Rectangle().fill(.secondary.opacity(0.4))
                            .frame(height: 1)
                            .offset(y: height / 2)
                        Rectangle().fill(.primary)
                            .frame(width: 1.5, height: height)
                            .offset(x: middle - 0.75)
                        ForEach(Array(checks.enumerated()), id: \.element.id) { index, check in
                            if case .offset(let milliseconds, let error) = check.result {
                                let color = Self.colors[index % Self.colors.count]
                                Rectangle().fill(color.opacity(0.35))
                                    .frame(width: max(2 * error * unit, 2), height: 4)
                                    .offset(x: middle + (milliseconds - error) * unit, y: height / 2 - 2)
                                // End caps mark the edges of the uncertainty.
                                ForEach([-error, error], id: \.self) { edge in
                                    Rectangle().fill(color)
                                        .frame(width: 1.5, height: 10)
                                        .offset(x: middle + (milliseconds + edge) * unit - 0.75, y: height / 2 - 5)
                                }
                                Circle().fill(color)
                                    .frame(width: 10, height: 10)
                                    .offset(x: middle + milliseconds * unit - 5, y: height / 2 - 5)
                            }
                        }
                    }
                }
                .frame(height: 22)
                HStack {
                    Text(String(format: "−%.0f ms", range))
                    Spacer()
                    Text(String(format: "+%.0f ms", range))
                }
                .font(.caption)
                .foregroundStyle(.secondary)
            }
            ForEach(Array(checks.enumerated()), id: \.element.id) { index, check in
                HStack(spacing: 8) {
                    Circle().fill(Self.colors[index % Self.colors.count]).frame(width: 10, height: 10)
                    Text(check.host)
                    Spacer()
                    Text(Self.label(check.result)).foregroundStyle(.secondary).monospacedDigit()
                }
            }
        }
        .padding(.vertical, 4)
    }

    private static func label(_ result: ClockCheck.Result) -> String {
        switch result {
        case .pending: return "…"
        case .noResponse: return tr("No response")
        case .offset(let milliseconds, let error): return String(format: "%+.1f ms ± %.1f ms", milliseconds, error)
        }
    }
}
