import AppKit
import SwiftUI

extension NSScreen {
    var displayID: CGDirectDisplayID {
        deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? CGDirectDisplayID ?? 0
    }
}

// Core Graphics display calls: modes, arrangement, mirroring, and brightness.
enum Display {
    struct Info: Identifiable {
        let id: CGDirectDisplayID
        let name: String
        let bounds: CGRect
        var isMain: Bool { id == CGMainDisplayID() }
    }

    struct Resolution: Hashable {
        var width = 0
        var height = 0
        var hiDPI = false

        var label: String { "\(width) × \(height)" + (hiDPI ? " HiDPI" : "") }
    }

    // Displays showing their own picture; a mirrored set counts once.
    static var active: [CGDirectDisplayID] {
        var count: UInt32 = 0
        var ids = [CGDirectDisplayID](repeating: 0, count: 16)
        CGGetActiveDisplayList(16, &ids, &count)
        return Array(ids.prefix(Int(count)))
    }

    // Every connected display, including ones mirroring another.
    static var online: [CGDirectDisplayID] {
        var count: UInt32 = 0
        var ids = [CGDirectDisplayID](repeating: 0, count: 16)
        CGGetOnlineDisplayList(16, &ids, &count)
        return Array(ids.prefix(Int(count)))
    }

    // Displays that share a name get a number so they can be told apart.
    static var all: [Info] {
        let ids = active.sorted()
        let names = ids.map { id in NSScreen.screens.first { $0.displayID == id }?.localizedName ?? "Display" }
        return ids.indices.map { index in
            let twins = ids.indices.filter { names[$0] == names[index] }
            let number = (twins.firstIndex(of: index) ?? 0) + 1
            return Info(
                id: ids[index], name: twins.count > 1 ? "\(names[index]) (\(number))" : names[index],
                bounds: CGDisplayBounds(ids[index])
            )
        }
    }

    // MARK: Modes

    // Desktop-usable modes, with the current one first.
    private static func usable(_ id: CGDirectDisplayID) -> [CGDisplayMode] {
        let options = [kCGDisplayShowDuplicateLowResolutionModes: true] as CFDictionary
        let all = (CGDisplayCopyAllDisplayModes(id, options) as? [CGDisplayMode]) ?? []
        let current = CGDisplayCopyDisplayMode(id)
        let others = all.filter { $0.isUsableForDesktopGUI() && $0.ioDisplayModeID != current?.ioDisplayModeID }
        return (current.map { [$0] } ?? []) + others
    }

    static func resolution(_ id: CGDirectDisplayID) -> Resolution {
        CGDisplayCopyDisplayMode(id).map { Resolution($0) } ?? Resolution()
    }

    // Largest first.
    static func resolutions(_ id: CGDirectDisplayID) -> [Resolution] {
        Set(usable(id).map { Resolution($0) }).sorted {
            ($0.width, $0.height, $0.hiDPI ? 1 : 0) > ($1.width, $1.height, $1.hiDPI ? 1 : 0)
        }
    }

    static func rate(_ id: CGDirectDisplayID) -> Int {
        Int((CGDisplayCopyDisplayMode(id)?.refreshRate ?? 0).rounded())
    }

    // Refresh rates offered at the current resolution, fastest first.
    static func rates(_ id: CGDirectDisplayID) -> [Int] {
        let current = resolution(id)
        return Set(usable(id).filter { Resolution($0) == current }.map { Int($0.refreshRate.rounded()) }).sorted(by: >)
    }

    // The mode at a resolution whose refresh rate is closest to the one asked for.
    static func mode(_ id: CGDirectDisplayID, _ resolution: Resolution, rate: Int) -> CGDisplayMode? {
        usable(id)
            .filter { Resolution($0) == resolution }
            .min { abs($0.refreshRate - Double(rate)) < abs($1.refreshRate - Double(rate)) }
    }

    static func set(_ mode: CGDisplayMode, for id: CGDirectDisplayID) {
        configure { CGConfigureDisplayWithDisplayMode($0, id, mode, nil) }
    }

    // MARK: Arrangement

