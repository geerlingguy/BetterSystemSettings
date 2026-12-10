import SwiftUI

enum TrackpadGesture {
    case point, click, tap, secondaryClick, lookUp
    case scroll, zoom, smartZoom, rotate
    case swipePages, swipeApps, notificationCenter, missionControl, appExpose, showDesktop, drag
}

// Looping illustration of a gesture: fingers on a trackpad beside its effect on a screen.
struct TrackpadPreview: View {
    let gesture: TrackpadGesture
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static let period = 2.6

    var body: some View {
        TimelineView(.animation(paused: reduceMotion)) { context in
            let seconds = context.date.timeIntervalSinceReferenceDate
            // Reduce Motion holds the frame where the gesture has taken effect.
            let time = reduceMotion ? 0.7 : seconds.truncatingRemainder(dividingBy: Self.period) / Self.period
            HStack(spacing: 12) {
                pad(time)
                screen(time)
            }
        }
    }

    // MARK: Timing

    // 0 to 1 while the fingers move, then held.
    private func progress(_ time: Double) -> Double {
        let x = min(max((time - 0.15) / 0.45, 0), 1)
        return x * x * (3 - 2 * x)
    }

    // Fingers and effects fade out before the loop restarts.
    private func presence(_ time: Double) -> Double {
        min(time / 0.08, 1) * min(max((0.97 - time) / 0.1, 0), 1)
    }

    private func pressed(_ time: Double) -> Bool {
        switch gesture {
        case .click, .secondaryClick: (0.3...0.6).contains(time)
        case .tap, .lookUp: (0.3...0.4).contains(time)
        case .smartZoom: (0.25...0.32).contains(time) || (0.4...0.47).contains(time)
        default: false
        }
    }

    // How far a press-triggered effect has appeared.
    private func response(_ time: Double) -> Double {
        let start = gesture == .smartZoom ? 0.47 : 0.33
        let x = min(max((time - start) / 0.15, 0), 1)
        return x * x * (3 - 2 * x)
    }

    // MARK: Trackpad

    // Finger positions in the unit square.
    private func fingers(_ p: Double) -> [CGPoint] {
        func row(_ count: Int, _ center: CGPoint) -> [CGPoint] {
            (0..<count).map { CGPoint(x: center.x + (Double($0) - Double(count - 1) / 2) * 0.13, y: center.y) }
        }
        switch gesture {
        case .point: return [CGPoint(x: 0.35 + 0.3 * p, y: 0.62 - 0.24 * p)]
        case .click, .tap: return [CGPoint(x: 0.5, y: 0.5)]
        case .secondaryClick, .smartZoom: return row(2, CGPoint(x: 0.5, y: 0.5))
        case .lookUp: return row(3, CGPoint(x: 0.5, y: 0.5))
        case .scroll: return row(2, CGPoint(x: 0.5, y: 0.68 - 0.36 * p))
        case .zoom:
            let spread = 0.08 + 0.2 * p
            return [CGPoint(x: 0.5 - spread, y: 0.5 + spread), CGPoint(x: 0.5 + spread, y: 0.5 - spread)]
        case .rotate:
            let angle = -0.5 + 1.2 * p
            return [CGPoint(x: 0.5 - 0.17 * cos(angle), y: 0.5 - 0.17 * sin(angle)),
                    CGPoint(x: 0.5 + 0.17 * cos(angle), y: 0.5 + 0.17 * sin(angle))]
        case .swipePages: return row(2, CGPoint(x: 0.32 + 0.36 * p, y: 0.5))
        case .swipeApps: return row(3, CGPoint(x: 0.66 - 0.32 * p, y: 0.5))
        case .notificationCenter: return row(2, CGPoint(x: 0.98 - 0.4 * p, y: 0.5))
        case .missionControl: return row(3, CGPoint(x: 0.5, y: 0.7 - 0.38 * p))
        case .appExpose: return row(3, CGPoint(x: 0.5, y: 0.32 + 0.38 * p))
        case .showDesktop:
            let spread = 0.07 + 0.17 * p
            return [CGPoint(x: 0.5 - spread, y: 0.5 + spread)] + (0..<3).map {
                CGPoint(x: 0.5 + spread * (0.2 + 0.5 * Double($0)), y: 0.5 - spread * (1.1 - 0.35 * Double($0)))
            }
        case .drag: return row(3, CGPoint(x: 0.36 + 0.28 * p, y: 0.56 - 0.12 * p))
        }
    }

