import AppKit
import SwiftUI

// Tracks apps still running with settings older than the last change.
enum Relaunch {
    private static var stale: [String: pid_t] = [:]

    private static func pid(_ bundleID: String) -> pid_t? {
        NSRunningApplication.runningApplications(withBundleIdentifier: bundleID).first?.processIdentifier
    }

    static func mark(_ bundleID: String) {
        stale[bundleID] = pid(bundleID)
    }

    // False once the app has quit or relaunched, however that happened.
    static func isPending(_ bundleID: String) -> Bool {
        stale[bundleID].map { $0 == pid(bundleID) } ?? false
    }

    static func relaunch(_ bundleID: String, process: String) {
        Shell.run("/usr/bin/killall", process)
        stale[bundleID] = nil
    }
}

// Banner for the top of a pane while its app needs a relaunch.
struct RelaunchNotice: View {
    let app: String
    let bundleID: String
    let relaunched: () -> Void

    var body: some View {
        HStack {
            Label("Changes take effect when \(app) relaunches.", systemImage: "exclamationmark.triangle.fill")
                .symbolRenderingMode(.multicolor)
            Spacer()
            Button("Relaunch \(app)") {
                Relaunch.relaunch(bundleID, process: app)
                relaunched()
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 8)
        .background(.yellow.opacity(0.2))
        .background(.bar)
    }
}
