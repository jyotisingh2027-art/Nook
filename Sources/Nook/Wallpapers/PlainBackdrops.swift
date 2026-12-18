import AppKit
import ImageIO
import UniformTypeIdentifiers

/// Simple, calm winter backdrops with lots of open space, made for decorating yourself:
/// open snowfields to stand a tree or snowman on, and empty rooms with a wall and a floor.
/// They're drawn in code at your screen's size the first time they're needed, then kept
/// in ~/Library/Application Support/Nook/Plain Backdrops.
enum PlainBackdrops {
    static let category = "Plain"

    /// Bump when the drawings change, so old copies get redrawn.
    private static let version = 1

    private struct Design {
        let id: String
        let title: String
        let draw: (CGContext, CGSize) -> Void
    }

    private static let designs: [Design] = [
        Design(id: "dusk-field", title: "Snowy Field at Dusk", draw: PlainBackdrops.duskField),
        Design(id: "starry-night", title: "Starry Night Snow", draw: PlainBackdrops.starryNight),
        Design(id: "morning-frost", title: "Morning Frost", draw: PlainBackdrops.morningFrost),
        Design(id: "pine-edge", title: "Pine Forest Edge", draw: PlainBackdrops.pineEdge),
        Design(id: "cozy-room", title: "Cozy Room", draw: PlainBackdrops.cozyRoom),
        Design(id: "blush-room", title: "Blush Room", draw: PlainBackdrops.blushRoom),
    ]

    /// All plain backdrops, drawing any that don't exist yet.
    static func all() -> [Wallpaper] {
        let folder = WallpaperLibrary.supportFolder.appendingPathComponent("Plain Backdrops", isDirectory: true)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let size = pixelSize()
        return designs.compactMap { d in
            let url = folder.appendingPathComponent("\(d.id)-v\(version)-\(Int(size.width))x\(Int(size.height)).jpg")
            if !FileManager.default.fileExists(atPath: url.path) {
                guard render(d, size: size, to: url) else { return nil }
            }
            return Wallpaper(id: "plain.\(d.id)", title: d.title, category: category, url: url, kind: .image, isCustom: false)
        }
    }

    /// The main screen's size in pixels (at least 1920 wide so they stay sharp everywhere).
    private static func pixelSize() -> CGSize {
        let screen = NSScreen.main ?? NSScreen.screens.first
        let f = screen?.frame.size ?? CGSize(width: 1440, height: 900)
        let scale = screen?.backingScaleFactor ?? 2
        var w = f.width * scale, h = f.height * scale
        if w < 1920 { h *= 1920 / w; w = 1920 }
        return CGSize(width: w.rounded(), height: h.rounded())
    }

    private static func render(_ d: Design, size: CGSize, to url: URL) -> Bool {
        guard let ctx = CGContext(data: nil, width: Int(size.width), height: Int(size.height), bitsPerComponent: 8,
                                  bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(),
                                  bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else { return false }
        d.draw(ctx, size)
        guard let image = ctx.makeImage(),
              let dest = CGImageDestinationCreateWithURL(url as CFURL, UTType.jpeg.identifier as CFString, 1, nil) else { return false }
        CGImageDestinationAddImage(dest, image, [kCGImageDestinationLossyCompressionQuality: 0.9] as CFDictionary)
        return CGImageDestinationFinalize(dest)
    }

    // MARK: - Drawing helpers (y goes up; sizes scale with the picture's height)

    private static func rgb(_ hex: UInt32, _ a: CGFloat = 1) -> CGColor {
        CGColor(red: CGFloat((hex >> 16) & 0xff) / 255, green: CGFloat((hex >> 8) & 0xff) / 255,
                blue: CGFloat(hex & 0xff) / 255, alpha: a)
    }

    private static func sky(_ c: CGContext, _ s: CGSize, top: UInt32, bottom: UInt32) {
        let g = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: [rgb(bottom), rgb(top)] as CFArray, locations: [0, 1])!
        c.drawLinearGradient(g, start: .zero, end: CGPoint(x: 0, y: s.height), options: [])
    }

