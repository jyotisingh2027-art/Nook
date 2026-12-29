import AppKit
import SpriteKit

/// Everything drawn for autumn: leaves, piles, pumpkins and mushrooms, the harvest moon and geese, and the visitors.
enum AutumnArt: ArtKit {

    // MARK: - Leaves

    enum Leaf: CaseIterable { case maple, oak, birch, ginkgo }
    static let shades: [UInt32] = [0xE2572E, 0xF08A2C, 0xF6B73C, 0xC9402F, 0xB8692F, 0xE9A23B]

    static func leaf(_ c: CGContext, _ kind: Leaf, _ at: CGPoint, _ s: CGFloat, _ color: UInt32, _ turn: CGFloat) {
        c.saveGState(); c.translateBy(x: at.x, y: at.y); c.rotate(by: turn); c.scaleBy(x: s, y: s)
        defer { c.restoreGState() }
        let fill = rgb(color), vein = rgb(0x6B2F16, 0.4)
        func veins(_ ends: [CGPoint], from: CGPoint) { for e in ends { VisitorArt.line(c, from, e, 0.022, vein) } }
        VisitorArt.line(c, p(0, -0.2), p(0.05, -0.56), 0.05, rgb(0x8A4B22))
        switch kind {
        case .maple:
            let half = [p(0.04, -0.28), p(0.32, -0.34), p(0.27, -0.2), p(0.5, -0.04), p(0.4, 0.02), p(0.46, 0.2), p(0.3, 0.16), p(0.26, 0.24), p(0.12, 0.1), p(0.17, 0.36), p(0.09, 0.33)]
            shape(c, fill) { $0.addLines(between: half + [p(0, 0.52)] + half.reversed().map { p(-$0.x, $0.y) }) }
            veins([p(0, 0.4), p(0.36, 0.13), p(-0.36, 0.13), p(0.24, -0.24), p(-0.24, -0.24)], from: p(0, -0.22))
        case .oak:
            oval(c, 0, 0.05, 0.34, 0.86, fill)
            for (y, w) in [(CGFloat(-0.2), CGFloat(0.42)), (0.02, 0.62), (0.24, 0.52)] { oval(c, 0, y, w, 0.2, fill) }
            veins([p(0, 0.4), p(0.2, 0.06), p(-0.2, 0.06), p(0.18, 0.27), p(-0.18, 0.27)], from: p(0, -0.26))
        case .birch:
            shape(c, fill) { $0.move(to: p(0, -0.32)); $0.addCurve(to: p(0, 0.5), control1: p(0.5, -0.22), control2: p(0.3, 0.2)); $0.addCurve(to: p(0, -0.32), control1: p(-0.3, 0.2), control2: p(-0.5, -0.22)) }
            veins([p(0, 0.42), p(0.2, 0.06), p(-0.2, 0.06)], from: p(0, -0.28))
        case .ginkgo:
            shape(c, fill) { $0.move(to: p(0, -0.3)); $0.addQuadCurve(to: p(0.5, 0.14), control: p(0.2, -0.16)); $0.addQuadCurve(to: p(0.05, 0.38), control: p(0.36, 0.42)); $0.addLine(to: p(0, 0.2)); $0.addLine(to: p(-0.05, 0.38)); $0.addQuadCurve(to: p(-0.5, 0.14), control: p(-0.36, 0.42)); $0.addQuadCurve(to: p(0, -0.3), control: p(-0.2, -0.16)) }
            veins([p(0.32, 0.18), p(-0.32, 0.18), p(0.16, 0.28), p(-0.16, 0.28)], from: p(0, -0.26))
        }
    }
    /// Twelve loose leaves of every shape and shade.
    /// They share one picture, so the graphics chip can draw hundreds in a single step.
    static let leaves: [SKTexture] = {
        let sheet = VisitorArt.texture(12 * 26, 26) { c in
            for i in 0..<12 { leaf(c, Leaf.allCases[i % 4], p(CGFloat(i) * 26 + 13, 13.4), 22, shades[(i + i / 4) % shades.count], 0) }
        }
        return (0..<12).map { SKTexture(rect: CGRect(x: CGFloat($0) / 12, y: 0, width: 1 / 12, height: 1), in: sheet) }
    }()

