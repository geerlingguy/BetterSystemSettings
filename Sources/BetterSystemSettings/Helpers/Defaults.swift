import SwiftUI

// Reads and writes another preferences domain, always from disk.
enum Defaults {
    static let global = kCFPreferencesAnyApplication as String

    static func read(_ key: String, _ domain: String) -> Any? {
        CFPreferencesSynchronize(domain as CFString, kCFPreferencesCurrentUser, kCFPreferencesAnyHost)
        return CFPreferencesCopyValue(key as CFString, domain as CFString, kCFPreferencesCurrentUser, kCFPreferencesAnyHost)
    }

    static func value<T>(_ key: String, _ domain: String, default fallback: T) -> T {
        (read(key, domain) as? T) ?? fallback
    }

    // A nil value removes the key.
    static func set(_ value: Any?, _ key: String, _ domain: String) {
        CFPreferencesSetValue(
            key as CFString, value.map { $0 as AnyObject }, domain as CFString,
            kCFPreferencesCurrentUser, kCFPreferencesAnyHost
        )
        CFPreferencesSynchronize(domain as CFString, kCFPreferencesCurrentUser, kCFPreferencesAnyHost)
    }

    // Binding straight to a key; `changed` runs after each write.
    static func binding<T>(
        _ key: String, _ domain: String, default fallback: T, changed: @escaping () -> Void
    ) -> Binding<T> {
        Binding(
            get: { value(key, domain, default: fallback) },
            set: {
                set($0, key, domain)
                changed()
            }
        )
    }
}

extension Binding where Value == Bool {
    var inverted: Binding<Bool> {
        Binding(get: { !wrappedValue }, set: { wrappedValue = !$0 })
    }
}
