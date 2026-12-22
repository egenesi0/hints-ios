//
//  HumView.swift
//  hints
//
//  Hum, the hints mascot. She is always "she".
//  Everything is drawn in code on a 220 × 220 grid: no image files, no libraries.
//
//  HumView(mood: .wave, size: 270, label: "Hum waving hello")
//

import SwiftUI

// MARK: - Moods

enum HumMood: String, CaseIterable, Identifiable, Sendable {
    case idle       // resting: empty screens
    case wave       // onboarding, welcome
    case listening  // a preview is playing
    case curious    // a new clue, or Reveal
    case like       // swipe right
    case pass       // swipe left
    case sleeping   // snooze, or all caught up
    case streak     // Daily Blind result
    case offline    // no connection, or an error

    var id: String { rawValue }
}

// MARK: - View

struct HumView: View {
    var mood: HumMood = .idle
    var size: CGFloat = 120
    /// What VoiceOver reads. Leave it nil when Hum is only decoration.
    var label: String? = nil
    /// Set to false to drop the ground shadow, for example when she sits on a card.
    var showsShadow = true

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var colorScheme
    @State private var start = Date.now

    var body: some View {
        // The canvas is a little larger than the frame, so jumps and hearts aren't clipped.
        let bleed = size * HumArtist.margin / HumArtist.grid

        TimelineView(.animation(minimumInterval: 1.0 / 60.0, paused: reduceMotion)) { timeline in
            let time = max(0, timeline.date.timeIntervalSince(start))
            let artist = HumArtist(
                mood: mood,
                time: reduceMotion ? nil : time,
                isDark: colorScheme == .dark,
                showsShadow: showsShadow
            )
            Canvas { context, canvasSize in
                artist.draw(in: context, width: canvasSize.width)
            }
        }
        .frame(width: size + bleed * 2, height: size + bleed * 2)
        .padding(-bleed)
        .onChange(of: mood) { start = .now }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(label ?? ""))
        .accessibilityAddTraits(.isImage)
        .accessibilityHidden(label == nil)
        .allowsHitTesting(false)
    }
}

// MARK: - Reactions

/// Plays a short reaction, then goes back to the resting mood.
///
///     @State private var hum = HumReactor(resting: .listening)
///     HumView(mood: hum.mood, size: 88, showsShadow: false)
///     hum.react(.like)
@MainActor
@Observable
final class HumReactor {
    private(set) var mood: HumMood
    var resting: HumMood {
        didSet { if task == nil { mood = resting } }
    }

    @ObservationIgnored private var task: Task<Void, Never>?

    init(resting: HumMood = .idle) {
        self.resting = resting
        self.mood = resting
    }

    func react(_ reaction: HumMood, for seconds: Double = 2.6) {
        task?.cancel()
        mood = reaction
        task = Task { [weak self] in
            try? await Task.sleep(for: .seconds(seconds))
            guard !Task.isCancelled, let self else { return }
            self.task = nil
            self.mood = self.resting
        }
    }
}

// MARK: - Drawing

private struct HumArtist {
    static let grid: CGFloat = 220
    static let margin: CGFloat = 24

    let mood: HumMood
    /// Seconds since the mood began. Nil draws a still pose, for Reduce Motion.
    let time: Double?
    let isDark: Bool
    let showsShadow: Bool

    // MARK: Colours

    private let bodyColor = Color(humHex: 0x8FA8FF)
    private let limbColor = Color(humHex: 0x7690EE)
    private let shineColor = Color(humHex: 0xB7C7FF)
    private let inkColor = Color(humHex: 0x0F1222)
    private let blushColor = Color(humHex: 0xFF9FC0)
    private let heartColor = Color(humHex: 0xFF6B9D)
    private var dotColor: Color { Color(humHex: isDark ? 0xDBE3FF : 0x3F55B8) }
    private var headphoneColor: Color { Color(humHex: isDark ? 0xFFFFFF : 0x3F55B8) }

    // MARK: Timing