    /// Repeatable "random" numbers, so a drawing looks the same every time.
    private struct Dice { var n: CGFloat; mutating func roll() -> CGFloat { n += 1; return abs(sin(n * 12.9898) * 43758.5453).truncatingRemainder(dividingBy: 1) } }

    /// A clump of packed leaves (48 × 44); overlapping clumps make up the inside of a heap.
    static let heap = VisitorArt.texture(48, 44) { c in
        var d = Dice(n: 77)
        shape(c, rgb(0x9C4C26)) { $0.move(to: p(4, 0)); $0.addCurve(to: p(44, 0), control1: p(6, 50), control2: p(42, 50)) }
        for i in 0..<70 {
            let x = 5 + d.roll() * 38, y = d.roll() * 38 * pow(sin(x / 48 * .pi), 0.5)
            leaf(c, Leaf.allCases[i % 4], p(x, max(4, y)), 10 + d.roll() * 5, shades[Int(d.roll() * 5.99)], d.roll() * 6.28)
        }
    }

    static let branches: [SKTexture] = [false, true].map { flip in
        SpringArt.bough(flip: flip, crowd: 1.5) { c, q, i, size, turn in
            leaf(c, i % 5 == 3 ? .birch : .maple, q, size * 1.7, shades[i * 7 % shades.count], .pi + (turn - 3) * 0.35)
        }
    }

    // MARK: - Things among the leaves

