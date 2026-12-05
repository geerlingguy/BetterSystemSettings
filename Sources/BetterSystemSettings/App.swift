import AppKit
import SwiftUI

@main
struct BetterSystemSettingsApp: App {
    var body: some Scene {
        Window("Better System Settings", id: "main") {
            ContentView()
        }
        .commands {
            CommandGroup(replacing: .appInfo) {
                Button("About Better System Settings", action: showAbout)
            }
            CommandGroup(replacing: .importExport) {
                Button("Import…") { Configuration.importFromFile() }
                Button("Export…") { Configuration.exportToFile() }
            }
        }
    }

    // The standard About panel, with a link to the project under the version.
    private func showAbout() {
        let address = "https://github.com/geerlingguy/BetterSystemSettings"
        let centered = NSMutableParagraphStyle()
        centered.alignment = .center
        let credits = NSAttributedString(string: "github.com/geerlingguy/BetterSystemSettings", attributes: [
            .link: URL(string: address) as Any,
            .font: NSFont.systemFont(ofSize: NSFont.smallSystemFontSize),
            .paragraphStyle: centered,
        ])
        NSApp.orderFrontStandardAboutPanel(options: [.credits: credits])
        NSApp.activate()
    }
}
