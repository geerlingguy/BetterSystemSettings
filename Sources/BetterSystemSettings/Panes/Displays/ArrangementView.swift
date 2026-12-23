import SwiftUI

// Draggable picture of how the displays sit next to each other.
struct ArrangementView: View {
    let displays: [Display.Info]
    let changed: () -> Void

    @ViewState private var drag: (id: CGDirectDisplayID, offset: CGSize)?
    // How far the menu bar strip has been dragged off the main display.
    @ViewState private var menuBar = CGSize.zero

    private static let space = "arrangement"

    var body: some View {
        GeometryReader { geometry in
            let layout = Layout(displays: displays, size: geometry.size)
            ZStack {
                ForEach(displays) { display in
                    let frame = layout.frame(placed(display, drag?.id == display.id ? drag?.offset : nil, layout))
                    tile(display, layout)
                        .frame(width: frame.width, height: frame.height)
                        .gesture(
                            DragGesture(coordinateSpace: .named(Self.space))
                                .onChanged { drag = (display.id, $0.translation) }
                                .onEnded { drop(display, $0.translation, layout) }
                        )
                        .position(x: frame.midX, y: frame.midY)
                        .zIndex(drag?.id == display.id || (display.isMain && menuBar != .zero) ? 1 : 0)
                }
            }
            .frame(width: geometry.size.width, height: geometry.size.height)
            .coordinateSpace(.named(Self.space))
        }
    }

    private func tile(_ display: Display.Info, _ layout: Layout) -> some View {
        RoundedRectangle(cornerRadius: 4)
            .fill(Color.blue.opacity(0.8))
            .strokeBorder(.white.opacity(0.6))
            .overlay {
                Text(display.name)
                    .font(.caption)
                    .foregroundStyle(.white)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 4)
            }
            .overlay(alignment: .top) {
                if display.isMain { menuBarStrip(layout) }
            }
    }

    // Dropping the strip on another display makes that one the main display.
    private func menuBarStrip(_ layout: Layout) -> some View {
        Rectangle()
            .fill(.white)
            .frame(height: 8)
            .offset(menuBar)
            .gesture(
                DragGesture(coordinateSpace: .named(Self.space))
                    .onChanged { menuBar = $0.translation }
                    .onEnded { value in
                        menuBar = .zero
                        guard let target = displays.first(where: {
                            !$0.isMain && layout.frame($0.bounds).contains(value.location)
                        }) else { return }
                        Display.setMain(target.id)
                        changed()
                    }
            )
    }

    // Where a display sits, in screen points, while dragged by an offset in view points.
    private func placed(_ display: Display.Info, _ offset: CGSize?, _ layout: Layout) -> CGRect {
        guard let offset else { return display.bounds }
        let moved = display.bounds.offsetBy(dx: offset.width / layout.scale, dy: offset.height / layout.scale)
        let others = displays.filter { $0.id != display.id }.map(\.bounds)
        return Display.snap(moved, to: others, alignWithin: 8 / layout.scale)
    }

    private func drop(_ display: Display.Info, _ offset: CGSize, _ layout: Layout) {
        var origins = Dictionary(uniqueKeysWithValues: displays.map { ($0.id, $0.bounds.origin) })
        origins[display.id] = placed(display, offset, layout).origin
        drag = nil
        Display.arrange(origins)
        changed()
    }

    // Maps screen points onto the view, centered with room to drag a display to any side.
    private struct Layout {
        let scale: CGFloat
        let shift: CGSize

        init(displays: [Display.Info], size: CGSize) {
            let union = displays.reduce(CGRect.null) { $0.union($1.bounds) }
            scale = min(size.width / max(union.width, 1), size.height / max(union.height, 1)) * 0.6
            shift = CGSize(width: size.width / 2 - union.midX * scale, height: size.height / 2 - union.midY * scale)
        }

        func frame(_ rect: CGRect) -> CGRect {
            CGRect(
                x: rect.minX * scale + shift.width, y: rect.minY * scale + shift.height,
                width: rect.width * scale, height: rect.height * scale
            )
        }
    }
}