    struct Find { let texture: SKTexture, size: CGSize }
    private static func find(_ w: CGFloat, _ h: CGFloat, _ draw: (CGContext) -> Void) -> Find { Find(texture: VisitorArt.texture(w, h, draw), size: CGSize(width: w, height: h)) }
    private static func pumpkin(_ c: CGContext, _ x: CGFloat, _ w: CGFloat, _ light: UInt32, _ dark: UInt32) {
        let h = w * 0.76
        for (dx, k, col) in [(CGFloat(-0.32), CGFloat(0.42), dark), (0.32, 0.42, dark), (-0.17, 0.46, light), (0.17, 0.46, light), (0, 0.42, light)] {
            oval(c, x + dx * w, h / 2, w * k, h * (abs(dx) > 0.3 ? 0.84 : 0.96), rgb(col))
            c.setStrokeColor(rgb(0xA34A12, 0.45)); c.setLineWidth(0.9); c.strokeEllipse(in: CGRect(x: x + dx * w - w * k / 2, y: h * 0.03 + (abs(dx) > 0.3 ? h * 0.05 : 0), width: w * k, height: h * (abs(dx) > 0.3 ? 0.84 : 0.94)))
        }
        VisitorArt.line(c, p(x, h * 0.92), p(x + w * 0.07, h * 1.16), w * 0.11, rgb(0x5E7A35)); oval(c, x - w * 0.16, h * 0.76, w * 0.16, h * 0.1, rgb(0xFFFFFF, 0.35), 0.4)
    }
    static let finds: [Find] = [
        find(46, 42) { c in pumpkin(c, 23, 42, 0xF58A2A, 0xE0701B) },
        find(58, 36) { c in pumpkin(c, 20, 36, 0xF58A2A, 0xE0701B); pumpkin(c, 45, 23, 0xF7D9A0, 0xE6BE78) },
        find(44, 40) { c in                                                       // toadstools
            for (x, h, w) in [(CGFloat(16), CGFloat(22), CGFloat(28)), (34, 13, 18)] {
                shape(c, rgb(0xFFF1DC)) { $0.move(to: p(x - w * 0.13, h)); $0.addQuadCurve(to: p(x - w * 0.18, 0), control: p(x - w * 0.1, h * 0.4)); $0.addLine(to: p(x + w * 0.18, 0)); $0.addQuadCurve(to: p(x + w * 0.13, h), control: p(x + w * 0.1, h * 0.4)) }
                shape(c, rgb(0xDD3F36)) { $0.move(to: p(x - w / 2, h)); $0.addCurve(to: p(x + w / 2, h), control1: p(x - w * 0.42, h + w * 0.72), control2: p(x + w * 0.42, h + w * 0.72)); $0.addQuadCurve(to: p(x - w / 2, h), control: p(x, h - w * 0.16)) }
                for (dx, dy, r) in [(CGFloat(-0.22), CGFloat(0.2), CGFloat(0.15)), (0.06, 0.36, 0.17), (0.28, 0.16, 0.13)] { oval(c, x + dx * w, h + dy * w, r * w, r * w * 0.85, rgb(0xFFFFFF)) }
            }
        },
        find(34, 26) { c in                                                       // acorns
            for (x, y, a) in [(CGFloat(11), CGFloat(10), CGFloat(0.35)), (24, 9, -0.5)] { acorn(c, p(x, y), 17, a) }
        }
    ]
    private static func acorn(_ c: CGContext, _ at: CGPoint, _ s: CGFloat, _ turn: CGFloat) {
        c.saveGState(); c.translateBy(x: at.x, y: at.y); c.rotate(by: turn); c.scaleBy(x: s, y: s)
        shape(c, rgb(0xC98A45)) { $0.move(to: p(-0.33, 0.08)); $0.addCurve(to: p(0, -0.52), control1: p(-0.34, -0.26), control2: p(-0.12, -0.42)); $0.addCurve(to: p(0.33, 0.08), control1: p(0.12, -0.42), control2: p(0.34, -0.26)) }
        oval(c, -0.12, -0.08, 0.1, 0.28, rgb(0xFFFFFF, 0.4)); oval(c, 0, 0.14, 0.82, 0.36, rgb(0x7E5230)); VisitorArt.line(c, p(0, 0.3), p(0.05, 0.46), 0.1, rgb(0x7E5230))
        c.restoreGState()
    }

    // MARK: - Wind and evening sky

    /// A curl of wind (240 × 60).
    static let gust = picture(240, 60, scale: 2) { c in
        c.setStrokeColor(rgb(0xFFFFFF, 0.85)); c.setLineWidth(2.4)
        c.move(to: p(4, 26)); c.addCurve(to: p(196, 30), control1: p(70, 10), control2: p(130, 40)); c.addCurve(to: p(190, 52), control1: p(228, 24), control2: p(222, 58)); c.addCurve(to: p(188, 38), control1: p(174, 50), control2: p(176, 38)); c.strokePath()
        c.setLineWidth(1.7); c.move(to: p(48, 12)); c.addCurve(to: p(168, 14), control1: p(90, 2), control2: p(130, 22)); c.strokePath()
        c.setBlendMode(.destinationIn); c.drawLinearGradient(gradient([rgb(0, 0), rgb(0, 1), rgb(0, 0.8)], [0, 0.6, 1]), start: .zero, end: p(240, 0), options: [])
    }