    /// Value of a looping keyframe track. The first value is the still pose.
    private func loop(_ duration: Double, delay: Double = 0, _ keys: [(at: Double, value: CGFloat)]) -> CGFloat {
        guard let first = keys.first else { return 0 }
        guard let time, time >= delay else { return first.value }
        let progress = ((time - delay) / duration).truncatingRemainder(dividingBy: 1)
        var previous = first
        for key in keys.dropFirst() {
            if progress <= key.at {
                let span = key.at - previous.at
                let x = span > 0 ? (progress - previous.at) / span : 1
                let eased = CGFloat(x * x * (3 - 2 * x))
                return previous.value + (key.value - previous.value) * eased
            }
            previous = key
        }
        return previous.value
    }

    /// Rest → peak → rest.
    private func pulse(_ duration: Double, _ rest: CGFloat, _ peak: CGFloat) -> CGFloat {
        loop(duration, [(0, rest), (0.5, peak), (1, rest)])
    }

    private var jumpDuration: Double? {
        switch mood {
        case .like: 1.1
        case .streak: 1.5
        default: nil
        }
    }

    // MARK: Entry point

    func draw(in base: GraphicsContext, width: CGFloat) {
        var context = base
        let scale = width / (Self.grid + Self.margin * 2)
        context.scaleBy(x: scale, y: scale)
        context.translateBy(x: Self.margin, y: Self.margin)

        if showsShadow { drawShadow(context) }

        var hum = context
        moveBody(&hum)
        drawAntenna(hum)
        drawFeet(hum)
        drawArms(hum, inFront: false)
        hum.fill(ellipse(80, 152, 57, 46, degrees: -9), with: .color(bodyColor))
        hum.fill(ellipse(55, 121, 15, 6.5, degrees: -28), with: .color(shineColor))
        drawFace(hum)
        if mood == .listening { drawHeadphones(hum) }
        drawArms(hum, inFront: true)

        drawEffects(context)
    }

    // MARK: Body

    private func drawShadow(_ base: GraphicsContext) {
        var context = base
        if let jumpDuration {
            let stretch = loop(jumpDuration, [(0, 1.05), (0.45, 0.72), (1, 1.05)])
            scale(&context, x: stretch, y: 1, around: CGPoint(x: 82, y: 212))
        }
        context.opacity = 0.1
        context.fill(ellipse(82, 210, 52, 6), with: .color(isDark ? .white : .black))
    }

    private func moveBody(_ context: inout GraphicsContext) {
        let ground = CGPoint(x: 82, y: 206)
        switch mood {
        case .idle, .wave, .offline:
            let duration = mood == .idle ? 3.0 : mood == .wave ? 2.4 : 2.2
            scale(&context, x: pulse(duration, 1, 1.025), y: pulse(duration, 1, 0.97), around: ground)
        case .sleeping:
            scale(&context, x: pulse(3.6, 1, 1.05), y: pulse(3.6, 1, 0.94), around: ground)
        case .listening:
            let turn = loop(1.6, [(0, -6), (0.25, 0), (0.5, 6), (0.75, 0), (1, -6)])
            let lift = loop(1.6, [(0, 0), (0.25, -6), (0.5, 0), (0.75, -6), (1, 0)])
            rotate(&context, turn, around: ground)
            context.translateBy(x: 0, y: lift)
        case .curious:
            // Tilted in the still pose too, so the mood reads without motion.
            let tilt = time == nil ? -10 : loop(3.6, [(0, 0), (0.15, 0), (0.3, -10), (0.75, -10), (1, 0)])
            rotate(&context, tilt, around: ground)
        case .pass:
            let shake = loop(3, [(0, 0), (0.55, 0), (0.65, -5), (0.75, 5), (0.85, -5), (0.95, 5), (1, 0)])
            rotate(&context, shake, around: ground)
        case .like, .streak:
            guard time != nil, let jumpDuration else { return }
            let keys: [(at: Double, y: CGFloat, w: CGFloat, h: CGFloat)] = [
                (0, 0, 1.07, 0.91), (0.18, -12, 0.96, 1.05), (0.45, -32, 1, 1),
                (0.78, -6, 0.97, 1.04), (1, 0, 1.07, 0.91)
            ]
            context.translateBy(x: 0, y: loop(jumpDuration, keys.map { ($0.at, $0.y) }))
            scale(&context, x: loop(jumpDuration, keys.map { ($0.at, $0.w) }),
                  y: loop(jumpDuration, keys.map { ($0.at, $0.h) }), around: ground)
        }
    }

