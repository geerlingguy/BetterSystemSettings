import AppKit
import SwiftUI

extension Pane {
    static let displays = Pane(
        id: "displays", title: "Displays", symbol: "display", color: .blue, category: .hardware,
        searchTerms: [
            "Resolution", "Refresh rate", "Brightness", "HiDPI", "Scaled", "Arrangement", "Mirror displays",
            "Main display", "Menu bar", "Identify displays", "External display", "Monitor",
        ],
        content: { AnyView(DisplaysPane()) }
    )
}

struct DisplaysPane: View {
    // Bumped after each change so the form re-reads the displays.
    @ViewState private var refresh = 0
    // Modes to go back to if a change isn't kept.
    @ViewState private var pending: [CGDirectDisplayID: CGDisplayMode] = [:]
    // Bumped on each mode change to restart the revert timer.
    @ViewState private var countdown = 0

    var body: some View {
        let _ = refresh
        let displays = Display.all
        Form {
            if Display.online.count > 1 {
                Section {
                    if displays.count > 1 {
                        ArrangementView(displays: displays) { refresh += 1 }
                            .frame(height: 200)
                    }
                    Toggle("Mirror displays", isOn: Binding(
                        get: { Display.isMirrored },
                        set: {
                            Display.setMirrored($0)
                            refresh += 1
                        }
                    ))
                    if displays.count > 1 {
                        Button("Identify Displays") { Display.identify(displays) }
                    }
                } header: {
                    Text("Arrangement")
                } footer: {
                    if displays.count > 1 {
                        Text("Drag a display to move it. Drag the menu bar to another display to make that the main display.")
                    }
                }
            }
            ForEach(displays) { display in
                let rates = Display.rates(display.id)
                Section(display.name) {
                    Picker("Resolution", selection: resolution(display.id)) {
                        ForEach(Display.resolutions(display.id), id: \.self) { Text($0.label).tag($0) }
                    }
                    if rates.count > 1 {
                        Picker("Refresh rate", selection: rate(display.id)) {
                            ForEach(rates, id: \.self) { Text("\($0) Hz").tag($0) }
                        }
                    }
                    if let brightness = Display.brightness(display.id) {
                        Slider(value: Binding(
                            get: { Double(brightness) },
                            set: {
                                Display.setBrightness(display.id, Float($0))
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
        .alert("Keep these display settings?", isPresented: Binding(get: { !pending.isEmpty }, set: { _ in })) {
            Button("Keep") { pending = [:] }
            Button("Revert", role: .cancel, action: revert)
        } message: {
            Text("The display will go back to its previous settings in 15 seconds.")
        }
        .task(id: countdown) {
            guard !pending.isEmpty else { return }
            try? await Task.sleep(for: .seconds(15))
            if !Task.isCancelled { revert() }
        }
    }

    private func resolution(_ id: CGDirectDisplayID) -> Binding<Display.Resolution> {
        Binding(
            get: { Display.resolution(id) },
            set: { change(id, to: Display.mode(id, $0, rate: Display.rate(id))) }
        )
    }

    private func rate(_ id: CGDirectDisplayID) -> Binding<Int> {
        Binding(
            get: { Display.rate(id) },
            set: { change(id, to: Display.mode(id, Display.resolution(id), rate: $0)) }
        )
    }

    private func change(_ id: CGDirectDisplayID, to mode: CGDisplayMode?) {
        guard let mode, let previous = CGDisplayCopyDisplayMode(id),
              mode.ioDisplayModeID != previous.ioDisplayModeID else { return }
        Display.set(mode, for: id)
        // Keeps the oldest mode when a display changes twice before being kept.
        if pending[id] == nil { pending[id] = previous }
        countdown += 1
        refresh += 1
    }

    private func revert() {
        for (id, mode) in pending { Display.set(mode, for: id) }
        pending = [:]
        refresh += 1
    }
}