    /// Dusk, stretched over the whole screen.
    static let nightSky = picture(8, 400) { c in
        c.drawLinearGradient(gradient([rgb(0xE8823C, 0.6), rgb(0xA6506A, 0.56), rgb(0x4A3A7C, 0.62), rgb(0x1C2050, 0.72)], [0, 0.22, 0.55, 1]), start: .zero, end: p(0, 400), options: [])
    }
    static let moon = picture(440, 440, scale: 2) { c in
        let m = p(220, 220)
        c.drawRadialGradient(gradient([rgb(0xFFD88A, 0.6), rgb(0xFFC46A, 0.2), rgb(0xFFC46A, 0)], [0.36, 0.58, 1]), startCenter: m, startRadius: 0, endCenter: m, endRadius: 220, options: [])
        c.addEllipse(in: CGRect(x: 130, y: 130, width: 180, height: 180)); c.clip()
        c.drawRadialGradient(gradient([rgb(0xFFF3CF), rgb(0xFFE09A), rgb(0xF5BD62)], [0, 0.6, 1]), startCenter: p(196, 246), startRadius: 0, endCenter: m, endRadius: 100, options: [.drawsAfterEndLocation])
        for (x, y, r) in [(CGFloat(190), CGFloat(262), CGFloat(34)), (250, 236, 46), (206, 196, 26), (262, 180, 22), (168, 222, 16), (232, 160, 18), (226, 282, 14)] {
            oval(c, x, y, r, r * 0.92, rgb(0xE9B565, 0.55)); oval(c, x + r * 0.05, y - r * 0.05, r * 0.8, r * 0.72, rgb(0xF0C67C, 0.6))
        }
    }
    static let star = picture(16, 16, scale: 2) { c in c.drawRadialGradient(gradient([rgb(0xFFFFFF), rgb(0xFFF6DC, 0.7), rgb(0xFFF6DC, 0)], [0, 0.2, 1]), startCenter: p(8, 8), startRadius: 0, endCenter: p(8, 8), endRadius: 8, options: []) }
    /// A goose flying to the right, wings up, level and down (48 × 36).
    static let goose: [SKTexture] = [CGFloat(1), 0.15, -0.8].map { up in
        VisitorArt.texture(48, 36) { c in
            let dark = rgb(0x2B2440)
            shape(c, dark) { $0.move(to: p(24, 17)); $0.addQuadCurve(to: p(10, 18 + up * 15), control: p(16, 18 + up * 14)); $0.addQuadCurve(to: p(17, 17), control: p(13, 16 + up * 6)) }
            oval(c, 21, 17, 20, 7, dark); VisitorArt.line(c, p(28, 17.6), p(40, 20), 3, dark); oval(c, 41.4, 20.4, 5, 4, dark)
            shape(c, dark) { $0.move(to: p(43, 21.6)); $0.addLine(to: p(47.6, 20)); $0.addLine(to: p(43, 19)) }
            shape(c, dark) { $0.move(to: p(13, 18.6)); $0.addLine(to: p(5, 18)); $0.addLine(to: p(13, 14.8)) }
            shape(c, rgb(0x3D3458)) { $0.move(to: p(28, 17)); $0.addQuadCurve(to: p(17, 18 + up * 17), control: p(24, 18 + up * 15)); $0.addQuadCurve(to: p(19, 17), control: p(16, 17 + up * 7)) }
        }
    }

    // MARK: - Visitors