    private func drawFeet(_ context: GraphicsContext) {
        for x in [48.0, 90.0] {
            let foot = CGRect(x: x, y: 186, width: 24, height: 20)
            context.fill(Path(roundedRect: foot, cornerRadius: 10), with: .color(limbColor))
        }
    }

    private func drawArms(_ base: GraphicsContext, inFront: Bool) {
        let left: Path?
        let right: Path?
        let leftDown = curve((28, 162), (17, 170), (20, 181))
        let rightDown = curve((132, 162), (143, 170), (140, 181))
        switch mood {
        case .wave:
            left = curve((29, 154), (13, 144), (9, 124)); right = rightDown
        case .curious:
            left = leftDown; right = curve((130, 172), (122, 186), (106, 180))
        case .like:
            left = curve((29, 152), (14, 142), (10, 124)); right = curve((131, 156), (148, 156), (160, 166))
        case .streak:
            left = curve((28, 160), (10, 166), (24, 182)); right = curve((131, 156), (148, 156), (160, 166))
        default:
            left = leftDown; right = rightDown
        }

        var context = base
        if mood == .wave, !inFront {
            rotate(&context, pulse(0.6, 0, -24), around: CGPoint(x: 29, y: 154))
        }
        // The left arm goes behind the body, the right one in front.
        if let arm = inFront ? right : left {
            context.stroke(arm, with: .color(limbColor), style: line(11))
        }
    }

    // MARK: Antenna and dot

    private func drawAntenna(_ base: GraphicsContext) {
        var context = base
        let sway: Double? = switch mood {
        case .idle: 3
        case .wave: 2.4
        case .listening: 0.8
        case .curious: 3.6
        case .like: 0.55
        case .pass: 4
        case .streak: 0.75
        case .offline: 1.4
        case .sleeping: nil
        }
        if let sway, time != nil {
            rotate(&context, pulse(sway, -3, 5), around: CGPoint(x: 126, y: 158))
        }

        let stem = Path { path in
            path.move(to: CGPoint(x: 126, y: 158))
            switch mood {
            case .sleeping: // drooping
                path.addLine(to: CGPoint(x: 126, y: 82))
                path.addCurve(to: CGPoint(x: 172, y: 106), control1: CGPoint(x: 140, y: 76), control2: CGPoint(x: 164, y: 84))
                path.addCurve(to: CGPoint(x: 166, y: 141), control1: CGPoint(x: 177, y: 121), control2: CGPoint(x: 172, y: 132))
            case .offline: // bent
                path.addLine(to: CGPoint(x: 126, y: 96))
                path.addLine(to: CGPoint(x: 138, y: 74))
                path.addLine(to: CGPoint(x: 128, y: 54))
                path.addCurve(to: CGPoint(x: 180, y: 84), control1: CGPoint(x: 152, y: 46), control2: CGPoint(x: 178, y: 62))
                path.addCurve(to: CGPoint(x: 158, y: 116), control1: CGPoint(x: 181, y: 100), control2: CGPoint(x: 168, y: 108))
            default:
                path.addLine(to: CGPoint(x: 126, y: 42))
                path.addCurve(to: CGPoint(x: 180, y: 84), control1: CGPoint(x: 156, y: 42), control2: CGPoint(x: 180, y: 60))
                path.addCurve(to: CGPoint(x: 154, y: 121), control1: CGPoint(x: 180, y: 104), control2: CGPoint(x: 164, y: 110))
            }
        }
        context.stroke(stem, with: .color(bodyColor), style: line(16))
        drawDot(context)
    }

