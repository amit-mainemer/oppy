import SwiftUI

struct PixelCanvas {
    let width: Int
    let height: Int
    let ink: UInt32
    private var cells: [UInt32?]

    init(width: Int, height: Int, ink: UInt32) {
        self.width = width
        self.height = height
        self.ink = ink
        cells = Array(repeating: nil, count: width * height)
    }

    mutating func rect(_ x: Int, _ y: Int, _ w: Int, _ h: Int, _ color: UInt32) {
        for py in y..<(y + h) { for px in x..<(x + w) { set(px, py, color) } }
    }

    // Outlined superellipse, lit from the upper left. `ramp` runs light to dark; higher `n` is boxier.
    mutating func blob(_ cx: Double, _ cy: Double, _ rx: Double, _ ry: Double, _ ramp: [UInt32], _ n: Double) {
        func inside(_ dx: Double, _ dy: Double, _ grow: Double) -> Bool {
            pow(abs(dx) / (rx + grow), n) + pow(abs(dy) / (ry + grow), n) <= 1
        }
        func slope(_ v: Double) -> Double { pow(abs(v), n - 1) * (v > 0 ? 1 : -1) }
        for y in 0..<height {
            for x in 0..<width {
                let dx = Double(x) + 0.5 - cx, dy = Double(y) + 0.5 - cy
                if inside(dx, dy, 0) {
                    let light = 0.5 * slope(dx / rx) + 0.75 * slope(dy / ry)
                    let tone = [-0.6, -0.25, 0.3, 0.66].filter { light >= $0 }.count
                    set(x, y, ramp[tone])
                } else if inside(dx, dy, 1.1) {
                    set(x, y, ink)
                }
            }
        }
    }

    func image() -> Image {
        let bytes = cells.flatMap { c -> [UInt8] in
            guard let c else { return [0, 0, 0, 0] }
            return [UInt8((c >> 16) & 0xFF), UInt8((c >> 8) & 0xFF), UInt8(c & 0xFF), 255]
        }
        guard let provider = CGDataProvider(data: Data(bytes) as CFData),
              let space = CGColorSpace(name: CGColorSpace.sRGB),
              let cg = CGImage(width: width, height: height, bitsPerComponent: 8, bitsPerPixel: 32,
                               bytesPerRow: width * 4, space: space,
                               bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
                               provider: provider, decode: nil, shouldInterpolate: false, intent: .defaultIntent)
        else { return Image(systemName: "questionmark") }
        return Image(decorative: cg, scale: 1).interpolation(.none)
    }

    private mutating func set(_ x: Int, _ y: Int, _ color: UInt32) {
        guard (0..<width).contains(x), (0..<height).contains(y) else { return }
        cells[y * width + x] = color
    }
}