    static let squirrelSize = CGSize(width: 66, height: 58)
    /// `gait`: 1 stretched out, -1 gathered in; nil sits up and nibbles.
    private static func squirrel(gait: CGFloat?, bite: Bool = false) -> SKTexture {
        VisitorArt.texture(66, 58) { c in
            let fur = rgb(0xC8662F), dark = rgb(0xA44F22), belly = rgb(0xF8DFC0)
            func face(_ x: CGFloat, _ y: CGFloat) {
                for dx in [CGFloat(-5), 1] { shape(c, dark) { $0.move(to: p(x + dx - 2.6, y + 5)); $0.addLine(to: p(x + dx - 1, y + 15)); $0.addLine(to: p(x + dx + 3, y + 6)) } }
                oval(c, x, y, 18, 16, fur); oval(c, x + 5, y - 3, 10, 7.6, belly); oval(c, x + 3, y + 1.6, 3.4, 4, rgb(0x2A1A16)); oval(c, x + 3.8, y + 2.8, 1.3, 1.3, rgb(0xFFFFFF)); oval(c, x + 9.4, y - 1, 2.8, 2.4, rgb(0x4A2420)); oval(c, x - 1, y - 3.4, 4.4, 2.6, rgb(0xFF9E7A, 0.6))
            }
            if let g = gait {
                c.setStrokeColor(dark); c.setLineWidth(15); c.move(to: p(18, 18)); c.addCurve(to: p(17, 44), control1: p(5, 20), control2: p(6, 43)); c.strokePath()
                c.setStrokeColor(rgb(0xE08A4E)); c.setLineWidth(7); c.move(to: p(16, 20)); c.addCurve(to: p(17, 43), control1: p(7, 24), control2: p(8, 41)); c.strokePath()
                for (x, s, col) in [(CGFloat(21), -g, dark), (42, g, dark), (24, -g, fur), (45, g, fur)] { VisitorArt.line(c, p(x, 14), p(x + s * 7, 3.6), 5, col) }
                oval(c, 32, 19, 36, 19, fur, 0.12); oval(c, 34, 14, 24, 8, belly, 0.1); face(51, 28)
            } else {
                c.setStrokeColor(dark); c.setLineWidth(17); c.move(to: p(24, 10)); c.addCurve(to: p(10, 46), control1: p(4, 10), control2: p(14, 30)); c.strokePath()
                c.setStrokeColor(rgb(0xE08A4E)); c.setLineWidth(8); c.move(to: p(20, 12)); c.addCurve(to: p(10, 45), control1: p(7, 14), control2: p(16, 30)); c.strokePath()
                oval(c, 34, 17, 25, 30, fur); oval(c, 38, 17, 15, 23, belly); oval(c, 30, 8, 17, 15, dark); oval(c, 38, 3.4, 15, 6, fur); face(39, 39)
                acorn(c, p(50, bite ? 30 : 25), 12, 0.2)
                VisitorArt.line(c, p(36, 25), p(47, bite ? 28 : 23), 4.4, fur)
            }
        }
    }
    static let squirrelRun = [squirrel(gait: 1), squirrel(gait: 0), squirrel(gait: -1), squirrel(gait: 0)], squirrelEat = [squirrel(gait: nil), squirrel(gait: nil, bite: true)]

    static let foxSize = CGSize(width: 86, height: 54)
    private static func fox(_ step: CGFloat) -> SKTexture {
        VisitorArt.texture(86, 54) { c in
            let fur = rgb(0xF07F34), deep = rgb(0xD5641F), sock = rgb(0x4A2A24), white = rgb(0xFFF5E8)
            for (x, s) in [(CGFloat(34), -step), (55, step)] { VisitorArt.line(c, p(x, 18), p(x + s * 7, 9), 5, deep); VisitorArt.line(c, p(x + s * 7, 9), p(x + s * 8, 3), 4.4, sock) }
            shape(c, deep) { $0.move(to: p(30, 27)); $0.addCurve(to: p(1, 28), control1: p(20, 40), control2: p(8, 42)); $0.addCurve(to: p(30, 17), control1: p(8, 18), control2: p(20, 12)) }
            shape(c, white) { $0.move(to: p(11, 36.4)); $0.addQuadCurve(to: p(1, 28), control: p(4, 35)); $0.addQuadCurve(to: p(10, 21.4), control: p(5, 23)); $0.addLine(to: p(8, 26)); $0.addLine(to: p(13, 28)); $0.addLine(to: p(8.6, 31)) }
            oval(c, 45, 23, 38, 19, fur); oval(c, 49, 17, 26, 8, white)
            for (x, s) in [(CGFloat(39), step), (60, -step)] { VisitorArt.line(c, p(x, 18), p(x + s * 7, 9), 5.4, fur); VisitorArt.line(c, p(x + s * 7, 9), p(x + s * 8, 3), 4.8, sock) }
            for (x, col) in [(CGFloat(60), deep), (69, fur)] { shape(c, col) { $0.move(to: p(x - 4.6, 41)); $0.addLine(to: p(x - 1, 53)); $0.addLine(to: p(x + 5, 42)) }; shape(c, sock) { $0.move(to: p(x - 2.4, 48.4)); $0.addLine(to: p(x - 1, 53)); $0.addLine(to: p(x + 1.4, 48.8)) } }
            oval(c, 65, 35, 24, 20, fur)
            shape(c, white) { $0.move(to: p(61, 30)); $0.addQuadCurve(to: p(84, 30), control: p(72, 37)); $0.addQuadCurve(to: p(62, 26), control: p(76, 24)) }
            shape(c, fur) { $0.move(to: p(68, 41)); $0.addQuadCurve(to: p(84, 31), control: p(77, 37)); $0.addLine(to: p(70, 32)) }
            oval(c, 84, 31, 4.4, 4, rgb(0x2A1A1C)); oval(c, 70, 37, 3.2, 4, rgb(0x2A1A1C)); oval(c, 70.8, 38.2, 1.2, 1.2, rgb(0xFFFFFF)); oval(c, 64, 31, 4.6, 2.8, rgb(0xFFB08A, 0.8))
        }
    }
    static let foxWalk = [CGFloat(1), 0, -1, 0].map(fox)