    /// The question mark's dot shows how she feels.
    private func drawDot(_ base: GraphicsContext) {
        var context = base
        switch mood {
        case .sleeping, .offline:
            break // asleep: no dot. Offline: it fell off, see drawEffects.
        case .like:
            context.translateBy(x: 156, y: 146)
            let beat = loop(0.55, [(0, 1), (0.3, 1.25), (1, 1)])
            context.scaleBy(x: beat, y: beat)
            context.fill(heart, with: .color(heartColor))
        case .streak:
            context.translateBy(x: 156, y: 146)
            let beat = loop(0.75, [(0, 1), (0.3, 1.25), (1, 1)])
            scale(&context, x: beat, y: beat, around: CGPoint(x: 0, y: 10))
            context.fill(flame, with: .color(Color(humHex: 0xFF9F0A)))
            context.fill(ellipse(0, 7, 5, 5), with: .color(Color(humHex: 0xFFE08A)))
        case .curious:
            let pop = loop(3.6, [(0, 0), (0.15, 0), (0.28, -24), (0.4, -12), (0.75, -12), (1, 0)])
            context.fill(ellipse(154, 146 + pop, 10, 10), with: .color(dotColor))
        case .idle, .wave, .listening, .pass:
            let bob = pulse(mood == .listening ? 0.8 : 1.5, 0, -7)
            context.fill(ellipse(154, 146 + bob, 10, 10), with: .color(dotColor))
        }
    }

    // MARK: Face

    private func drawFace(_ context: GraphicsContext) {
        var cheeks = context
        cheeks.opacity = 0.75
        for x in [43.0, 117.0] {
            cheeks.fill(ellipse(x, 162, 8.5, 5.5), with: .color(blushColor))
        }
        drawEyes(context)
        drawMouth(context)
    }

    private func drawEyes(_ base: GraphicsContext) {
        var context = base
        let ink = GraphicsContext.Shading.color(inkColor)
        let white = GraphicsContext.Shading.color(.white)

        switch mood {
        case .idle, .wave:
            let blink = loop(4.2, [(0, 1), (0.92, 1), (0.96, 0.08), (1, 1)])
            scale(&context, x: 1, y: blink, around: CGPoint(x: 80, y: 146))
            for x in [60.0, 100.0] {
                context.fill(ellipse(x, 146, 8, 11), with: ink)
                context.fill(ellipse(x + 2.8, 141.5, 3, 3), with: white)
            }
        case .curious:
            context.fill(ellipse(58, 146, 8, 10), with: ink)
            context.fill(ellipse(61, 141, 3, 3), with: white)
            context.fill(ellipse(101, 143, 10.5, 14), with: ink)
            context.fill(ellipse(105, 137, 4, 4), with: white)
            context.stroke(curve((92, 122), (101, 116), (111, 121)), with: ink, style: line(4.5))
        case .like, .streak:
            for x in [60.0, 100.0] {
                context.stroke(curve((x - 9, 149), (x, 135), (x + 9, 149)), with: ink, style: line(5.5))
            }
        case .listening, .sleeping:
            for x in [60.0, 100.0] {
                context.stroke(curve((x - 9, 145), (x, 153), (x + 9, 145)), with: ink, style: line(5.5))
            }
        case .pass:
            for x in [60.0, 100.0] {
                context.fill(ellipse(x - 3, 148, 7, 7.5), with: ink)
                context.stroke(segments([(x - 12, 141), (x + 9, 141)]), with: ink, style: line(5))
            }
        case .offline:
            for x in [60.0, 100.0] {
                context.stroke(segments([(x - 7, 139), (x + 7, 153)]), with: ink, style: line(5))
                context.stroke(segments([(x + 7, 139), (x - 7, 153)]), with: ink, style: line(5))
            }
        }
    }

