import Foundation

// Private Dock calls in HIServices; they apply changes without restarting the Dock.
enum CoreDock {
    private static let handle = dlopen(
        "/System/Library/Frameworks/ApplicationServices.framework/Frameworks/HIServices.framework/HIServices", RTLD_LAZY
    )

    private static func function<T>(_ name: String, _ type: T.Type) -> T? {
        dlsym(handle, name).map { unsafeBitCast($0, to: type) }
    }

    // Sizes are fractions between the smallest and largest tile.
    static var tileSize: Float? { function("CoreDockGetTileSize", (@convention(c) () -> Float).self)?() }
    static var magnificationSize: Float? { function("CoreDockGetMagnificationSize", (@convention(c) () -> Float).self)?() }

    static func set(_ name: String, size value: Float) {
        function("CoreDockSet\(name)", (@convention(c) (Float) -> Void).self)?(value)
    }

    static func set(_ name: String, enabled value: Bool) {
        function("CoreDockSet\(name)", (@convention(c) (Bool) -> Void).self)?(value)
    }

    static func set(_ name: String, codes first: Int32, _ second: Int32) {
        function("CoreDockSet\(name)", (@convention(c) (Int32, Int32) -> Void).self)?(first, second)
    }

    static func set(_ name: String, code value: Int32) {
        function("CoreDockSet\(name)", (@convention(c) (Int32) -> Void).self)?(value)
    }
}