    static let owlSize = CGSize(width: 46, height: 56)
    /// `look`: where its eyes point; nil is a blink.
    private static func owl(look: CGFloat?, flap: Bool = false) -> SKTexture {
        VisitorArt.texture(46, 56) { c in
            let brown = rgb(0x9A6A45), dark = rgb(0x74492D), cream = rgb(0xF6E2C0), orange = rgb(0xF2A02E)
            for x in [CGFloat(17), 29] { for d in [CGFloat(-3), 0, 3] { VisitorArt.line(c, p(x, 5), p(x + d, 1.8), 2.2, orange) } }
            for s in [CGFloat(-1), 1] {
                if flap { oval(c, 23 + s * 13, 27, 9, 19, dark, s * 0.95) } else { oval(c, 23 + s * 14.6, 20, 10, 25, dark, s * 0.14) }
                shape(c, brown) { $0.move(to: p(23 + s * 5, 48)); $0.addLine(to: p(23 + s * 16, 55)); $0.addLine(to: p(23 + s * 16.4, 40)) }
            }
            oval(c, 23, 21, 31, 36, brown); oval(c, 23, 40, 34, 25, brown); oval(c, 23, 17, 21, 24, cream)
            for (r, y) in [CGFloat(23), 17.6, 12.4].enumerated() { for i in 0..<(3 - r % 2) { oval(c, 23 + (CGFloat(i) - (r % 2 == 0 ? 1 : 0.5)) * 6, y, 4, 2.6, rgb(0xC99A66)) } }
            for s in [CGFloat(-1), 1] {
                oval(c, 23 + s * 7.4, 40, 16, 16, cream)
                if let look { oval(c, 23 + s * 7.4, 40, 11, 11, rgb(0xFFC93C)); oval(c, 23 + s * 7.4 + look * 1.8, 40, 6.6, 7, rgb(0x241820)); oval(c, 24.4 + s * 7.4 + look * 1.8, 41.8, 2.1, 2.1, rgb(0xFFFFFF)) }
                else { c.setStrokeColor(dark); c.setLineWidth(1.8); c.addArc(center: p(23 + s * 7.4, 41), radius: 4.4, startAngle: .pi * 1.1, endAngle: .pi * 1.9, clockwise: false); c.strokePath() }
            }
            shape(c, orange) { $0.move(to: p(20, 37)); $0.addLine(to: p(26, 37)); $0.addLine(to: p(23, 30.6)) }
        }
    }
    static let owlLooks = [owl(look: 1), owl(look: nil), owl(look: 0), owl(look: -1), owl(look: nil), owl(look: 0)], owlHop = owl(look: 1, flap: true), owlStand = owl(look: 1)

