import AppKit
import SwiftUI

struct ContentView: View {
    @State private var path: [String] = []
    @State private var query = ""

    private var suggestions: [String] {
        guard !query.isEmpty else { return [] }
        let terms = allPanes.flatMap { [$0.title] + $0.searchTerms }
            .filter { $0.localizedCaseInsensitiveContains(query) }
        return Array(Set(terms).sorted().prefix(8))
    }

    var body: some View {
        NavigationStack(path: $path) {
            PaneGrid(query: query, open: open)
                .navigationTitle("Better System Settings")
                .navigationDestination(for: String.self) { id in
                    if let pane = allPanes.first(where: { $0.id == id }) {
                        PaneDetail(pane: pane)
                    }
                }
        }
        .toolbar {
            ToolbarItem(placement: .navigation) {
                Button("Show All", systemImage: "square.grid.4x3.fill") { path = [] }
                    .disabled(path.isEmpty)
            }
        }
        .searchable(text: $query, prompt: "Search")
        .searchSuggestions {
            ForEach(suggestions, id: \.self) { term in
                Text(term).searchCompletion(term)
            }
        }
        .onSubmit(of: .search) {
            if let pane = allPanes.first(where: { $0.matches(query) }) { open(pane) }
        }
        .frame(minWidth: 660, minHeight: 480)
    }

    private func open(_ pane: Pane) {
        query = ""
        if pane.content != nil {
            path = [pane.id]
        } else if let url = pane.settingsURL {
            NSWorkspace.shared.open(url)
        }
    }
}

struct PaneGrid: View {
    let query: String
    let open: (Pane) -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                ForEach(Pane.Category.allCases, id: \.self) { category in
                    Text(category.rawValue)
                        .font(.headline)
                        .foregroundStyle(.secondary)
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 96))], spacing: 8) {
                        ForEach(allPanes.filter { $0.category == category }) { pane in
                            PaneIcon(pane: pane, query: query) { open(pane) }
                        }
                    }
                    Divider()
                }
            }
            .padding()
        }
    }
}

struct PaneIcon: View {
    let pane: Pane
    let query: String
    let action: () -> Void

    private var highlighted: Bool { !query.isEmpty && pane.matches(query) }
    private var dimmed: Bool { !query.isEmpty && !pane.matches(query) }

    var body: some View {
        Button(action: action) {
            VStack(spacing: 6) {
                Image(systemName: pane.symbol)
                    .font(.system(size: 30))
                    .frame(height: 38)
                Text(pane.title)
                    .font(.caption)
                    .multilineTextAlignment(.center)
                    .lineLimit(2, reservesSpace: true)
            }
            .frame(maxWidth: .infinity)
            .padding(8)
            .background {
                if highlighted {
                    RoundedRectangle(cornerRadius: 12).fill(Color.accentColor.opacity(0.3))
                }
            }
            // Marks icons that still open System Settings.
            .overlay(alignment: .topTrailing) {
                if pane.content == nil {
                    Image(systemName: "arrow.up.forward")
                        .font(.caption2)
                        .foregroundStyle(.tertiary)
                        .padding(6)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .opacity(dimmed ? 0.25 : 1)
        .animation(.easeOut(duration: 0.15), value: query)
    }
}

struct PaneDetail: View {
    let pane: Pane

    var body: some View {
        VStack(spacing: 0) {
            pane.content?()
            if let url = pane.settingsURL {
                HStack {
                    Spacer()
                    Button("Open in System Settings…") { NSWorkspace.shared.open(url) }
                }
                .padding()
            }
        }
        .navigationTitle(pane.title)
    }
}
