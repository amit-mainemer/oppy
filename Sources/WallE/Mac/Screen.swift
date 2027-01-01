import AppKit

enum Screen {
    struct Shot {
        let base64: String
        let width: Int
        let height: Int
        var imagePart: JSON {
            ["type": "image_url", "image_url": ["url": "data:image/jpeg;base64,\(base64)"]]
        }
        var caption: String { "Screenshot \(width)x\(height). Click coordinates use this image's pixels." }
    }

    private(set) static var lastSize = CGSize(width: 1, height: 1)

    static func capture() async throws -> Shot {
        guard await Permissions.refreshScreen() else {
            await Permissions.requestScreenOnce()
            throw WallEError("Screen Recording permission needed.")
        }
        let path = NSTemporaryDirectory() + "walle-shot.png"
        let r = await Shell.run("/usr/sbin/screencapture", ["-x", "-m", "-t", "png", path], timeout: 10)
        guard r.code == 0 else { throw WallEError("Screenshot failed.") }
        let shot = try await Task.detached { try encode(path) }.value
        lastSize = CGSize(width: shot.width, height: shot.height)
        return shot
    }

    /// Maps a point in the last screenshot to global display coordinates.
    static func toDisplay(x: Double, y: Double) -> CGPoint {
        let b = CGDisplayBounds(CGMainDisplayID())
        return CGPoint(x: b.minX + x * b.width / lastSize.width, y: b.minY + y * b.height / lastSize.height)
    }

    private static func encode(_ path: String) throws -> Shot {
        guard let src = NSImage(contentsOfFile: path)?.cgImage(forProposedRect: nil, context: nil, hints: nil) else {
            throw WallEError("Screenshot unreadable.")
        }
        let scale = min(1, K.Screen.maxWidth / CGFloat(src.width))
        let w = Int(CGFloat(src.width) * scale), h = Int(CGFloat(src.height) * scale)
        guard let ctx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0,
                                  space: CGColorSpaceCreateDeviceRGB(),
                                  bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else {
            throw WallEError("Screenshot resize failed.")
        }
        ctx.interpolationQuality = .high
        ctx.draw(src, in: CGRect(x: 0, y: 0, width: w, height: h))
        guard let scaled = ctx.makeImage(),
              let jpeg = NSBitmapImageRep(cgImage: scaled)
                .representation(using: .jpeg, properties: [.compressionFactor: K.Screen.jpegQuality]) else {
            throw WallEError("Screenshot encode failed.")
        }
        try? FileManager.default.removeItem(atPath: path)
        return Shot(base64: jpeg.base64EncodedString(), width: w, height: h)
    }
}
