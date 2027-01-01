import SwiftUI

enum RobotRenderer {
    static let shadowRows = 4
    static var rows: Int { RobotSprite.height + shadowRows }
    private typealias P = RobotSprite.Palette
    private typealias L = RobotSprite.Layout

    // Draws in sprite cells, offset by the current bob.
    private struct Pen {
        let ctx: GraphicsContext
        let s: CGFloat
        let dy: CGFloat

        func rect(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ c: Color) {
            ctx.fill(Path(CGRect(x: x * s, y: y * s + dy, width: w * s, height: h * s)), with: .color(c))
        }
    }

    static func draw(_ ctx: GraphicsContext, cell s: CGFloat, mood: Mood, t: Double, level: Float) {
        let bob = bobOffset(mood: mood, t: t, level: level)
        drawShadow(ctx, cell: s, lift: bob)
        // Half-point steps stay crisp on Retina.
        let pen = Pen(ctx: ctx, s: s, dy: (-bob * s * 2).rounded() / 2)
        ctx.draw(RobotSprite.body, in: CGRect(x: 0, y: pen.dy, width: CGFloat(RobotSprite.width) * s,
                                              height: CGFloat(RobotSprite.height) * s))
        drawRoller(pen, spinning: mood == .working, t: t)
        drawLights(pen, mood: mood, t: t, level: level)
        drawBeacon(pen, mood: mood, t: t, level: level)
        drawEyes(pen, mood: mood, t: t, level: level)
    }

    static func accent(_ mood: Mood) -> Color {
        switch mood {
        case .idle, .transcribing, .thinking: return P.eye
        case .listening, .working: return P.listen
        case .asking: return P.ask
        case .success: return P.happy
        case .error: return P.error
        }
    }

    private static func bobOffset(mood: Mood, t: Double, level: Float) -> CGFloat {
        switch mood {
        case .idle: return CGFloat(sin(t * 1.6) + 1)
        case .listening: return CGFloat(level) * 2 + 1
        case .transcribing, .thinking: return CGFloat(sin(t * 2.6) + 1)
        case .working: return CGFloat(abs(sin(t * 8)))
        case .asking: return 1
        case .success: return CGFloat(abs(sin(t * 5)) * 3)
        case .error: return 0
        }
    }

    private static func drawShadow(_ ctx: GraphicsContext, cell s: CGFloat, lift: CGFloat) {
        let w = (40 - lift * 2) * s
        let rect = CGRect(x: (CGFloat(RobotSprite.width) * s - w) / 2, y: (CGFloat(RobotSprite.height) + 0.5) * s,
                          width: w, height: 3 * s)
        ctx.fill(Path(roundedRect: rect, cornerRadius: 1.5 * s), with: .color(P.shadow))
    }

    private static func drawRoller(_ pen: Pen, spinning: Bool, t: Double) {
        let shift = spinning ? Int(t * 14) % L.ribSpacing : 0
        for x in stride(from: L.ribs.lowerBound + shift, through: L.ribs.upperBound, by: L.ribSpacing) {
            pen.rect(CGFloat(x), CGFloat(L.ribY), 1, CGFloat(L.ribHeight), P.rib)
        }
    }

    private static func drawLights(_ pen: Pen, mood: Mood, t: Double, level: Float) {
        for (i, x) in L.lightXs.enumerated() {
            let on: Bool
            switch mood {
            case .idle: on = i == 0
            case .listening: on = Float(i) <= level * 4
            case .transcribing, .thinking, .working: on = Int(t * 6) % L.lightXs.count == i
            case .asking, .error: on = Int(t * 2.5) % 2 == 0
            case .success: on = true
            }
            pen.rect(CGFloat(x), CGFloat(L.lightY), 2, 2, on ? accent(mood) : P.lightOff)
        }
    }

    private static func drawBeacon(_ pen: Pen, mood: Mood, t: Double, level: Float) {
        let glow: Double
        switch mood {
        case .idle, .success: glow = 0
        case .listening: glow = 0.35 + Double(min(level, 1)) * 0.65
        case .transcribing, .thinking, .working: glow = (sin(t * 5) + 1) / 2
        case .asking, .error: glow = Int(t * 2.5) % 2 == 0 ? 1 : 0
        }
        guard glow > 0 else { return }
        let r = L.beacon
        let color = mood == .error ? P.error : P.beaconGlow
        pen.rect(r.minX, r.minY, r.width, r.height, color.opacity(glow))
    }

    private static func drawEyes(_ pen: Pen, mood: Mood, t: Double, level: Float) {
        let color = accent(mood)
        let blinking = t.truncatingRemainder(dividingBy: 3.7) < 0.13
        for (eye, side) in [(L.leftEye, -1.0), (L.rightEye, 1.0)] {
            switch mood {
            case .idle:
                blinking ? pen.rect(eye.x - 3, eye.y, 6, 1, color) : openEye(pen, eye, height: 10, color)
            case .listening:
                blinking ? pen.rect(eye.x - 3, eye.y, 6, 1, color)
                         : openEye(pen, eye, height: level > 0.4 ? 12 : 10, color)
            case .transcribing, .thinking:
                let look = CGPoint(x: eye.x + CGFloat((sin(t * 2.4) * 3).rounded()), y: eye.y - 1)
                openEye(pen, look, height: 8, color)
            case .working:
                openEye(pen, eye, height: 4, color)
            case .asking:
                openEye(pen, CGPoint(x: eye.x, y: eye.y - (side > 0 ? 1 : 0)), height: side > 0 ? 12 : 8, color)
            case .success:
                arc(pen, eye, color)
            case .error:
                cross(pen, eye, color)
            }
        }
    }

    // Rounded bar with a darker rim, like an LED segment.
    private static func openEye(_ pen: Pen, _ c: CGPoint, height h: CGFloat, _ color: Color) {
        let top = c.y - h / 2
        let rim = color == P.eye ? P.eyeEdge : color.opacity(0.55)
        pen.rect(c.x - 2, top, 4, 1, rim)
        pen.rect(c.x - 2, top + h - 1, 4, 1, rim)
        pen.rect(c.x - 4, top + 1, 1, h - 2, rim)
        pen.rect(c.x + 3, top + 1, 1, h - 2, rim)
        pen.rect(c.x - 3, top + 1, 6, h - 2, color)
    }

    private static func arc(_ pen: Pen, _ c: CGPoint, _ color: Color) {
        pen.rect(c.x - 2, c.y - 3, 4, 2, color)
        for x in [c.x - 4, c.x + 2] { pen.rect(x, c.y - 1, 2, 3, color) }
    }

    private static func cross(_ pen: Pen, _ c: CGPoint, _ color: Color) {
        for i in 0..<4 {
            let d = CGFloat(i * 2 - 4)
            pen.rect(c.x + d, c.y + d, 2, 2, color)
            pen.rect(c.x + d, c.y - d - 2, 2, 2, color)
        }
    }
}