    private static func glow(_ c: CGContext, at p: CGPoint, radius: CGFloat, _ hex: UInt32, _ alpha: CGFloat) {
        let g = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: [rgb(hex, alpha), rgb(hex, 0)] as CFArray, locations: [0, 1])!
        c.drawRadialGradient(g, startCenter: p, startRadius: 0, endCenter: p, endRadius: radius, options: [])
    }

    /// A gently rolling band filled down to the bottom edge, its top at `base` (fraction of height).
    private static func rolling(_ c: CGContext, _ s: CGSize, base: CGFloat, wave: CGFloat, period: CGFloat, phase: CGFloat, _ hex: UInt32) {
        let h = s.height
        c.setFillColor(rgb(hex))
        c.move(to: CGPoint(x: 0, y: 0))
        var x: CGFloat = 0
        while x <= s.width + 20 {
            let y = h * base + h * wave * sin(x / (s.width * period) * .pi * 2 + phase)
                + h * wave * 0.3 * sin(x / (s.width * period * 0.37) + phase * 2)
            c.addLine(to: CGPoint(x: x, y: y))
            x += 12
        }
        c.addLine(to: CGPoint(x: s.width, y: 0))
        c.closePath()
        c.fillPath()
    }

    /// The snowy ground: three soft layers of white and pale blue.
    private static func snowGround(_ c: CGContext, _ s: CGSize, top: CGFloat, light: UInt32 = 0xf4f7fc, shade: UInt32 = 0xdde6f3, phase: CGFloat) {
        rolling(c, s, base: top, wave: 0.008, period: 0.6, phase: phase, light)
        rolling(c, s, base: top - 0.07, wave: 0.01, period: 0.45, phase: phase + 1.3, shade)
        rolling(c, s, base: top - 0.14, wave: 0.008, period: 0.7, phase: phase + 2.1, light)
    }

    private static func pines(_ c: CGContext, _ s: CGSize, base: CGFloat, count: Int, height: ClosedRange<CGFloat>, _ hex: UInt32, seed: UInt64) {
        var rng = Seeded(seed)
        c.setFillColor(rgb(hex))
        for _ in 0..<count {
            let x = rng.next() * s.width
            let h = s.height * (height.lowerBound + rng.next() * (height.upperBound - height.lowerBound))
            let b = s.height * base + (rng.next() - 0.5) * s.height * 0.012
            c.move(to: CGPoint(x: x - h * 0.21, y: b))
            c.addLine(to: CGPoint(x: x + h * 0.21, y: b))
            c.addLine(to: CGPoint(x: x, y: b + h))
            c.closePath()
            c.fillPath()
        }
    }

    private struct Seeded {
        var state: UInt64
        init(_ seed: UInt64) { state = seed }
        mutating func next() -> CGFloat {
            state = state &* 6364136223846793005 &+ 1442695040888963407
            return CGFloat((state >> 33) % 100_000) / 100_000
        }
    }

    // MARK: - The designs

    private static func duskField(_ c: CGContext, _ s: CGSize) {
        sky(c, s, top: 0x6f7fb8, bottom: 0xf3c6c8)
        glow(c, at: CGPoint(x: s.width * 0.3, y: s.height * 0.34), radius: s.height * 0.4, 0xffe2d0, 0.5)
        rolling(c, s, base: 0.36, wave: 0.03, period: 0.9, phase: 0.4, 0xb7b5d6)
        rolling(c, s, base: 0.31, wave: 0.02, period: 0.7, phase: 2.0, 0xd6d2e6)
        snowGround(c, s, top: 0.28, phase: 0.2)
    }

    private static func starryNight(_ c: CGContext, _ s: CGSize) {
        sky(c, s, top: 0x0f1a3a, bottom: 0x34497e)
        var rng = Seeded(42)
        for _ in 0..<Int(s.width * s.height / 9000) {
            let p = CGPoint(x: rng.next() * s.width, y: s.height * (0.4 + rng.next() * 0.6))
            let r = s.height * (0.0007 + rng.next() * 0.0014)
            c.setFillColor(rgb(0xffffff, 0.5 + rng.next() * 0.5))
            c.fillEllipse(in: CGRect(x: p.x - r, y: p.y - r, width: r * 2, height: r * 2))
        }
        let moon = CGPoint(x: s.width * 0.78, y: s.height * 0.8)
        glow(c, at: moon, radius: s.height * 0.16, 0xfff3d6, 0.35)
        c.setFillColor(rgb(0xfff6e2))
        let mr = s.height * 0.035
        c.fillEllipse(in: CGRect(x: moon.x - mr, y: moon.y - mr, width: mr * 2, height: mr * 2))
        rolling(c, s, base: 0.33, wave: 0.025, period: 0.8, phase: 1.1, 0x22305a)
        snowGround(c, s, top: 0.27, light: 0xdce6f6, shade: 0xbccbe6, phase: 1.7)
    }

    private static func morningFrost(_ c: CGContext, _ s: CGSize) {
        sky(c, s, top: 0xa9cdee, bottom: 0xf6fbff)
        glow(c, at: CGPoint(x: s.width * 0.25, y: s.height * 0.75), radius: s.height * 0.28, 0xffffff, 0.75)
        rolling(c, s, base: 0.33, wave: 0.02, period: 1.1, phase: 2.6, 0xdbe8f5)
        snowGround(c, s, top: 0.26, phase: 3.0)
    }

    private static func pineEdge(_ c: CGContext, _ s: CGSize) {
        sky(c, s, top: 0x86a2c9, bottom: 0xe6eef8)
        pines(c, s, base: 0.29, count: 70, height: 0.055...0.12, 0x8ea4c0, seed: 4)
        pines(c, s, base: 0.27, count: 40, height: 0.08...0.16, 0x5d7a92, seed: 5)
        snowGround(c, s, top: 0.28, phase: 0.9)
    }

    /// A warm room: striped wallpaper, a skirting board and a wooden floor.
    private static func cozyRoom(_ c: CGContext, _ s: CGSize) {
        c.setFillColor(rgb(0x6b3f33))
        c.fill(CGRect(origin: .zero, size: s))
        let stripe = s.height * 0.053
        c.setFillColor(rgb(0x704436))
        var x: CGFloat = 0
        while x < s.width { c.fill(CGRect(x: x, y: 0, width: stripe / 2, height: s.height)); x += stripe }
        glow(c, at: CGPoint(x: s.width * 0.5, y: s.height * 0.6), radius: s.height * 0.6, 0xffb877, 0.22)
        drawFloor(c, s, top: 0.24, skirting: 0x4a2a22, board: 0x8a5a3c, seam: 0x6e4630)
    }

    /// A soft pastel room: dotted pink wall, white skirting, pale floor.
    private static func blushRoom(_ c: CGContext, _ s: CGSize) {
        c.setFillColor(rgb(0xf3d9d6))
        c.fill(CGRect(origin: .zero, size: s))
        let step = s.height * 0.066, dot = s.height * 0.006
        c.setFillColor(rgb(0xeac4c1))
        var y = s.height * 0.27
        var row = 0
        while y < s.height {
            var x = (row % 2 == 0 ? 0 : step / 2)
            while x < s.width { c.fillEllipse(in: CGRect(x: x, y: y, width: dot, height: dot)); x += step }
            y += step
            row += 1
        }
        glow(c, at: CGPoint(x: s.width * 0.5, y: s.height * 0.65), radius: s.height * 0.6, 0xffffff, 0.35)
        drawFloor(c, s, top: 0.24, skirting: 0xffffff, board: 0xe9dccf, seam: 0xdccbbb)
    }

    private static func drawFloor(_ c: CGContext, _ s: CGSize, top: CGFloat, skirting: UInt32, board: UInt32, seam: UInt32) {
        let t = s.height * top
        c.setFillColor(rgb(board))
        c.fill(CGRect(x: 0, y: 0, width: s.width, height: t))
        c.setFillColor(rgb(skirting))
        c.fill(CGRect(x: 0, y: t, width: s.width, height: s.height * 0.02))
        let plank = s.height * 0.029
        c.setStrokeColor(rgb(seam))
        c.setLineWidth(max(1, s.height * 0.002))
        var rng = Seeded(9)
        var y = t - plank
        while y > 0 {
            c.move(to: CGPoint(x: 0, y: y)); c.addLine(to: CGPoint(x: s.width, y: y))
            var x = -rng.next() * s.width * 0.22
            while x < s.width {
                c.move(to: CGPoint(x: x, y: y)); c.addLine(to: CGPoint(x: x, y: y + plank))
                x += s.width * 0.22
            }
            y -= plank
        }
        c.strokePath()
    }
}
