import AppKit
import SwiftUI

extension Pane {
    static let screenshots = Pane(
        id: "screenshots", title: "Screenshots", symbol: "camera.viewfinder", color: .indigo, category: .system,
        searchTerms: ["Screen capture", "Save location", "Image format", "PNG", "JPEG", "Window shadow", "Floating thumbnail"],
        content: { AnyView(ScreenshotsPane()) }
    )
}

struct ScreenshotsPane: View {
    // Bumped after each write so the form re-reads the preferences.
    @ViewState private var refresh = 0

    private let domain = "com.apple.screencapture"
    private static let formats = [("PNG", "png"), ("JPEG", "jpg"), ("HEIC", "heic"), ("TIFF", "tiff"), ("PDF", "pdf"), ("GIF", "gif"), ("BMP", "bmp")]

    private var location: String {
        let path = Defaults.value("location", domain, default: "~/Desktop")
        return (path as NSString).abbreviatingWithTildeInPath
    }

    var body: some View {
        let _ = refresh
        Form {
            Section {
                LabeledContent("Save to") {
                    Text(location).foregroundStyle(.secondary)
                    Button("Choose…", action: chooseLocation)
                }
                Picker("Format", selection: pref("type", "png")) {
                    ForEach(Self.formats, id: \.1) { Text($0.0).tag($0.1) }
                }
                TextField("File name prefix", text: pref("name", "Screenshot"))
                Toggle("Include date and time in file names", isOn: pref("include-date", true))
            }
            Section {
                Toggle("Include shadow in window screenshots", isOn: pref("disable-shadow", false).inverted)
                Toggle("Show floating thumbnail", isOn: pref("show-thumbnail", true))
            }
        }
        .formStyle(.grouped)
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in refresh += 1 }
    }

    private func pref<T>(_ key: String, _ fallback: T) -> Binding<T> {
        Defaults.binding(key, domain, default: fallback) { refresh += 1 }
    }

    private func chooseLocation() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.canCreateDirectories = true
        guard panel.runModal() == .OK, let url = panel.url else { return }
        Defaults.set(url.path, "location", domain)
        refresh += 1
    }
}
