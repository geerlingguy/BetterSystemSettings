import SwiftUI

// Top-of-pane note for panes that can only show status, linking to the real pane.
struct SystemSettingsNotice: View {
    let paneID: String

    var body: some View {
        Section {
            Text("These settings can only be configured in [System Settings](x-apple.systempreferences:\(paneID)).")
        }
    }
}
