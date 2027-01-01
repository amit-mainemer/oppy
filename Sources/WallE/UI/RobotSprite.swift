import SwiftUI

// Bram: a yellow drum-bodied robot with a dark glass display, riding on one roller.
enum RobotSprite {
    static let width = 72
    static let height = 70

    enum Palette {
        static let eye = Color(hex: 0xD9F3FF)
        static let eyeEdge = Color(hex: 0x5FB4E0)
        static let listen = Color(hex: 0x7FF0FF)
        static let error = Color(hex: 0xFF7A7A)
        static let ask = Color(hex: 0xFFD36E)
        static let happy = Color(hex: 0xA8FFCB)
        static let lightOff = Color(hex: 0x646C78)
        static let beaconGlow = Color(hex: 0xFFD9A0)
        static let rib = Color(hex: 0x24222B)
        static let shadow = Color.white.opacity(0.16)
    }

    enum Layout {
        static let leftEye = CGPoint(x: 28, y: 31)
        static let rightEye = CGPoint(x: 44, y: 31)
        static let lightXs = [30, 33, 36, 39]
        static let lightY = 49
        static let beacon = CGRect(x: 33, y: 8, width: 6, height: 3)
        static let ribs = 21...51
        static let ribSpacing = 5
        static let ribY = 57
        static let ribHeight = 11
    }

    private typealias Ramp = [UInt32]
    private static let ink: UInt32 = 0x1E1C24
    private static let yellow: Ramp = [0xFFE891, 0xF7CD4A, 0xE9B32C, 0xC48A1F, 0x8F5F1B]
    private static let steel: Ramp = [0xE6E9ED, 0xBFC5CE, 0x8F97A3, 0x646C78, 0x434954]
    private static let glass: Ramp = [0x3D4653, 0x2A313C, 0x1E242D, 0x1E242D, 0x1E242D]
    private static let iron: Ramp = [0x8B8792, 0x67636F, 0x4A4753, 0x35323D, 0x24222B]
    private static let orange: Ramp = [0xFFD0A0, 0xFF9A4A, 0xE8742A, 0xE8742A, 0xE8742A]

    // Everything that never changes, drawn once.
    static let body: Image = {
        var c = PixelCanvas(width: width, height: height, ink: ink)
        c.blob(36, 62, 18, 6.5, iron, 4.5)
        for x in [15.0, 57] { c.blob(x, 62, 2.4, 4.5, steel, 3) }
        for x in [9.0, 63] {
            c.blob(x, 42, 4, 4.6, steel, 2.6)
            c.blob(x, 51, 2, 5, glass, 3)
            c.blob(x, 58, 3.6, 3, steel, 3)
        }
        c.blob(36, 34, 25, 20, yellow, 2.9)
        c.blob(36, 14, 12, 2.6, steel, 4)
        c.blob(36, 9.5, 4, 2.2, orange, 4)
        c.rect(14, 46, 44, 1, yellow[4])
        c.rect(14, 47, 44, 1, yellow[0])
        for x in [15, 56] { c.rect(x, 43, 1, 1, yellow[4]) }
        c.blob(36, 53, 20, 1.8, steel, 5)
        c.blob(36, 31, 20, 9.8, steel, 3.2)
        c.blob(36, 31, 18, 7.9, glass, 3.2)
        c.rect(20, 26, 5, 1, 0x5A6675)
        c.rect(20, 27, 2, 1, 0x5A6675)
        c.rect(29, 49, 14, 2, glass[1])
        return c.image()
    }()
}

extension Color {
    init(hex: UInt32) {
        self.init(red: Double((hex >> 16) & 0xFF) / 255,
                  green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255)
    }
}
