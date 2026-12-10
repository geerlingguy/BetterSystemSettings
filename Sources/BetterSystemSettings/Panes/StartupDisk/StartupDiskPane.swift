import SwiftUI

extension Pane {
    static let startupDisk = Pane(
        id: "startup-disk", title: "Startup Disk", symbol: "internaldrive.fill", color: .gray, category: .system,
        searchTerms: ["Boot disk", "Boot volume", "Disk space", "Storage"],
        content: { AnyView(StartupDiskPane()) }
    )
}

struct StartupDiskPane: View {
    private let volume = try? URL(fileURLWithPath: "/").resourceValues(forKeys: [
        .volumeNameKey, .volumeLocalizedFormatDescriptionKey, .volumeTotalCapacityKey,
        .volumeAvailableCapacityForImportantUsageKey,
    ])

    var body: some View {
        Form {
            SystemSettingsNotice(paneID: "com.apple.Startup-Disk-Settings.extension")
            Section {
                LabeledContent("Startup disk", value: volume?.volumeName ?? tr("Unknown"))
                LabeledContent("System", value: "macOS " + ProcessInfo.processInfo.operatingSystemVersionString)
                LabeledContent("Format", value: volume?.volumeLocalizedFormatDescription ?? tr("Unknown"))
                LabeledContent("Capacity", value: size(volume?.volumeTotalCapacity.map(Int64.init)))
                LabeledContent("Available", value: size(volume?.volumeAvailableCapacityForImportantUsage))
            }
        }
        .formStyle(.grouped)
    }

    private func size(_ bytes: Int64?) -> String {
        bytes.map { ByteCountFormatter.string(fromByteCount: $0, countStyle: .file) } ?? tr("Unknown")
    }
}
