import AppKit
import ImageIO
import SwiftUI
import UniformTypeIdentifiers

extension Pane {
    static let desktop = Pane(
        id: "desktop", title: "Desktop & Screen Saver", symbol: "photo.fill", color: .cyan, category: .personal,
        searchTerms: ["Wallpaper", "Desktop picture", "Background", "Solid color", "Screen saver"],
        content: { AnyView(DesktopPane()) }
    )
}

struct DesktopPane: View {
    // Bumped after each change so the form re-reads the current picture.
    @ViewState private var refresh = 0
    @ViewState private var customColor = Color.gray

    private static let pictures = ((try? FileManager.default.contentsOfDirectory(
        at: URL(fileURLWithPath: "/System/Library/Desktop Pictures"),
        includingPropertiesForKeys: nil, options: .skipsHiddenFiles
    )) ?? [])
        .filter { ["heic", "jpg", "jpeg", "png"].contains($0.pathExtension.lowercased()) }
        .sorted { $0.lastPathComponent < $1.lastPathComponent }

    private static let colors: [(name: String, color: NSColor)] = [
        (tr("Black"), .black), (tr("Dark Gray"), .darkGray), (tr("Gray"), .gray), (tr("Silver"), .lightGray),
        (tr("Blue"), .systemBlue), (tr("Teal"), .systemTeal), (tr("Green"), .systemGreen), (tr("Yellow"), .systemYellow),
        (tr("Orange"), .systemOrange), (tr("Red"), .systemRed), (tr("Pink"), .systemPink), (tr("Purple"), .systemPurple),
    ]

    private enum Fit: String, CaseIterable {
        case fill = "Fill Screen"
        case fit = "Fit to Screen"
        case stretch = "Stretch to Fill Screen"
        case center = "Center"
    }

    var body: some View {
        let _ = refresh
        Form {
            Section("Current Desktop") {
                HStack(spacing: 16) {
                    Thumbnail(url: Desktop.current, width: 160)
                    VStack(alignment: .leading, spacing: 8) {
                        Text(Desktop.current?.deletingPathExtension().lastPathComponent ?? tr("None"))
                        Button("Choose Picture…", action: choosePicture)
                    }
                }
                Picker("Picture placement", selection: fit) {
                    ForEach(Fit.allCases, id: \.self) { Text(tr($0.rawValue)).tag($0) }
                }
            }
            Section("Solid Colors") {
                HStack(spacing: 8) {
                    ForEach(Self.colors, id: \.name) { entry in
                        Button {
                            set(Desktop.image(for: entry.color))
                        } label: {
                            RoundedRectangle(cornerRadius: 5)
                                .fill(Color(nsColor: entry.color))
                                .frame(width: 30, height: 22)
                                .overlay(RoundedRectangle(cornerRadius: 5).stroke(.secondary.opacity(0.4)))
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(entry.name)
                        .help(entry.name)
                    }
                }
                ColorPicker("Custom color", selection: Binding(
                    get: { customColor },
                    set: {
                        customColor = $0
                        set(Desktop.image(for: NSColor($0)))
                    }
                ), supportsOpacity: false)
            }
            Section("Pictures") {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 120))], spacing: 10) {
                    ForEach(Self.pictures, id: \.self) { url in
                        Button {
                            set(url)
                        } label: {
                            Thumbnail(url: url, width: 120)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(url.deletingPathExtension().lastPathComponent)
                        .help(url.deletingPathExtension().lastPathComponent)
                    }
                }
            }
            Section {
                Text("Screen saver settings aren't implemented yet.")
                    .foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in refresh += 1 }
    }

    private var fit: Binding<Fit> {
        Binding(
            get: {
                let options = Desktop.options
                let scaling = (options[.imageScaling] as? NSNumber)?.uintValue ?? NSImageScaling.scaleProportionallyUpOrDown.rawValue
                switch NSImageScaling(rawValue: scaling) {
                case .scaleAxesIndependently: return .stretch
                case .scaleNone: return .center
                default: return (options[.allowClipping] as? Bool) == false ? .fit : .fill
                }
            },
            set: {
                var options = Desktop.options
                switch $0 {
                case .fill, .fit:
                    options[.imageScaling] = NSNumber(value: NSImageScaling.scaleProportionallyUpOrDown.rawValue)
                    options[.allowClipping] = $0 == .fill
                case .stretch:
                    options[.imageScaling] = NSNumber(value: NSImageScaling.scaleAxesIndependently.rawValue)
                case .center:
                    options[.imageScaling] = NSNumber(value: NSImageScaling.scaleNone.rawValue)
                }
                if let current = Desktop.current { Desktop.set(current, options: options) }
                refresh += 1
            }
        )
    }

    private func set(_ url: URL?) {
        if let url { Desktop.set(url, options: Desktop.options) }
        refresh += 1
    }

    private func choosePicture() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.image]
        if panel.runModal() == .OK { set(panel.url) }
    }
}

