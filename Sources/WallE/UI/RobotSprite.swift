import SwiftUI

enum RobotSprite {
    enum Px: UInt8 { case clear, outline, hi, base, shade, rim, visor, chest }
    typealias Cells = [(Int, Int)]

    static let width = 32
    static let height = 33

    enum Palette {
        static let outline = Color(hex: 0x232B7A)
        static let hi = Color(hex: 0x8C9BFF)
        static let base = Color(hex: 0x5B6CF2)
        static let shade = Color(hex: 0x3F4FD0)
        static let rim = Color(hex: 0x3A4380)
        static let visor = Color(hex: 0x151936)
        static let chest = Color(hex: 0xC9D6FF)
        static let eye = Color(hex: 0xBFD8FF)
        static let listen = Color(hex: 0x7FF0FF)
        static let error = Color(hex: 0xFF7A7A)
        static let ask = Color(hex: 0xFFD36E)
        static let happy = Color(hex: 0xA8FFCB)
        static let shadow = Color.white.opacity(0.16)

        static func color(_ p: Px) -> Color? {
            switch p {
            case .clear: return nil
            case .outline: return outline
            case .hi: return hi
            case .base: return base
            case .shade: return shade
            case .rim: return rim
            case .visor: return visor
            case .chest: return chest
            }
        }
    }

    enum Eyes {
        static let closed: Cells = [(10, 14), (11, 15), (12, 15), (13, 14), (18, 14), (19, 15), (20, 15), (21, 14)]
        static let happy: Cells = [(10, 15), (11, 14), (12, 14), (13, 15), (18, 15), (19, 14), (20, 14), (21, 15)]
        static let focus: Cells = [(10, 14), (11, 14), (12, 14), (13, 14), (18, 14), (19, 14), (20, 14), (21, 14)]
        static let blink: Cells = [(11, 15), (12, 15), (19, 15), (20, 15)]
        static let error: Cells = [(11, 13), (13, 13), (12, 14), (11, 15), (13, 15),
                                   (18, 13), (20, 13), (19, 14), (18, 15), (20, 15)]
        static func open(dx: Int = 0, leftTop: Int = 13, rightTop: Int = 13, rows: Int = 3) -> Cells {
            var c: Cells = []
            for r in 0..<rows {
                c += [(11 + dx, leftTop + r), (12 + dx, leftTop + r), (19 + dx, rightTop + r), (20 + dx, rightTop + r)]
            }
            return c
        }
    }

    static let chestSymbol: Cells = [(13, 24), (14, 25), (13, 26)]
    static let chestCursor: Cells = [(16, 26), (17, 26), (18, 26)]
    static let eqColumns = 13...18
    static let eqBaseRow = 17

    static let grid: [[Px]] = build()

    private static func build() -> [[Px]] {
        let circles: [(Double, Double, Double)] = [
            (10.5, 8, 5.5), (16, 6.5, 6), (21.5, 8, 5.5), (7.5, 13, 5),
            (24.5, 13, 5), (16, 14, 8), (9.5, 18, 4), (22.5, 18, 4),
        ]
        let bodyParts: [(Double, Double, Double, Double, Double)] = [
            (11, 21, 21, 28, 1.5), (7.5, 23, 10, 27.5, 1), (22, 23, 24.5, 27.5, 1),
            (12, 27.5, 15, 31, 0.8), (17, 27.5, 20, 31, 0.8),
        ]
        var kind = Array(repeating: Array(repeating: 0, count: width), count: height)
        for y in 0..<height {
            for x in 0..<width {
                let px = Double(x) + 0.5, py = Double(y) - 0.5
                if circles.contains(where: { pow(px - $0.0, 2) + pow(py - $0.1, 2) <= $0.2 * $0.2 }) {
                    kind[y][x] = 1
                } else if bodyParts.contains(where: { inRoundRect(px, py, $0) }) {
                    kind[y][x] = 2
                }
            }
        }
        func k(_ x: Int, _ y: Int) -> Int { (0..<width).contains(x) && (0..<height).contains(y) ? kind[y][x] : 0 }

        var g = Array(repeating: Array(repeating: Px.clear, count: width), count: height)
        for y in 0..<height {
            for x in 0..<width {
                let v = kind[y][x]
                let px = Double(x) + 0.5, py = Double(y) - 0.5
                if v == 0 {
                    if k(x - 1, y) + k(x + 1, y) + k(x, y - 1) + k(x, y + 1) > 0 { g[y][x] = .outline }
                } else if v == 1 && inRoundRect(px, py, (8, 9, 24, 19, 2.5)) {
                    g[y][x] = inRoundRect(px, py, (9, 10, 23, 18, 1.5)) ? .visor : .rim
                } else if k(x, y - 1) == 0 || k(x - 1, y) == 0 || (v == 1 && k(x, y - 2) == 0) {
                    g[y][x] = .hi
                } else if k(x, y + 1) == 0 || k(x + 1, y) == 0 || (v == 2 && k(x, y - 1) == 1) {
                    g[y][x] = .shade
                } else {
                    g[y][x] = .base
                }
            }
        }
        for (x, y) in chestSymbol { g[y][x] = .chest }
        return g
    }

    private static func inRoundRect(_ x: Double, _ y: Double, _ r: (Double, Double, Double, Double, Double)) -> Bool {
        guard x >= r.0, x <= r.2, y >= r.1, y <= r.3 else { return false }
        let cx = min(max(x, r.0 + r.4), r.2 - r.4)
        let cy = min(max(y, r.1 + r.4), r.3 - r.4)
        return pow(x - cx, 2) + pow(y - cy, 2) <= r.4 * r.4
    }
}

extension Color {
    init(hex: UInt32) {
        self.init(red: Double((hex >> 16) & 0xFF) / 255,
                  green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255)
    }
}
