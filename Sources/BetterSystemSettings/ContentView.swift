import AppKit
import SwiftUI

struct ContentView: View {
    @ViewState private var path: [String] = []
    // Visited places in order; nil is the icon grid.
    @ViewState private var history: [String?] = [nil]
    @ViewState private var position = 0
    @ViewState private var query = ""
    // The match Return opens; Tab and the arrow keys move it.
    @ViewState private var selection: String?
    @ViewState private var fitted = false

    var body: some View {
        NavigationStack(path: $path) {
            PaneGrid(query: query, selection: selection, open: open, onHeight: fitWindow)
                .navigationTitle("Better System Settings")
                .navigationDestination(for: String.self) { id in
                    if let pane = allPanes.first(where: { $0.id == id }) {
                        PaneDetail(pane: pane)
                    }
                }
        }
        .toolbar {
            ToolbarItemGroup(placement: .navigation) {
                Button("Back", systemImage: "chevron.left") { step(-1) }
                    .keyboardShortcut("[")
                    .disabled(position == 0)
                Button("Forward", systemImage: "chevron.right") { step(1) }
                    .keyboardShortcut("]")
                    .disabled(position == history.count - 1)
                Button("Show All", systemImage: "square.grid.4x3.fill") { go(to: nil) }
                    .disabled(path.isEmpty)
            }
            ToolbarItem(placement: .primaryAction) {
                SearchField(text: $query, onSubmit: {
                    // Return can arrive before the selection catches up with fast typing.
                    if let pane = allPanes.first(where: { $0.id == selection && $0.matches(query) }) ?? bestMatch { open(pane) }
                }, onMove: moveSelection, onEscape: { go(to: nil) })
                .frame(width: 200)
            }
        }
        .background {
            Button("Find") { SearchField.focus() }.keyboardShortcut("f").opacity(0)
            // ⌘L and Escape both return to the icon grid.
            Button("Show All") { go(to: nil) }.keyboardShortcut("l").opacity(0)
            Button("Show All") { go(to: nil) }.keyboardShortcut(.escape, modifiers: []).opacity(0)
        }
        .frame(minWidth: 660, minHeight: 300)
        // Searching from inside a pane goes back to the grid.
        .onChange(of: query) {
            if !query.isEmpty { go(to: nil) }
            selection = bestMatch?.id
        }
    }

    // Title matches win over matches on a pane's settings.
    private var bestMatch: Pane? {
        allPanes.first { $0.titleMatches(query) } ?? allPanes.first { $0.matches(query) }
    }

    // Steps through the matches in grid order, wrapping at the ends.
    private func moveSelection(_ offset: Int) {
        let ids = allPanes.filter { $0.matches(query) }.map(\.id)
        guard !ids.isEmpty else { return }
        let index = selection.flatMap(ids.firstIndex) ?? 0
        selection = ids[(index + offset + ids.count) % ids.count]
    }

    private func open(_ pane: Pane) {
        query = ""
        // Leaves the search field so typing can't pull you back out of the pane.
        NSApp.keyWindow?.makeFirstResponder(nil)
        go(to: pane.id)
    }

    // Visiting somewhere new drops any forward history, like a web browser.
    private func go(to place: String?) {
        guard place != history[position] else { return }
        history = Array(history[...position]) + [place]
        position += 1
        path = place.map { [$0] } ?? []
    }

    private func step(_ offset: Int) {
        position += offset
        path = history[position].map { [$0] } ?? []
    }

    // Grows the window once at launch so every icon is visible, capped to the screen.
    private func fitWindow(toGridHeight gridHeight: CGFloat) {
        guard !fitted, gridHeight > 0 else { return }
        fitted = true
        DispatchQueue.main.async {
            guard let window = NSApp.windows.first(where: { $0.canBecomeMain }),
                  let visible = window.screen?.visibleFrame else { return }
            let chrome = window.frame.height - window.contentLayoutRect.height
            let height = min(gridHeight + chrome, visible.height)
            let top = min(window.frame.maxY, visible.maxY)
            let frame = NSRect(
                x: window.frame.minX, y: max(visible.minY, top - height),
                width: window.frame.width, height: height
            )
            window.setFrame(frame, display: true)
        }
    }
}

struct PaneGrid: View {
    let query: String
    let selection: String?
    let open: (Pane) -> Void
    let onHeight: (CGFloat) -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                ForEach(Pane.Category.allCases, id: \.self) { category in
                    if category != Pane.Category.allCases.first { Divider() }
                    Text(tr(category.rawValue))
                        .font(.headline)
                        .foregroundStyle(.secondary)
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 96))], spacing: 8) {
                        ForEach(allPanes.filter { $0.category == category }) { pane in
                            PaneIcon(pane: pane, query: query, selected: !query.isEmpty && pane.id == selection) { open(pane) }
                        }
                    }
                }
            }
            .padding()
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { onHeight($0) }
        }
        // Darkens the grid so the spotlight on each match stands out.
        .background(Color.black.opacity(query.isEmpty ? 0 : 0.5))
        .animation(.easeOut(duration: 0.15), value: query.isEmpty)
    }
}

struct PaneIcon: View {
    let pane: Pane
    let query: String
    let selected: Bool
    let action: () -> Void

    private var highlighted: Bool { !query.isEmpty && pane.matches(query) }
    private var dimmed: Bool { !query.isEmpty && !pane.matches(query) }

    var body: some View {
        Button(action: action) {
            VStack(spacing: 6) {
                tile
                    // Spotlight centered on the icon, like classic System Preferences.
                    .background {
                        if highlighted {
                            // The match Return opens gets the full spotlight.
                            Circle().fill(.white).frame(width: 84, height: 84).blur(radius: 10)
                                .opacity(selected ? 1 : 0.45)
                        }
                    }
                Text(pane.localizedTitle)
                    .font(.caption)
                    .multilineTextAlignment(.center)
                    .lineLimit(2, reservesSpace: true)
                    // Long translated titles shrink slightly instead of truncating.
                    .minimumScaleFactor(0.8)
            }
            .frame(maxWidth: .infinity)
            .padding(8)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .opacity(dimmed ? 0.4 : 1)
        .animation(.easeOut(duration: 0.15), value: query)
        .animation(.easeOut(duration: 0.15), value: selected)
    }

    @ViewBuilder
    private var tile: some View {
        if let appIcon = pane.appIcon {
            // App icons carry their own margin, so they draw slightly larger than the tiles.
            Image(nsImage: NSWorkspace.shared.icon(forFile: appIcon))
                .resizable()
                .frame(width: 58, height: 58)
                .padding(-5)
        } else {
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .fill(pane.color.gradient)
                .frame(width: 48, height: 48)
                .overlay {
                    Image(systemName: pane.symbol)
                        .font(.system(size: 24, weight: .medium))
                        .foregroundStyle(.white)
                }
                .shadow(color: .black.opacity(0.2), radius: 1.5, y: 1)
        }
    }
}

struct PaneDetail: View {
    let pane: Pane

    var body: some View {
        Group {
            if let content = pane.content {
                content()
            } else {
                Text("Not implemented yet")
                    .font(.title2)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .navigationTitle(pane.localizedTitle)
        // The toolbar's own Back and Forward buttons replace this one.
        .navigationBarBackButtonHidden(true)
    }
}
