import AppKit
import SwiftUI

extension Pane {
    static let general = Pane(
        id: "general", title: "General", symbol: "gearshape.fill", color: .gray, category: .personal,
        searchTerms: [
            "Appearance", "Dark mode", "Accent color", "Highlight color", "Sidebar icon size",
            "Wallpaper tinting", "Scroll bars", "Close windows when quitting",
            "Expand save panel", "Expand print panel", "Save to iCloud",
        ],
        content: { AnyView(GeneralPane()) }
    )
}

struct GeneralPane: View {
    // Bumped after each write so the form re-reads the preferences.
    @ViewState private var refresh = 0

    private struct Accent {
        let name: String
        let value: Int?
        let color: Color
        let highlight: String?
    }

    private static let accents = [
        Accent(name: tr("Multicolor"), value: nil, color: .clear, highlight: nil),
        Accent(name: tr("Blue"), value: 4, color: .blue, highlight: "0.698039 0.843137 1.000000 Blue"),
        Accent(name: tr("Purple"), value: 5, color: .purple, highlight: "0.968627 0.831373 1.000000 Purple"),
        Accent(name: tr("Pink"), value: 6, color: .pink, highlight: "1.000000 0.749020 0.823529 Pink"),
        Accent(name: tr("Red"), value: 0, color: .red, highlight: "1.000000 0.733333 0.721569 Red"),
        Accent(name: tr("Orange"), value: 1, color: .orange, highlight: "1.000000 0.874510 0.701961 Orange"),
        Accent(name: tr("Yellow"), value: 2, color: .yellow, highlight: "1.000000 0.937255 0.690196 Yellow"),
        Accent(name: tr("Green"), value: 3, color: .green, highlight: "0.752941 0.964706 0.678431 Green"),
        Accent(name: tr("Graphite"), value: -1, color: .gray, highlight: "0.847059 0.847059 0.862745 Graphite"),
    ]

    var body: some View {
        let _ = refresh
        Form {
            Section {
                Picker("Appearance", selection: darkMode) {
                    Text("Light").tag(false)
                    Text("Dark").tag(true)
                }
                .pickerStyle(.segmented)
                LabeledContent("Accent color") {
                    HStack(spacing: 6) {
                        ForEach(Self.accents, id: \.name) { accentButton($0) }
                    }
                }
                Picker("Sidebar icon size", selection: pref("NSTableViewDefaultSizeMode", 2)) {
                    Text("Small").tag(1)
                    Text("Medium").tag(2)
                    Text("Large").tag(3)
                }
                Toggle("Allow wallpaper tinting in windows", isOn: pref("AppleReduceDesktopTinting", false).inverted)
            }
            Section {
                Picker("Show scroll bars", selection: pref("AppleShowScrollBars", "Automatic", notify: "AppleShowScrollBarsSettingChanged")) {
                    Text("Automatically based on mouse or trackpad").tag("Automatic")
                    Text("When scrolling").tag("WhenScrolling")
                    Text("Always").tag("Always")
                }
                Picker("Click in the scroll bar to", selection: pref("AppleScrollerPagingBehavior", false)) {
                    Text("Jump to the next page").tag(false)
                    Text("Jump to the spot that's clicked").tag(true)
                }
            }
            Section {
                Toggle("Ask to keep changes when closing documents", isOn: pref("NSCloseAlwaysConfirmsChanges", false))
                Toggle("Close windows when quitting an application", isOn: pref("NSQuitAlwaysKeepsWindows", false).inverted)
                Toggle("Save new documents to iCloud by default", isOn: pref("NSDocumentSaveNewDocumentsToCloud", true))
            }
            Section {
                Toggle("Expand save panels by default", isOn: both("NSNavPanelExpandedStateForSaveMode"))
                Toggle("Expand print panels by default", isOn: both("PMPrintingExpandedStateForPrint"))
            } footer: {
                Text("Applies to applications opened after the change.")
            }
        }
        .formStyle(.grouped)
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in refresh += 1 }
    }

    private var darkMode: Binding<Bool> {
        Binding(
            get: { Defaults.value("AppleInterfaceStyle", Defaults.global, default: "") == "Dark" },
            set: {
                Self.setDarkMode($0)
                refresh += 1
            }
        )
    }

    private func accentButton(_ accent: Accent) -> some View {
        let selected = Defaults.read("AppleAccentColor", Defaults.global) as? Int == accent.value
        return Button {
            Defaults.set(accent.value, "AppleAccentColor", Defaults.global)
            Defaults.set(accent.highlight, "AppleHighlightColor", Defaults.global)
            post("AppleColorPreferencesChangedNotification")
            post("AppleAquaColorVariantChanged")
            refresh += 1
        } label: {
            Circle()
                .fill(accent.value == nil
                    ? AnyShapeStyle(AngularGradient(colors: [.red, .orange, .yellow, .green, .blue, .purple, .pink, .red], center: .center))
                    : AnyShapeStyle(accent.color))
                .frame(width: 16, height: 16)
                .overlay {
                    if selected { Circle().fill(.white).frame(width: 6, height: 6) }
                }
        }
        .buttonStyle(.plain)
        .help(accent.name)
    }

    private func pref<T>(_ key: String, _ fallback: T, notify: String? = nil) -> Binding<T> {
        Defaults.binding(key, Defaults.global, default: fallback) {
            if let notify { post(notify) }
            refresh += 1
        }
    }

    // Newer applications read the same setting from a key ending in 2.
    private func both(_ key: String) -> Binding<Bool> {
        Binding(
            get: { Defaults.value(key, Defaults.global, default: false) },
            set: {
                Defaults.set($0, key, Defaults.global)
                Defaults.set($0, key + "2", Defaults.global)
                refresh += 1
            }
        )
    }

    private func post(_ name: String) {
        DistributedNotificationCenter.default().postNotificationName(.init(name), object: nil, deliverImmediately: true)
    }

    // Private SkyLight call; there is no public API that switches appearance without an Automation prompt.
    private static func setDarkMode(_ dark: Bool) {
        typealias SetTheme = @convention(c) (Bool) -> Void
        guard let skyLight = dlopen("/System/Library/PrivateFrameworks/SkyLight.framework/SkyLight", RTLD_LAZY),
              let symbol = dlsym(skyLight, "SLSSetAppearanceThemeLegacy") else { return }
        unsafeBitCast(symbol, to: SetTheme.self)(dark)
    }
}
