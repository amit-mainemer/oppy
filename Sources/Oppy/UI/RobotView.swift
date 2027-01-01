import SwiftUI

struct RobotView: View {
    @ObservedObject var controller: AppController
    var scale: Double

    // Snapped to half points so pixels stay even on Retina.
    private var cell: CGFloat { max(0.5, (1.4 * CGFloat(scale) * 2).rounded() / 2) }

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
        let cell = size * 0.8 / CGFloat(RobotRenderer.rows)
        ZStack {
            RoundedRectangle(cornerRadius: size * 0.22).fill(Color(hex: 0x14162B))
            // t: 1 avoids the blink frame at t = 0.
            Canvas { ctx, _ in RobotRenderer.draw(ctx, cell: cell, mood: .idle, t: 1, level: 0) }
                .frame(width: CGFloat(RobotSprite.width) * cell, height: CGFloat(RobotRenderer.rows) * cell)
        }
        .frame(width: size, height: size)
    }
}
