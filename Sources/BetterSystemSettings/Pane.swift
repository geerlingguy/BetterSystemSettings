import SwiftUI

struct Pane: Identifiable {
    enum Category: String, CaseIterable {
        case personal = "Personal"
        case hardware = "Hardware"
        case internet = "Internet & Wireless"
        case system = "System"
    }

    let id: String
    let title: String
    let symbol: String
    let color: Color
    // Path of an app whose own icon replaces the colored tile.
    var appIcon: String? = nil
    let category: Category
    var searchTerms: [String] = []
    // nil shows the "Not implemented yet" placeholder.
    var content: (() -> AnyView)? = nil

    var localizedTitle: String { tr(title) }

    // Matches in the user's language and in English.
    func matches(_ query: String) -> Bool {
        titleMatches(query) || searchTerms.contains {
            $0.localizedCaseInsensitiveContains(query) || tr($0).localizedCaseInsensitiveContains(query)
        }
    }

    // Title matches rank above matches on the settings inside the pane.
    func titleMatches(_ query: String) -> Bool {
        title.localizedCaseInsensitiveContains(query) || localizedTitle.localizedCaseInsensitiveContains(query)
    }
}