// Desktop picture for every screen, through the public NSWorkspace calls.
enum Desktop {
    private static var screen: NSScreen? { NSScreen.main ?? NSScreen.screens.first }

    static var current: URL? { screen.flatMap { NSWorkspace.shared.desktopImageURL(for: $0) } }

    static var options: [NSWorkspace.DesktopImageOptionKey: Any] {
        screen.flatMap { NSWorkspace.shared.desktopImageOptions(for: $0) } ?? [:]
    }

    static func set(_ url: URL, options: [NSWorkspace.DesktopImageOptionKey: Any]) {
        for screen in NSScreen.screens {
            try? NSWorkspace.shared.setDesktopImageURL(url, for: screen, options: options)
        }
    }

    // Solid colors are small generated images; each color gets its own file so the desktop refreshes.
    static func image(for color: NSColor) -> URL? {
        guard let rgb = color.usingColorSpace(.sRGB) else { return nil }
        let folder = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("BetterSystemSettings/Desktop Colors")
        // Clears the previous color image.
        try? FileManager.default.removeItem(at: folder)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let name = String(
            format: "Color %02X%02X%02X.png",
            Int(rgb.redComponent * 255), Int(rgb.greenComponent * 255), Int(rgb.blueComponent * 255)
        )
        let image = NSImage(size: NSSize(width: 16, height: 16), flipped: false) { rect in
            rgb.setFill()
            rect.fill()
            return true
        }
        guard let tiff = image.tiffRepresentation,
              let png = NSBitmapImageRep(data: tiff)?.representation(using: .png, properties: [:]) else { return nil }
        let url = folder.appendingPathComponent(name)
        try? png.write(to: url)
        return url
    }
}

// Small picture preview.
struct Thumbnail: View {
    let url: URL?
    let width: CGFloat
    @ViewState private var image: NSImage?

    var body: some View {
        ZStack {
            Color.gray.opacity(0.2)
            if let image {
                Image(nsImage: image).resizable().aspectRatio(contentMode: .fill)
            }
        }
        .frame(width: width, height: width * 0.625)
        .clipShape(RoundedRectangle(cornerRadius: 6))
        .task(id: url) {
            let url = url
            image = await Task.detached { Self.load(url) }.value
        }
    }

    private static let cache = NSCache<NSURL, NSImage>()

    // macOS keeps a small copy of each of its own pictures. The originals are 6016 pixels wide and take about a second
    // each to decode without a hardware video decoder, for example in a virtual machine.
    nonisolated private static func preview(of url: URL) -> URL? {
        let picture = url.resolvingSymlinksInPath()
        let folder = picture.deletingLastPathComponent()
        guard folder.path == "/System/Library/Desktop Pictures" else { return nil }
        let preview = folder.appendingPathComponent(".thumbnails").appendingPathComponent(picture.lastPathComponent)
        return FileManager.default.fileExists(atPath: preview.path) ? preview : nil
    }

    // nonisolated keeps the decode off the main thread.
    nonisolated private static func load(_ url: URL?) -> NSImage? {
        guard let url else { return nil }
        if let cached = cache.object(forKey: url as NSURL) { return cached }
        let options = [
            kCGImageSourceCreateThumbnailFromImageIfAbsent: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: 320,
        ] as CFDictionary
        guard let source = CGImageSourceCreateWithURL((preview(of: url) ?? url) as CFURL, nil),
              let thumbnail = CGImageSourceCreateThumbnailAtIndex(source, 0, options) else { return nil }
        let image = NSImage(cgImage: thumbnail, size: .zero)
        cache.setObject(image, forKey: url as NSURL)
        return image
    }
}
