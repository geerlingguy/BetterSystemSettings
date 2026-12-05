import AppKit
import SwiftUI

extension Pane {
    static let displays = Pane(
        id: "displays", title: "Displays", symbol: "display", color: .blue, category: .hardware,
        searchTerms: ["Resolution", "Refresh rate", "Brightness", "HiDPI", "Scaled"],
        content: { AnyView(DisplaysPane()) }
    )
}

struct DisplaysPane: View {
    // Bumped after each change so the form re-reads the displays.
    @State private var refresh = 0
    // A resolution change waiting to be kept or reverted.
    @State private var pending: (display: CGDirectDisplayID, previous: CGDisplayMode)?

    var body: some View {
        let _ = refresh
        Form {
            ForEach(NSScreen.screens, id: \.displayID) { screen in
                let id = screen.displayID
                Section(screen.localizedName) {
                    Picker("Resolution", selection: mode(id)) {
                        ForEach(Display.modes(id), id: \.ioDisplayModeID) { mode in
                            Text(Display.label(mode)).tag(mode.ioDisplayModeID)
                        }
                    }
                    if let brightness = Display.brightness(id) {
                        Slider(value: Binding(
                            get: { Double(brightness) },
                            set: {
                                Display.setBrightness(id, Float($0))
                                refresh += 1
                            }
                        ), in: 0...1) {
                            Text("Brightness")
                        }
                    }
                }
            }
        }
        .formStyle(.grouped)
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didChangeScreenParametersNotification)) { _ in refresh += 1 }
        .alert("Keep this resolution?", isPresented: Binding(get: { pending != nil }, set: { _ in })) {
            Button("Keep") { pending = nil }
            Button("Revert", role: .cancel, action: revert)
        } message: {
            Text("The display will go back to its previous resolution in 15 seconds.")
        }
        .task(id: pending?.previous.ioDisplayModeID) {
            guard pending != nil else { return }
            try? await Task.sleep(for: .seconds(15))
            if !Task.isCancelled { revert() }
        }
    }

    private func mode(_ id: CGDirectDisplayID) -> Binding<Int32> {
        Binding(
            get: { CGDisplayCopyDisplayMode(id)?.ioDisplayModeID ?? 0 },
            set: { newValue in
                guard let previous = CGDisplayCopyDisplayMode(id),
                      let mode = Display.modes(id).first(where: { $0.ioDisplayModeID == newValue }) else { return }
                Display.set(mode, for: id)
                pending = (id, previous)
                refresh += 1
            }
        )
    }

    private func revert() {
        if let pending { Display.set(pending.previous, for: pending.display) }
        pending = nil
        refresh += 1
    }
}

extension NSScreen {
    var displayID: CGDirectDisplayID {
        deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? CGDirectDisplayID ?? 0
    }
}

enum Display {
    // Desktop-usable modes, largest first, one per label, always including the current mode.
    static func modes(_ id: CGDirectDisplayID) -> [CGDisplayMode] {
        let options = [kCGDisplayShowDuplicateLowResolutionModes: true] as CFDictionary
        let all = (CGDisplayCopyAllDisplayModes(id, options) as? [CGDisplayMode]) ?? []
        let current = CGDisplayCopyDisplayMode(id)?.ioDisplayModeID
        var labels = Set<String>()
        return all
            .filter { $0.isUsableForDesktopGUI() }
            .sorted {
                ($0.ioDisplayModeID == current ? 1 : 0, $0.width, $0.height, $0.pixelWidth, $0.refreshRate)
                    > ($1.ioDisplayModeID == current ? 1 : 0, $1.width, $1.height, $1.pixelWidth, $1.refreshRate)
            }
            .filter { labels.insert(label($0)).inserted }
            .sorted { ($0.width, $0.height, $0.pixelWidth, $0.refreshRate) > ($1.width, $1.height, $1.pixelWidth, $1.refreshRate) }
    }

    static func label(_ mode: CGDisplayMode) -> String {
        "\(mode.width) × \(mode.height)"
            + (mode.pixelWidth > mode.width ? " HiDPI" : "")
            + (mode.refreshRate > 0 ? ", \(Int(mode.refreshRate.rounded())) Hz" : "")
    }

    static func set(_ mode: CGDisplayMode, for id: CGDirectDisplayID) {
        var config: CGDisplayConfigRef?
        guard CGBeginDisplayConfiguration(&config) == .success else { return }
        CGConfigureDisplayWithDisplayMode(config, id, mode, nil)
        CGCompleteDisplayConfiguration(config, .permanently)
    }

    // Private DisplayServices calls; they only work for built-in and Apple displays.
    private static let services = dlopen("/System/Library/PrivateFrameworks/DisplayServices.framework/DisplayServices", RTLD_LAZY)

    static func brightness(_ id: CGDirectDisplayID) -> Float? {
        typealias Get = @convention(c) (CGDirectDisplayID, UnsafeMutablePointer<Float>) -> Int32
        guard let symbol = dlsym(services, "DisplayServicesGetBrightness") else { return nil }
        var value: Float = 0
        return unsafeBitCast(symbol, to: Get.self)(id, &value) == 0 ? value : nil
    }

    static func setBrightness(_ id: CGDirectDisplayID, _ value: Float) {
        typealias Set = @convention(c) (CGDirectDisplayID, Float) -> Int32
        guard let symbol = dlsym(services, "DisplayServicesSetBrightness") else { return }
        _ = unsafeBitCast(symbol, to: Set.self)(id, value)
    }
}