    private func drawMouth(_ context: GraphicsContext) {
        let ink = GraphicsContext.Shading.color(inkColor)
        switch mood {
        case .idle, .listening:
            context.stroke(curve((72, 160), (80, 169), (88, 160)), with: ink, style: line(4.5))
        case .wave, .like, .streak:
            let mouth = Path { path in
                path.move(to: CGPoint(x: 69, y: 159))
                path.addLine(to: CGPoint(x: 91, y: 159))
                path.addCurve(to: CGPoint(x: 69, y: 159), control1: CGPoint(x: 91, y: 173), control2: CGPoint(x: 69, y: 173))
                path.closeSubpath()
            }
            let tongue = Path { path in
                path.move(to: CGPoint(x: 74, y: 167.5))
                path.addQuadCurve(to: CGPoint(x: 86, y: 167.5), control: CGPoint(x: 80, y: 162.5))
                path.addQuadCurve(to: CGPoint(x: 74, y: 167.5), control: CGPoint(x: 80, y: 171.5))
            }
            context.fill(mouth, with: ink)
            context.stroke(mouth, with: ink, style: line(4))
            context.fill(tongue, with: .color(blushColor))
        case .curious:
            context.fill(ellipse(79, 165, 5, 6), with: ink)
        case .sleeping:
            context.fill(ellipse(80, 163, 4, 3.5), with: ink)
        case .pass:
            context.stroke(curve((69, 166), (78, 161), (87, 165)), with: ink, style: line(4.5))
        case .offline:
            let wave = Path { path in
                path.move(to: CGPoint(x: 66, y: 165))
                path.addQuadCurve(to: CGPoint(x: 75.4, y: 165), control: CGPoint(x: 70.7, y: 159))
                path.addQuadCurve(to: CGPoint(x: 84.8, y: 165), control: CGPoint(x: 80.1, y: 171))
                path.addQuadCurve(to: CGPoint(x: 94.2, y: 165), control: CGPoint(x: 89.5, y: 159))
            }
            context.stroke(wave, with: ink, style: line(4.5))
        }
    }

    // MARK: Props and effects

    private func drawHeadphones(_ context: GraphicsContext) {
        let band = Path { path in
            path.move(to: CGPoint(x: 25, y: 148))
            path.addCurve(to: CGPoint(x: 135, y: 148), control1: CGPoint(x: 25, y: 82), control2: CGPoint(x: 135, y: 82))
        }
        context.stroke(band, with: .color(headphoneColor), style: line(8))
        for x in [13.0, 127.0] {
            let cup = CGRect(x: x, y: 130, width: 20, height: 38)
            context.fill(Path(roundedRect: cup, cornerRadius: 10), with: .color(headphoneColor))
        }
    }

    /// Things that float around her and don't move with her body.
    private func drawEffects(_ context: GraphicsContext) {
        switch mood {
        case .like:
            let spots: [(CGFloat, CGFloat)] = [(22, 92), (74, 72), (196, 70)]
            for (index, spot) in spots.enumerated() {
                rising(context, duration: 1.65, index: index) { layer in
                    layer.translateBy(x: spot.0, y: spot.1)
                    layer.fill(heart, with: .color(heartColor))
                }
            }
        case .sleeping:
            for (index, letter) in [CGFloat(17), 23, 29].enumerated() {
                rising(context, duration: 3.6, index: index) { layer in
                    let width = letter * 0.6
                    let z = segments([(182, 84), (182 + width, 84), (182, 84 + letter * 0.7), (182 + width, 84 + letter * 0.7)])
                    layer.stroke(z, with: .color(dotColor), style: line(4.5))
                }
            }
        case .offline:
            context.fill(ellipse(166 + pulse(2.2, 0, 16), 199, 10, 10), with: .color(dotColor))
        default:
            break
        }
    }

    /// Floats up and fades out, one of three after another.
    private func rising(_ base: GraphicsContext, duration: Double, index: Int, draw: (inout GraphicsContext) -> Void) {
        var layer = base
        if let time {
            let delay = Double(index) * duration / 3
            guard time >= delay else { return }
            let progress = ((time - delay) / duration).truncatingRemainder(dividingBy: 1)
            let eased = CGFloat(1 - (1 - progress) * (1 - progress))
            layer.opacity = progress < 0.25 ? progress / 0.25 : 1 - (progress - 0.25) / 0.75
            layer.translateBy(x: 12 * eased, y: 12 - 44 * eased)
        } else if index > 0 {
            return // one is enough in the still pose
        }
        draw(&layer)
    }

    // MARK: Shapes

    private var heart: Path {
        Path { path in
            path.move(to: CGPoint(x: 0, y: 8))
            path.addCurve(to: CGPoint(x: -4, y: -12), control1: CGPoint(x: -14, y: -1), control2: CGPoint(x: -10, y: -12))
            path.addCurve(to: CGPoint(x: 0, y: -8), control1: CGPoint(x: -1.5, y: -12), control2: CGPoint(x: 0, y: -10))
            path.addCurve(to: CGPoint(x: 4, y: -12), control1: CGPoint(x: 0, y: -10), control2: CGPoint(x: 1.5, y: -12))
            path.addCurve(to: CGPoint(x: 0, y: 8), control1: CGPoint(x: 10, y: -12), control2: CGPoint(x: 14, y: -1))
        }
    }