    /// A mouse who uses a leaf as an umbrella.
    static let mouseSize = CGSize(width: 56, height: 66)
    static let mouseWalk: [SKTexture] = [CGFloat(1), 0, -1, 0].map { step in
        VisitorArt.texture(56, 66) { c in
            let fur = rgb(0xB9AAB0), dark = rgb(0x96868E), pink = rgb(0xF5B5BC)
            c.setStrokeColor(pink); c.setLineWidth(2); c.move(to: p(16, 8)); c.addCurve(to: p(2, 14), control1: p(8, 2), control2: p(8, 16)); c.strokePath()
            for (x, s) in [(CGFloat(20), -step), (26, step)] { oval(c, x + s * 4 + 2, 3 + max(0, s) * 1.6, 9, 4.6, pink) }
            shape(c, fur) { $0.move(to: p(13, 6)); $0.addCurve(to: p(25, 31), control1: p(10, 20), control2: p(16, 30)); $0.addCurve(to: p(33, 6), control1: p(34, 28), control2: p(36, 16)) }
            c.setStrokeColor(rgb(0xD9483B)); c.setLineWidth(5); c.move(to: p(18, 24)); c.addQuadCurve(to: p(32, 24), control: p(25, 20)); c.strokePath(); VisitorArt.line(c, p(19, 23), p(14, 15), 4.4, rgb(0xD9483B))
            oval(c, 17, 40, 13, 13, dark); oval(c, 17, 40, 8.4, 8.4, pink)
            shape(c, fur) { $0.move(to: p(16, 28)); $0.addCurve(to: p(24, 43), control1: p(12, 36), control2: p(16, 43)); $0.addQuadCurve(to: p(42, 29.6), control: p(35, 41)); $0.addQuadCurve(to: p(16, 28), control: p(30, 23)) }
            oval(c, 26.6, 42.6, 13, 13, dark); oval(c, 26.8, 42.4, 8.6, 8.6, pink); oval(c, 42, 30.4, 4.6, 4.2, rgb(0xE8808E)); oval(c, 33, 34, 3.2, 3.8, rgb(0x2A2026)); oval(c, 33.8, 35.2, 1.2, 1.2, rgb(0xFFFFFF)); oval(c, 29, 30.4, 4.6, 2.8, rgb(0xF59AA6, 0.7))
            c.setStrokeColor(rgb(0x8A4B22)); c.setLineWidth(1.9); c.move(to: p(36, 12)); c.addQuadCurve(to: p(33, 50), control: p(46, 36)); c.strokePath()
            leaf(c, .maple, p(28, 50), 30, 0xF08A2C, 1.25)
            VisitorArt.line(c, p(28, 18), p(38, 17), 4, dark); oval(c, 38.6, 17.4, 4, 4, pink)
        }
    }