    private func pad(_ time: Double) -> some View {
        GeometryReader { proxy in
            let width = min(proxy.size.width * 0.5, proxy.size.height * 1.05)
            let height = width * 0.72
            let down = pressed(time)
            ZStack {
                RoundedRectangle(cornerRadius: 10).stroke(.primary.opacity(0.8), lineWidth: 2)
                ForEach(Array(fingers(progress(time)).enumerated()), id: \.offset) { _, finger in
                    Circle()
                        .fill(Color.accentColor.opacity(down ? 0.95 : 0.55))
                        .frame(width: down ? 15 : 12, height: down ? 15 : 12)
                        .position(x: finger.x * width, y: finger.y * height)
                        .opacity(presence(time))
                }
            }
            .frame(width: width, height: height)
            .clipShape(RoundedRectangle(cornerRadius: 10))
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .background(.quaternary.opacity(0.5), in: RoundedRectangle(cornerRadius: 12))
    }

    // MARK: Screen

    private func screen(_ time: Double) -> some View {
        let p = progress(time) * (presence(time) > 0.99 || time < 0.5 ? 1 : presence(time))
        let r = response(time) * (time < 0.5 ? 1 : presence(time))
        return GeometryReader { proxy in
            let size = proxy.size
            ZStack {
                LinearGradient(colors: [.indigo, .blue.opacity(0.8)], startPoint: .top, endPoint: .bottom)
                // The neighboring Space that a swipe between applications reveals.
                if gesture == .swipeApps {
                    LinearGradient(colors: [.teal, .green.opacity(0.7)], startPoint: .top, endPoint: .bottom)
                        .offset(x: size.width * (1 - p))
                }
                windows(p, r, size).offset(x: gesture == .swipeApps ? -size.width * p : 0)
                if gesture == .notificationCenter {
                    RoundedRectangle(cornerRadius: 6).fill(.white.opacity(0.85))
                        .overlay(lines(4).padding(8))
                        .frame(width: size.width * 0.3, height: size.height * 0.8)
                        .offset(x: size.width * (0.33 + 0.4 * (1 - p)))
                }
            }
            .frame(width: size.width, height: size.height)
        }
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }

    @ViewBuilder
    private func windows(_ p: Double, _ r: Double, _ size: CGSize) -> some View {
        let width = size.width * 0.56
        let height = size.height * 0.62
        // Mission Control, App Exposé, and Show Desktop move the windows themselves.
        let shrink = gesture == .missionControl || gesture == .appExpose ? 1 - 0.45 * p : 1
        let scatter = gesture == .showDesktop ? p : 0
        let dragged = gesture == .drag ? CGSize(width: size.width * 0.16 * p, height: -size.height * 0.1 * p) : .zero
        ForEach(0..<3, id: \.self) { index in
            let side = Double(index - 1)
            // The two extra windows only show up once the gesture spreads them out.
            let visible = index == 1 ? 1 : (gesture == .missionControl || gesture == .appExpose ? p : gesture == .showDesktop ? 1 - p : 0)
            window(index == 1 ? p : 0, index == 1 ? r : 0, CGSize(width: width, height: height))
                .scaleEffect(shrink)
                .offset(x: side * size.width * (0.3 * (1 - shrink) / 0.45 + 0.75 * scatter) + dragged.width,
                        y: (index == 1 ? -1 : 1) * size.height * 0.75 * scatter * (index == 1 ? 1 : 0.4) + dragged.height)
                .opacity(visible)
        }
    }

    private func window(_ p: Double, _ r: Double, _ size: CGSize) -> some View {
        let scale = gesture == .zoom ? 1 + 0.6 * p : gesture == .smartZoom ? 1 + 0.6 * r : 1
        let scroll = gesture == .scroll ? -size.height * 0.45 * p : 0
        let page = gesture == .swipePages ? size.width * p : 0
        return ZStack {
            RoundedRectangle(cornerRadius: 6).fill(.white.opacity(0.92))
            // The previous page slides in from the left on a two-finger swipe.
            if gesture == .swipePages {
                lines(6).padding(10).offset(x: page - size.width)
            }
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 6) {
                    RoundedRectangle(cornerRadius: 4).fill(.purple.gradient)
                        .frame(width: size.height * 0.34, height: size.height * 0.34)
                        .rotationEffect(.degrees(gesture == .rotate ? 70 * p : 0))
                    lines(3)
                }
                lines(5)
            }
            .padding(10)
            .scaleEffect(scale, anchor: .topLeading)
            .offset(x: page, y: scroll)
            if gesture == .click || gesture == .tap {
                RoundedRectangle(cornerRadius: 4).stroke(Color.accentColor, lineWidth: 2)
                    .frame(width: size.height * 0.34 + 6, height: size.height * 0.34 + 6)
                    .position(x: 10 + size.height * 0.17, y: 10 + size.height * 0.17)
                    .opacity(r)
            }
            if gesture == .secondaryClick || gesture == .lookUp {
                RoundedRectangle(cornerRadius: 5).fill(.black.opacity(0.75))
                    .overlay(lines(gesture == .lookUp ? 2 : 4, color: .white).padding(6))
                    .frame(width: size.width * 0.42, height: size.height * (gesture == .lookUp ? 0.3 : 0.55))
                    .position(x: size.width * 0.66, y: size.height * 0.62)
                    .scaleEffect(0.8 + 0.2 * r)
                    .opacity(r)
            }
            if gesture == .point {
                Image(systemName: "cursorarrow")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(.black)
                    .position(x: size.width * (0.3 + 0.4 * p), y: size.height * (0.7 - 0.35 * p))
            }
        }
        .frame(width: size.width, height: size.height)
        .clipShape(RoundedRectangle(cornerRadius: 6))
        .shadow(color: .black.opacity(0.25), radius: 3, y: 1)
    }

    // Stand-in for lines of text.
    private func lines(_ count: Int, color: Color = .gray) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            ForEach(0..<count, id: \.self) { index in
                Capsule().fill(color.opacity(0.55)).frame(height: 3)
                    .frame(maxWidth: index == count - 1 ? 40 : .infinity, alignment: .leading)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}
