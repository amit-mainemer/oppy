import SwiftUI

enum RobotRenderer {
    static let shadowRows = 3
    static var rows: Int { RobotSprite.height + shadowRows }

    static func draw(_ ctx: GraphicsContext, cell s: CGFloat, mood: Mood, t: Double, level: Float) {
        let bob = bobOffset(mood: mood, t: t, level: level)
        drawShadow(ctx, cell: s, lift: bob)
        let dy = (-bob * s).rounded()
        for (y, row) in RobotSprite.grid.enumerated() {
            for (x, px) in row.enumerated() {
                guard let color = RobotSprite.Palette.color(px) else { continue }
                fill(ctx, x, y, s, dy, color)
            }
        }
        let (cells, color) = eyes(mood: mood, t: t)
        cells.forEach { fill(ctx, $0.0, $0.1, s, dy, color) }
        if mood == .listening { drawEqualizer(ctx, cell: s, dy: dy, t: t, level: level) }
        if mood.isBusy || mood == .listening || Int(t * 1.6) % 2 == 0 {
            RobotSprite.chestCursor.forEach { fill(ctx, $0.0, $0.1, s, dy, RobotSprite.Palette.chest) }
        }
    }

    private static func fill(_ ctx: GraphicsContext, _ x: Int, _ y: Int, _ s: CGFloat, _ dy: CGFloat, _ c: Color) {
        ctx.fill(Path(CGRect(x: CGFloat(x) * s, y: CGFloat(y) * s + dy, width: s + 0.3, height: s + 0.3)), with: .color(c))
    }

    private static func bobOffset(mood: Mood, t: Double, level: Float) -> CGFloat {
        switch mood {
        case .idle: return CGFloat(sin(t * 1.6) * 0.6 + 0.6)
        case .listening: return CGFloat(level) * 2.0 + CGFloat(sin(t * 4) * 0.3 + 0.5)
        case .transcribing, .thinking: return CGFloat(sin(t * 3.2) * 0.8 + 1)
        case .working: return CGFloat(abs(sin(t * 6)) * 1.0)
        case .asking: return 1
        case .success: return CGFloat(abs(sin(t * 5)) * 1.6)
        case .error: return 0
        }
    }

    private static func drawShadow(_ ctx: GraphicsContext, cell s: CGFloat, lift: CGFloat) {
        let w = (10 - lift * 1.2) * s
        let rect = CGRect(x: (CGFloat(RobotSprite.width) * s - w) / 2, y: CGFloat(RobotSprite.height) * s + s * 0.6,
                          width: w, height: s * 1.4)
        ctx.fill(Path(roundedRect: rect, cornerRadius: s * 0.7), with: .color(RobotSprite.Palette.shadow))
    }

    private static func eyes(mood: Mood, t: Double) -> (RobotSprite.Cells, Color) {
        typealias E = RobotSprite.Eyes
        let p = RobotSprite.Palette.self
        let blinking = t.truncatingRemainder(dividingBy: 3.7) < 0.13
        switch mood {
        case .idle: return (E.closed, p.eye)
        case .listening: return (blinking ? E.blink : E.open(), p.listen)
        case .transcribing, .thinking:
            let dx = Int((sin(t * 2.4) * 1.4).rounded())
            return (E.open(dx: dx, leftTop: 12, rightTop: 12, rows: 2), p.eye)
        case .working: return (E.focus, p.listen)
        case .asking: return (E.open(leftTop: 12, rightTop: 13), p.ask)
        case .success: return (E.happy, p.happy)
        case .error: return (E.error, p.error)
        }
    }

    private static func drawEqualizer(_ ctx: GraphicsContext, cell s: CGFloat, dy: CGFloat, t: Double, level: Float) {
        for (i, x) in RobotSprite.eqColumns.enumerated() {
            let wave = (sin(t * 9 + Double(i) * 1.3) + 1) / 2
            let h = 1 + Int((Double(level) * 2.2 * wave).rounded())
            for r in 0..<min(h, 3) {
                fill(ctx, x, RobotSprite.eqBaseRow - r, s, dy, RobotSprite.Palette.listen.opacity(0.85))
            }
        }
    }
}

struct RobotView: View {
    @ObservedObject var controller: AppController
    var scale: Double

    private var cell: CGFloat { 2.4 * CGFloat(scale) }

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30)) { tl in
            let t = tl.date.timeIntervalSinceReferenceDate
            Canvas { ctx, _ in
                RobotRenderer.draw(ctx, cell: cell, mood: controller.mood, t: t, level: controller.level)
            }
        }
        .frame(width: CGFloat(RobotSprite.width) * cell, height: CGFloat(RobotRenderer.rows) * cell)
    }
}

struct RobotIcon: View {
    var size: CGFloat

    var body: some View {
        let cell = size * 0.78 / CGFloat(RobotRenderer.rows)
        ZStack {
            RoundedRectangle(cornerRadius: size * 0.22).fill(Color(hex: 0x14162B))
            Canvas { ctx, _ in RobotRenderer.draw(ctx, cell: cell, mood: .idle, t: 0, level: 0) }
                .frame(width: CGFloat(RobotSprite.width) * cell, height: CGFloat(RobotRenderer.rows) * cell)
        }
        .frame(width: size, height: size)
    }
}