    private var flame: Path {
        Path { path in
            path.move(to: CGPoint(x: 0, y: -19))
            path.addCurve(to: CGPoint(x: 12, y: 4), control1: CGPoint(x: 3, y: -10), control2: CGPoint(x: 12, y: -6))
            path.addCurve(to: CGPoint(x: 0, y: 16), control1: CGPoint(x: 12, y: 10.6), control2: CGPoint(x: 6.6, y: 16))
            path.addCurve(to: CGPoint(x: -12, y: 4), control1: CGPoint(x: -6.6, y: 16), control2: CGPoint(x: -12, y: 10.6))
            path.addCurve(to: CGPoint(x: -6, y: -9), control1: CGPoint(x: -12, y: -2), control2: CGPoint(x: -8, y: -5))
            path.addCurve(to: CGPoint(x: -1, y: -4), control1: CGPoint(x: -5, y: -5), control2: CGPoint(x: -3, y: -4))
            path.addCurve(to: CGPoint(x: 0, y: -19), control1: CGPoint(x: -3, y: -10), control2: CGPoint(x: -2, y: -15))
        }
    }

    private func ellipse(_ x: CGFloat, _ y: CGFloat, _ radiusX: CGFloat, _ radiusY: CGFloat, degrees: CGFloat = 0) -> Path {
        let rect = CGRect(x: -radiusX, y: -radiusY, width: radiusX * 2, height: radiusY * 2)
        return Path(ellipseIn: rect)
            .applying(CGAffineTransform(rotationAngle: degrees * .pi / 180))
            .applying(CGAffineTransform(translationX: x, y: y))
    }

    private func curve(_ from: (CGFloat, CGFloat), _ control: (CGFloat, CGFloat), _ to: (CGFloat, CGFloat)) -> Path {
        Path { path in
            path.move(to: CGPoint(x: from.0, y: from.1))
            path.addQuadCurve(to: CGPoint(x: to.0, y: to.1), control: CGPoint(x: control.0, y: control.1))
        }
    }

    private func segments(_ points: [(CGFloat, CGFloat)]) -> Path {
        Path { path in
            for (index, point) in points.enumerated() {
                let position = CGPoint(x: point.0, y: point.1)
                if index == 0 { path.move(to: position) } else { path.addLine(to: position) }
            }
        }
    }

    private func line(_ width: CGFloat) -> StrokeStyle {
        StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round)
    }

    // MARK: Transforms

    private func rotate(_ context: inout GraphicsContext, _ degrees: CGFloat, around point: CGPoint) {
        context.translateBy(x: point.x, y: point.y)
        context.rotate(by: .degrees(Double(degrees)))
        context.translateBy(x: -point.x, y: -point.y)
    }

    private func scale(_ context: inout GraphicsContext, x: CGFloat, y: CGFloat, around point: CGPoint) {
        context.translateBy(x: point.x, y: point.y)
        context.scaleBy(x: x, y: y)
        context.translateBy(x: -point.x, y: -point.y)
    }
}

private extension Color {
    init(humHex hex: UInt32) {
        self.init(
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255
        )
    }
}

// MARK: - Previews

#Preview("All moods") {
    ScrollView {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 150))], spacing: 24) {
            ForEach(HumMood.allCases) { mood in
                VStack {
                    HumView(mood: mood, size: 130)
                    Text(mood.rawValue).font(.footnote).foregroundStyle(.secondary)
                }
            }
        }
        .padding()
    }
}

#Preview("Reactions") {
    @Previewable @State var hum = HumReactor(resting: .listening)
    VStack(spacing: 32) {
        HumView(mood: hum.mood, size: 200)
        HStack {
            Button("Pass") { hum.react(.pass) }
            Button("Later") { hum.react(.sleeping) }
            Button("Clue") { hum.react(.curious) }
            Button("Like") { hum.react(.like) }
        }
        .buttonStyle(.bordered)
    }
}
