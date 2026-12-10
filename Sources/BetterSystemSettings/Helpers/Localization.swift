import Foundation

// Translates a string that isn't passed straight to a SwiftUI view; the English text is the key.
func tr(_ key: String) -> String {
    Bundle.main.localizedString(forKey: key, value: nil, table: nil)
}
