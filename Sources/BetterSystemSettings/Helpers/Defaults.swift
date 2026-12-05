import Foundation

// Reads and writes another app's preferences domain, always from disk.
enum Defaults {
    static func value<T>(_ key: String, _ domain: String, default fallback: T) -> T {
        CFPreferencesAppSynchronize(domain as CFString)
        return (CFPreferencesCopyAppValue(key as CFString, domain as CFString) as? T) ?? fallback
    }

    static func set(_ value: Any, _ key: String, _ domain: String) {
        CFPreferencesSetAppValue(key as CFString, value as AnyObject, domain as CFString)
        CFPreferencesAppSynchronize(domain as CFString)
    }
}