    // Positions are relative to the main display, which always sits at the origin.
    static func arrange(_ origins: [CGDirectDisplayID: CGPoint], main: CGDirectDisplayID = CGMainDisplayID()) {
        guard let zero = origins[main] else { return }
        configure { config in
            for (id, origin) in origins {
                CGConfigureDisplayOrigin(config, id, Int32((origin.x - zero.x).rounded()), Int32((origin.y - zero.y).rounded()))
            }
        }
    }

    static func setMain(_ id: CGDirectDisplayID) {
        arrange(Dictionary(uniqueKeysWithValues: active.map { ($0, CGDisplayBounds($0).origin) }), main: id)
    }

    // Moves a dragged display so it touches the nearest free edge of another one.
    static func snap(_ rect: CGRect, to others: [CGRect], alignWithin threshold: CGFloat) -> CGRect {
        // Keeps part of an edge shared, and lines up ends that are close.
        func settle(_ value: CGFloat, _ length: CGFloat, _ low: CGFloat, _ high: CGFloat) -> CGFloat {
            let shared: CGFloat = 50
            let clamped = min(max(value, low - length + shared), high - shared)
            if abs(clamped - low) < threshold { return low }
            if abs(clamped + length - high) < threshold { return high - length }
            return clamped
        }
        var candidates: [CGPoint] = []
        for other in others {
            let x = settle(rect.minX, rect.width, other.minX, other.maxX)
            let y = settle(rect.minY, rect.height, other.minY, other.maxY)
            candidates.append(CGPoint(x: other.minX - rect.width, y: y))
            candidates.append(CGPoint(x: other.maxX, y: y))
            candidates.append(CGPoint(x: x, y: other.minY - rect.height))
            candidates.append(CGPoint(x: x, y: other.maxY))
        }
        let free = candidates.filter { point in
            let moved = CGRect(origin: point, size: rect.size)
            return !others.contains { $0.insetBy(dx: 1, dy: 1).intersects(moved) }
        }
        let nearest = free.min {
            hypot($0.x - rect.minX, $0.y - rect.minY) < hypot($1.x - rect.minX, $1.y - rect.minY)
        }
        return CGRect(origin: nearest ?? rect.origin, size: rect.size)
    }

    // MARK: Mirroring

    static var isMirrored: Bool {
        online.contains { CGDisplayIsInMirrorSet($0) != 0 }
    }

    // Every other display mirrors the main one; display 0 means no mirroring.
    static func setMirrored(_ mirrored: Bool) {
        let main = CGMainDisplayID()
        configure { config in
            for id in online where id != main {
                CGConfigureDisplayMirrorOfDisplay(config, id, mirrored ? main : 0)
            }
        }
    }

    // MARK: Identify

    // Shows each display's name in the middle of it for a couple of seconds.
    static func identify(_ displays: [Info]) {
        let windows = displays.compactMap { display -> NSWindow? in
            guard let screen = NSScreen.screens.first(where: { $0.displayID == display.id }) else { return nil }
            let label = Text(display.name)
                .font(.system(size: 48, weight: .bold))
                .foregroundStyle(.white)
                .padding(40)
                .background(.black.opacity(0.7), in: RoundedRectangle(cornerRadius: 24))
            let view = NSHostingView(rootView: label)
            let size = view.fittingSize
            let window = NSWindow(
                contentRect: NSRect(
                    x: screen.frame.midX - size.width / 2, y: screen.frame.midY - size.height / 2,
                    width: size.width, height: size.height
                ),
                styleMask: .borderless, backing: .buffered, defer: false
            )
            window.isReleasedWhenClosed = false
            window.isOpaque = false
            window.backgroundColor = .clear
            window.level = .screenSaver
            window.ignoresMouseEvents = true
            window.contentView = view
            window.orderFrontRegardless()
            return window
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) { windows.forEach { $0.close() } }
    }

    // MARK: Brightness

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

    private static func configure(_ changes: (CGDisplayConfigRef?) -> Void) {
        var config: CGDisplayConfigRef?
        guard CGBeginDisplayConfiguration(&config) == .success else { return }
        changes(config)
        CGCompleteDisplayConfiguration(config, .permanently)
    }
}

extension Display.Resolution {
    init(_ mode: CGDisplayMode) {
        self.init(width: mode.width, height: mode.height, hiDPI: mode.pixelWidth > mode.width)
    }
}
