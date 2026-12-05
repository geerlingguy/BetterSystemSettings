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
    let category: Category
    let searchTerms: [String]
    let settingsURL: URL?
    // nil means the icon just opens System Settings.
    let content: (() -> AnyView)?

    init<V: View>(
        id: String, title: String, symbol: String, category: Category,
        searchTerms: [String] = [], settingsID: String? = nil,
        @ViewBuilder content: @escaping () -> V
    ) {
        self.id = id
        self.title = title
        self.symbol = symbol
        self.category = category
        self.searchTerms = searchTerms
        self.settingsURL = settingsID.flatMap { URL(string: "x-apple.systempreferences:\($0)") }
        self.content = { AnyView(content()) }
    }

    init(
        redirect id: String, title: String, symbol: String, category: Category,
        searchTerms: [String] = [], settingsID: String
    ) {
        self.id = id
        self.title = title
        self.symbol = symbol
        self.category = category
        self.searchTerms = searchTerms
        self.settingsURL = URL(string: "x-apple.systempreferences:\(settingsID)")
        self.content = nil
    }

    func matches(_ query: String) -> Bool {
        title.localizedCaseInsensitiveContains(query)
            || searchTerms.contains { $0.localizedCaseInsensitiveContains(query) }
    }
}