    /// A child in a bobble hat and scarf, who can't walk past a pile of leaves.
    struct Outfit { let coat: UInt32, coatShade: UInt32, hat: UInt32, scarf: UInt32, boots: UInt32 }
    static let outfits = [Outfit(coat: 0x3F7FA8, coatShade: 0x2F6488, hat: 0xE8703A, scarf: 0xF6C445, boots: 0x7A4A32), Outfit(coat: 0xC94F4F, coatShade: 0xA73B3F, hat: 0xF3E2C2, scarf: 0x4C8C6B, boots: 0x5A3B2E), Outfit(coat: 0x6E8B4A, coatShade: 0x556E37, hat: 0xB6483B, scarf: 0xF08A2C, boots: 0x7A4A32)]
    enum Pose { case stepA, pass, stepB, jump }
    static let childSize = CGSize(width: 64, height: 88)
    private static var childCache: [String: SKTexture] = [:]
    static func child(_ pose: Pose, _ index: Int) -> SKTexture {
        let key = "\(pose)\(index)"
        if let t = childCache[key] { return t }
        let o = outfits[index]
        let t = VisitorArt.texture(childSize.width, childSize.height) { c in
            let skin = rgb(0xC98A5E), hair = rgb(0x2B1B17), coat = rgb(o.coat), shade = rgb(o.coatShade), scarf = rgb(o.scarf), jump = pose == .jump
            let s: CGFloat = pose == .stepA ? 1 : pose == .stepB ? -1 : 0
            for (hip, k) in [(CGFloat(27), -s), (33, s)] {
                let f = jump ? p(hip + (hip < 30 ? -8 : 8), 9) : p(hip + k * 7, 4.4 + (k < 0 ? abs(k) * 2 : 0)), knee = p((hip + f.x) / 2, (22 + f.y) / 2)
                VisitorArt.line(c, p(hip, 24), knee, 7.4, rgb(0x4A5A78)); VisitorArt.line(c, knee, f, 7, rgb(o.boots)); oval(c, f.x + 2, f.y - 0.6, 12, 6, rgb(o.boots))
            }
            if jump { VisitorArt.line(c, p(24, 42), p(9, 56), 6.4, shade); oval(c, 8, 57, 6, 6, skin) }
            shape(c, coat) { $0.move(to: p(22, 47)); $0.addQuadCurve(to: p(17.6, 20), control: p(18, 34)); $0.addQuadCurve(to: p(42.4, 20), control: p(30, 17)); $0.addQuadCurve(to: p(38, 47), control: p(42, 34)) }
            VisitorArt.line(c, p(32, 45), p(32.6, 19.6), 1.4, shade); for y in [CGFloat(38), 31, 24] { oval(c, 35, y, 2.6, 2.6, rgb(0xF7E3BE)) }
            if jump { VisitorArt.line(c, p(36, 42), p(52, 56), 6.4, coat); oval(c, 53, 57, 6, 6, skin) } else { VisitorArt.line(c, p(30, 42), p(30 - s * 6, 28), 6.4, shade); oval(c, 30 - s * 6, 26.4, 5.6, 5.6, skin) }
            VisitorArt.line(c, p(20, 46), jump ? p(8, 45) : p(14, 34 + s), 6, scarf)
            oval(c, 27, 57, 24, 23, hair); oval(c, 31.4, 55.6, 19, 19, skin)
            c.setStrokeColor(scarf); c.setLineWidth(7); c.move(to: p(20, 47)); c.addQuadCurve(to: p(40, 47), control: p(30, 42)); c.strokePath()
            oval(c, 33, 56, 2.6, 3.4, rgb(0x1E1414)); oval(c, 38.6, 56, 2.4, 3.4, rgb(0x1E1414)); oval(c, 33.6, 57, 0.9, 0.9, rgb(0xFFFFFF)); oval(c, 39.1, 57, 0.9, 0.9, rgb(0xFFFFFF)); oval(c, 30.4, 52, 4, 2.4, rgb(0xF08A7A, 0.7))
            if jump { oval(c, 36, 51.6, 5, 4.6, rgb(0x8E2F33)) } else { c.setLineWidth(1.3); c.setStrokeColor(rgb(0x7A2F28)); c.addArc(center: p(36, 53), radius: 2.8, startAngle: .pi * 1.1, endAngle: .pi * 1.9, clockwise: false); c.strokePath() }
            shape(c, rgb(o.hat)) { $0.move(to: p(16, 61)); $0.addCurve(to: p(41, 63.6), control1: p(15, 81), control2: p(39, 83)) }
            VisitorArt.line(c, p(17, 61.6), p(40, 64), 6, rgb(o.scarf)); oval(c, 27.4, 79, 9.4, 9.4, rgb(o.scarf)); oval(c, 26, 80.6, 4, 3.4, rgb(0xFFFFFF, 0.45))
        }
        childCache[key] = t
        return t
    }
}
