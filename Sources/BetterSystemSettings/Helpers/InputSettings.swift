import Foundation

// Makes pointer and scrolling changes take effect without logging out.
enum InputSettings {
    static let trackingStops = [0, 0.125, 0.5, 0.6875, 0.875, 1, 1.5, 2, 2.5, 3]

    // Asks the system to re-read input preferences.
    static func activate() {
        DispatchQueue.global().async {
            Shell.run("/System/Library/PrivateFrameworks/SystemAdministration.framework/Resources/activateSettings", "-u")
        }
    }

    // HID acceleration values are the stored scaling times 65536.
    static func setAcceleration(_ hidKey: String, _ scaling: Double) {
        Shell.run("/usr/bin/hidutil", "property", "--set", "{\"\(hidKey)\":\(Int(scaling * 65536))}")
    }

    static var naturalScrolling: Bool {
        Defaults.value("com.apple.swipescrolldirection", Defaults.global, default: true)
    }

    static func setNaturalScrolling(_ on: Bool) {
        Defaults.set(on, "com.apple.swipescrolldirection", Defaults.global)
        // Private call that switches the direction immediately.
        if let library = dlopen("/System/Library/PrivateFrameworks/PreferencePanesSupport.framework/PreferencePanesSupport", RTLD_LAZY),
           let symbol = dlsym(library, "setSwipeScrollDirection") {
            unsafeBitCast(symbol, to: (@convention(c) (Bool) -> Void).self)(on)
        }
        DistributedNotificationCenter.default().postNotificationName(
            .init("SwipeScrollDirectionDidChangeNotification"), object: nil, deliverImmediately: true
        )
    }
}
