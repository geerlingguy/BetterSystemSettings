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
    let category: Category
    var searchTerms: [String] = []
    // nil shows the "Not implemented yet" placeholder.
    var content: (() -> AnyView)? = nil

    func matches(_ query: String) -> Bool {
        title.localizedCaseInsensitiveContains(query)
            || searchTerms.contains { $0.localizedCaseInsensitiveContains(query) }
    }
}
