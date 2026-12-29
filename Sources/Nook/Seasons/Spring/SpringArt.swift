import AppKit
import SpriteKit

/// Everything drawn for spring: blossom, grass and flowers, butterflies, hot-air balloons, and the visitors.
enum SpringArt: ArtKit {

    // MARK: - Blossom

    static let petals: [SKTexture] = [(UInt32(0xFFC2D6), UInt32(0xFF9DBD)), (0xFFE3EC, 0xFFC4D6), (0xFFFFFF, 0xFFDCE7)].map { light, deep in
        VisitorArt.texture(18, 16) { c in
            let path = CGMutablePath(); path.move(to: p(1, 8))
            path.addCurve(to: p(16, 14), control1: p(4, 16), control2: p(12, 17)); path.addLine(to: p(14, 8.6)); path.addLine(to: p(17, 4.4))
            path.addCurve(to: p(1, 8), control1: p(12, 0), control2: p(4, 1)); path.closeSubpath()
            c.addPath(path); c.clip()
            c.drawLinearGradient(gradient([rgb(deep), rgb(light)], [0, 0.75]), start: p(1, 8), end: p(17, 9), options: [.drawsAfterEndLocation])
        }
    }

    private static func blossom(_ c: CGContext, _ at: CGPoint, _ s: CGFloat, _ turn: CGFloat, _ color: UInt32) {
        for i in 0..<5 {
            let a = CGFloat(i) * 2 * .pi / 5 + turn
            oval(c, at.x + cos(a) * s * 0.52, at.y + sin(a) * s * 0.52, s * 0.86, s * 0.7, rgb(color), a)
        }
        oval(c, at.x, at.y, s * 0.5, s * 0.5, rgb(0xF27FA5, 0.75))
        for i in 0..<5 { let a = CGFloat(i) * 2 * .pi / 5 + turn + 0.6; oval(c, at.x + cos(a) * s * 0.3, at.y + sin(a) * s * 0.3, s * 0.12, s * 0.12, rgb(0xFFE08A)) }
    }

    /// A blossoming branch that reaches in from a top corner (420 × 230).
    static let branchSize = CGSize(width: 420, height: 230)
    static let branches: [SKTexture] = [false, true].map { flip in
        bough(flip: flip) { c, q, i, size, turn in
            if i % 4 == 2 { oval(c, q.x + 8, q.y - 8, 15, 6.5, rgb(0x9CCB72), turn / 2) }
            blossom(c, q, size, turn, [0xFFD3E1, 0xFFBDD3, 0xFFEAF1][i % 3])
        }
    }
    /// The branch itself; `dress` draws whatever grows on it (place, number, size, turn).
    static func bough(flip: Bool, crowd: CGFloat = 1, _ dress: @escaping (CGContext, CGPoint, Int, CGFloat, CGFloat) -> Void) -> SKTexture {
        picture(420, 230, scale: 2) { c in
            if flip { c.translateBy(x: 420, y: 0); c.scaleBy(x: -1, y: 1) }
            let limbs: [(CGPoint, CGPoint, CGPoint, CGFloat)] = [
                (p(-10, 214), p(150, 206), p(360, 132), 11), (p(96, 206), p(150, 150), p(196, 66), 6.5), (p(190, 188), p(262, 206), p(330, 204), 5),
                (p(-8, 176), p(46, 140), p(74, 62), 7), (p(268, 168), p(300, 128), p(310, 84), 4), (p(152, 136), p(120, 110), p(118, 76), 3.6)]
            func at(_ l: (CGPoint, CGPoint, CGPoint, CGFloat), _ t: CGFloat) -> CGPoint {
                let u = 1 - t, a = u * u, b = 2 * u * t, d = t * t
                return p(l.0.x * a + l.1.x * b + l.2.x * d, l.0.y * a + l.1.y * b + l.2.y * d)
            }
            for l in limbs {
                for i in 0..<30 {
                    let t = CGFloat(i) / 30, w = l.3 * (1 - t * 0.78)
                    VisitorArt.line(c, at(l, t), at(l, t + 1 / 30), w, rgb(0x6B4636))
                }
                for i in 0..<30 { let t = CGFloat(i) / 30; let a = at(l, t), b = at(l, t + 1 / 30); VisitorArt.line(c, p(a.x, a.y + l.3 * 0.2), p(b.x, b.y + l.3 * 0.2), l.3 * 0.22 * (1 - t), rgb(0x9A6B54)) }
            }
            var n: CGFloat = 0
            func next(_ k: CGFloat) -> CGFloat { n += 1; return abs(sin(n * 12.9898 + k * 4.1) * 43758.5453).truncatingRemainder(dividingBy: 1) }
            for (k, l) in limbs.enumerated() {
                let count = Int(CGFloat([20, 13, 9, 11, 7, 6][k]) * crowd)
                for i in 0..<count {
                    let t = 0.2 + 0.82 * CGFloat(i) / CGFloat(count - 1), m = at(l, min(1, t)), spread: CGFloat = 15
                    let q = p(m.x + (next(1) - 0.5) * 2 * spread, m.y + (next(2) - 0.5) * 2 * spread)
                    dress(c, q, i, 12 + next(4) * 9, next(5) * 6)
                }
            }
        }
    }

    // MARK: - Grass and flowers

    /// A tuft of grass with fallen petals in it.
    static let grass = VisitorArt.texture(120, 20) { c in
        let base = CGMutablePath(); base.move(to: .zero); base.addCurve(to: p(120, 0), control1: p(26, 12), control2: p(94, 12)); base.closeSubpath()
        c.setFillColor(rgb(0x6DB24D)); c.addPath(base); c.fillPath()
        for i in 0..<46 {
            let u = (CGFloat(i) + 0.5) / 46, x = 5 + u * 110, tall = 6 + sin(u * .pi) * 8 + CGFloat(i * 7 % 5), lean = CGFloat(i * 5 % 7) - 3
            shape(c, rgb([0x5DA53F, 0x7CC257, 0x96D56C][i % 3])) { $0.move(to: p(x - 1.5, 0)); $0.addQuadCurve(to: p(x + lean, tall), control: p(x - 1, tall * 0.6)); $0.addQuadCurve(to: p(x + 1.5, 0), control: p(x + 1.4, tall * 0.5)) }
        }
        for (x, y, a) in [(CGFloat(22), CGFloat(4), CGFloat(0.3)), (47, 6, 1.1), (70, 4.6, -0.4), (94, 5, 0.7), (60, 2.6, 0)] { oval(c, x, y, 5, 3, rgb(0xFFC2D6), a) }
    }

    struct Bloom { let texture: SKTexture, size: CGSize }
    private static func bloom(_ w: CGFloat, _ h: CGFloat, _ draw: (CGContext) -> Void) -> Bloom { Bloom(texture: VisitorArt.texture(w, h, draw), size: CGSize(width: w, height: h)) }
    private static func stem(_ c: CGContext, _ x: CGFloat, _ h: CGFloat, leaf: Bool = true) {
        VisitorArt.line(c, p(x, 0), p(x, h), 2, rgb(0x5DA53F))
        guard leaf else { return }
        shape(c, rgb(0x6DB24D)) { $0.move(to: p(x, 2)); $0.addQuadCurve(to: p(x - 8, h * 0.62), control: p(x - 9, h * 0.2)); $0.addQuadCurve(to: p(x, 7), control: p(x - 3, h * 0.36)) }
        shape(c, rgb(0x84C55E)) { $0.move(to: p(x, 1)); $0.addQuadCurve(to: p(x + 8, h * 0.52), control: p(x + 9, h * 0.16)); $0.addQuadCurve(to: p(x, 6), control: p(x + 3, h * 0.3)) }
    }
    private static func tulip(_ main: UInt32, _ side: UInt32) -> Bloom {
        bloom(22, 44) { c in
            stem(c, 11, 28)
            shape(c, rgb(side)) { $0.move(to: p(11, 26)); $0.addCurve(to: p(3.4, 42), control1: p(2, 27), control2: p(2, 36)); $0.addLine(to: p(11, 36)); $0.addLine(to: p(18.6, 42)); $0.addCurve(to: p(11, 26), control1: p(20, 36), control2: p(20, 27)) }
            shape(c, rgb(main)) { $0.move(to: p(11, 26)); $0.addQuadCurve(to: p(11, 43), control: p(2.6, 36)); $0.addQuadCurve(to: p(11, 26), control: p(19.4, 36)) }
            oval(c, 9, 35, 2, 7, rgb(0xFFFFFF, 0.35), -0.1)
        }
    }
    static let blooms: [Bloom] = [
        tulip(0xFF6F86, 0xE8506C), tulip(0xFFC845, 0xF2A62B), tulip(0xB58AE8, 0x9468D0),
        bloom(26, 38) { c in                                                      // daisy
            stem(c, 13, 26)
            for i in 0..<10 { let a = CGFloat(i) * .pi / 5; oval(c, 13 + cos(a) * 7, 26 + sin(a) * 7, 9, 4.4, rgb(0xFFFFFF), a) }
            oval(c, 13, 26, 8, 8, rgb(0xFFC93C)); oval(c, 12, 27, 3.4, 2.8, rgb(0xFFE28A))
        },
        bloom(28, 42) { c in                                                      // daffodil
            stem(c, 14, 28)
            for i in 0..<6 { let a = CGFloat(i) * .pi / 3 + 0.3; oval(c, 14 + cos(a) * 7, 29 + sin(a) * 7, 12, 7.4, rgb(0xFFE45C), a) }
            oval(c, 14, 29, 11, 11, rgb(0xF59A2C)); oval(c, 14, 29, 6.4, 6.4, rgb(0xD97A18))
        },
        bloom(30, 40) { c in                                                      // bluebells
            stem(c, 9, 27); c.setStrokeColor(rgb(0x5DA53F)); c.setLineWidth(2); c.move(to: p(9, 26)); c.addCurve(to: p(23, 33), control1: p(9, 37), control2: p(18, 40)); c.strokePath()
            for (x, y) in [(CGFloat(11.6), CGFloat(29)), (17, 30.6), (22.6, 27)] {
                shape(c, rgb(0x6E8FF0)) { $0.move(to: p(x - 2.4, y + 5)); $0.addQuadCurve(to: p(x - 4, y - 4), control: p(x - 3, y)); $0.addLine(to: p(x - 1.6, y - 2)); $0.addLine(to: p(x, y - 4.4)); $0.addLine(to: p(x + 1.6, y - 2)); $0.addLine(to: p(x + 4, y - 4)); $0.addQuadCurve(to: p(x + 2.4, y + 5), control: p(x + 3, y)) }
            }
        }
    ]

    // MARK: - Butterflies (44 × 40, seen from above so the wings can fold)

    static let butterflySize = CGSize(width: 44, height: 40)
    static let butterflies: [SKTexture] = [(UInt32(0xFF9A3D), UInt32(0xFFD27A)), (0x5AA9F0, 0xBFE2FF), (0xF277B0, 0xFFD0E6), (0xFFE066, 0xFFF6C2), (0x9B7BEA, 0xDCCBFF)].map { main, spot in
        VisitorArt.texture(44, 40) { c in
            for s in [CGFloat(-1), 1] {
                func x(_ v: CGFloat) -> CGFloat { 22 + s * v }
                shape(c, rgb(0x3A2B3E)) { $0.move(to: p(x(0), 21)); $0.addCurve(to: p(x(21), 36), control1: p(x(5), 37), control2: p(x(16), 41)); $0.addCurve(to: p(x(1), 18), control1: p(x(23), 24), control2: p(x(12), 18)) }
                shape(c, rgb(0x3A2B3E)) { $0.move(to: p(x(0), 20)); $0.addCurve(to: p(x(14), 4), control1: p(x(16), 21), control2: p(x(20), 9)); $0.addCurve(to: p(x(0), 16), control1: p(x(8), 0), control2: p(x(3), 8)) }
                shape(c, rgb(main)) { $0.move(to: p(x(2), 21)); $0.addCurve(to: p(x(18.6), 34.6), control1: p(x(7), 34), control2: p(x(15), 38)); $0.addCurve(to: p(x(3), 19.6), control1: p(x(20), 25), control2: p(x(12), 20)) }
                shape(c, rgb(main)) { $0.move(to: p(x(2), 18.6)); $0.addCurve(to: p(x(12.6), 6), control1: p(x(13), 18.6), control2: p(x(17), 10)); $0.addCurve(to: p(x(2), 15.6), control1: p(x(8), 3), control2: p(x(4), 9)) }
                oval(c, x(13), 30, 6.4, 5, rgb(spot), s * 0.6); oval(c, x(9.6), 11, 5, 5, rgb(spot))
            }
            VisitorArt.line(c, p(22, 10), p(22, 27), 3.4, rgb(0x3A2B3E)); oval(c, 22, 29, 4.6, 4.6, rgb(0x3A2B3E))
            for s in [CGFloat(-1), 1] { VisitorArt.line(c, p(22, 30), p(22 + s * 5, 37), 0.9, rgb(0x3A2B3E)); oval(c, 22 + s * 5, 37, 2, 2, rgb(0x3A2B3E)) }
        }
    }

    // MARK: - Hot-air balloons (96 × 136)

    static let balloonSize = CGSize(width: 96, height: 136)
    static let balloons: [SKTexture] = [[UInt32(0xFF7A85), 0xFFF3E2], [0x5BB5E0, 0xFFE27A], [0xFFB347, 0xFF7F6B], [0xA98BEB, 0xFFD3E8], [0x6CC59A, 0xFFF3B8]].map { colors in
        VisitorArt.texture(96, 136) { c in
            let bag = CGMutablePath(); bag.move(to: p(38, 34)); bag.addCurve(to: p(3, 88), control1: p(28, 52), control2: p(3, 64)); bag.addCurve(to: p(48, 133), control1: p(3, 114), control2: p(23, 133))
            bag.addCurve(to: p(93, 88), control1: p(73, 133), control2: p(93, 114)); bag.addCurve(to: p(58, 34), control1: p(93, 64), control2: p(68, 52)); bag.closeSubpath()
            for x in [CGFloat(39), 45, 51, 57] { VisitorArt.line(c, p(x, 35), p(48 + (x - 48) * 0.86, 18), 0.9, rgb(0x7A5A44)) }
            c.saveGState(); c.addPath(bag); c.clip()
            c.setFillColor(rgb(colors[0])); c.fill(CGRect(x: 0, y: 30, width: 96, height: 106))
            for (half, k) in [(CGFloat(34), 1), (21, 0), (8, 1)] {                   // curved stripes, widest in the middle
                shape(c, rgb(colors[k])) { $0.move(to: p(48, 134)); $0.addCurve(to: p(48 - half * 0.16, 32), control1: p(48 - half * 1.5, 122), control2: p(48 - half * 1.3, 62)); $0.addLine(to: p(48 + half * 0.16, 32)); $0.addCurve(to: p(48, 134), control1: p(48 + half * 1.3, 62), control2: p(48 + half * 1.5, 122)) }
            }
            c.drawLinearGradient(gradient([rgb(0xFFFFFF, 0.28), rgb(0xFFFFFF, 0), rgb(0x4A2A55, 0.2)], [0, 0.45, 1]), start: p(8, 110), end: p(92, 70), options: [])
            c.restoreGState()
            c.setFillColor(rgb(0x8A5A3A)); c.fill(CGRect(x: 38, y: 32, width: 20, height: 3))
            shape(c, rgb(0xB9814F)) { $0.move(to: p(40, 18)); $0.addLine(to: p(56, 18)); $0.addLine(to: p(54, 3)); $0.addLine(to: p(42, 3)) }
            for y in [CGFloat(7), 11, 15] { VisitorArt.line(c, p(42, y), p(54.4, y), 0.9, rgb(0x8A5A3A)) }
            VisitorArt.line(c, p(39.4, 18), p(56.6, 18), 2.6, rgb(0x8A5A3A))
        }
    }

    // MARK: - Visitors

    /// A hen and her chicks share one size; chicks are shown smaller.
    static let henSize = CGSize(width: 60, height: 54)
    private static func hen(_ step: CGFloat, pecking: Bool = false) -> SKTexture {
        VisitorArt.texture(60, 54) { c in
            let coat = rgb(0xFFF7EA), shade = rgb(0xE9D3B4), red = rgb(0xE8483F), orange = rgb(0xF2A02E)
            for (hip, s) in [(CGFloat(25), step), (31, -step)] {
                let f = p(hip + s * 5, 2.4 + max(0, s) * 2)
                VisitorArt.line(c, p(hip, 14), f, 2.2, orange); VisitorArt.line(c, p(f.x - 2, f.y), p(f.x + 5, f.y), 1.9, orange)
            }
            for (a, l) in [(CGFloat(1.95), CGFloat(20)), (2.25, 18), (2.6, 14)] { VisitorArt.line(c, p(17, 25), p(17 + cos(a) * l, 24 + sin(a) * l), 8, rgb(a > 2.3 ? 0xD9A877 : 0xC28A58)) }
            oval(c, 27, 23, 38, 27, coat)
            let h = pecking ? p(49, 14) : p(43, 41)
            VisitorArt.line(c, p(37, 26), h, 14, coat); oval(c, h.x, h.y, 15.4, 15, coat)
            oval(c, 24, 24, 21, 14, shade, -0.15); oval(c, 24.6, 25.4, 18, 10, rgb(0xF6E6CE), -0.15)
            let turn: CGFloat = pecking ? -0.95 : 0
            c.saveGState(); c.translateBy(x: h.x, y: h.y); c.rotate(by: turn)
            for (x, y) in [(CGFloat(-4), CGFloat(8)), (0, 9.4), (4, 8)] { oval(c, x, y, 5, 6, red) }
            shape(c, orange) { $0.move(to: p(6, 2.6)); $0.addLine(to: p(14.4, -0.6)); $0.addLine(to: p(6, -3)) }
            oval(c, 6.4, -5.6, 3.8, 5.6, red); oval(c, 2.6, 1.4, 2.8, 3.2, rgb(0x2A1E22)); oval(c, 3.1, 2.3, 1, 1, rgb(0xFFFFFF))
            c.restoreGState()
        }
    }
    static let henWalk = [CGFloat(1), 0, -1, 0].map { hen($0) }, henPeck = hen(0, pecking: true)
    static let chickWalk: [SKTexture] = [CGFloat(1), 0, -1, 0].map { step in
        VisitorArt.texture(60, 54) { c in
            let orange = rgb(0xF2902E)
            for (hip, s) in [(CGFloat(26), step), (33, -step)] { let f = p(hip + s * 5, 2.6); VisitorArt.line(c, p(hip, 12), f, 2.8, orange); VisitorArt.line(c, p(f.x - 2, f.y), p(f.x + 6, f.y), 2.4, orange) }
            oval(c, 28, 20, 34, 25, rgb(0xFFDD55)); oval(c, 37, 36, 25, 24, rgb(0xFFDD55)); oval(c, 22, 20, 17, 11, rgb(0xF5C233), -0.25)
            for a in [CGFloat(-0.3), 0.1] { VisitorArt.line(c, p(36, 47), p(36 + sin(a) * 6, 47 + cos(a) * 5), 1.8, rgb(0xF5C233)) }
            shape(c, orange) { $0.move(to: p(47, 38)); $0.addLine(to: p(56, 34)); $0.addLine(to: p(47, 31)) }
            oval(c, 41, 38, 4, 4.8, rgb(0x2A1E22)); oval(c, 41.8, 39.4, 1.5, 1.5, rgb(0xFFFFFF)); oval(c, 36, 31.6, 5.6, 3.4, rgb(0xFF9C6B, 0.6))
        }
    }

    static let hedgehogSize = CGSize(width: 58, height: 42)
    private static func spikes(_ c: CGContext, _ m: CGPoint, _ rx: CGFloat, _ ry: CGFloat, from: CGFloat, to: CGFloat, _ n: Int) {
        for (ring, col) in [(CGFloat(1), UInt32(0x6E4C39)), (0.78, 0x8C6449), (0.52, 0xA97C5B)] {
            for i in 0..<n {
                let a = from + (to - from) * CGFloat(i) / CGFloat(n - 1), o = p(m.x + cos(a) * rx * ring, m.y + sin(a) * ry * ring), d: CGFloat = 0.17
                shape(c, rgb(col)) { $0.move(to: o); $0.addLine(to: p(m.x + cos(a - d) * rx * ring * 0.62, m.y + sin(a - d) * ry * ring * 0.62)); $0.addLine(to: p(m.x + cos(a + d) * rx * ring * 0.62, m.y + sin(a + d) * ry * ring * 0.62)) }
            }
        }
    }
    static let hedgehogWalk: [SKTexture] = [CGFloat(1), 0, -1, 0].map { step in
        VisitorArt.texture(58, 42) { c in
            let face = rgb(0xF2D3AE), paw = rgb(0xD9AE84)
            for (x, s) in [(CGFloat(18), step), (25, -step), (36, step), (42, -step)] { oval(c, x + s * 2.6, 3.4 + max(0, s) * 1.6, 7.4, 5.4, paw) }
            oval(c, 29, 13, 38, 18, face)
            shape(c, face) { $0.move(to: p(36, 25)); $0.addQuadCurve(to: p(55, 12.6), control: p(48, 22)); $0.addQuadCurve(to: p(38, 5), control: p(50, 5)) }
            oval(c, 25, 19, 37, 30, rgb(0x6E4C39)); spikes(c, p(25, 18), 24, 22.4, from: 0.5, to: .pi * 1.12, 15)
            oval(c, 39, 24.6, 8, 8.4, rgb(0xD9AE84)); oval(c, 39.4, 24.4, 4.6, 5, face)
            oval(c, 55, 13, 5, 4.6, rgb(0x33232A)); oval(c, 45.6, 16.6, 3, 3.6, rgb(0x33232A)); oval(c, 46.2, 17.6, 1.1, 1.1, rgb(0xFFFFFF)); oval(c, 43, 11, 5, 3, rgb(0xFF9E8A, 0.6))
            c.setStrokeColor(rgb(0x8C5A44)); c.setLineWidth(1.1); c.addArc(center: p(49.4, 10.6), radius: 2.8, startAngle: .pi * 1.05, endAngle: .pi * 1.75, clockwise: false); c.strokePath()
        }
    }
    /// Curled up, at eight points of a roll.
    static let hedgehogBall: [SKTexture] = (0..<8).map { i in
        VisitorArt.texture(58, 42) { c in
            c.translateBy(x: 29, y: 20); c.rotate(by: -CGFloat(i) / 8 * 2 * .pi)
            oval(c, 0, 0, 28, 28, rgb(0x6E4C39)); spikes(c, .zero, 20, 20, from: 0, to: .pi * 1.9, 20); oval(c, 8, -6, 11, 9, rgb(0xF2D3AE), 0.8); oval(c, 11, -8, 3.6, 3.6, rgb(0x33232A))
        }
    }

    static let lambSize = CGSize(width: 64, height: 56)
    static let lambWalk: [SKTexture] = [CGFloat(1), 0, -1, 0].map { step in
        VisitorArt.texture(64, 56) { c in
            let wool = rgb(0xFFFDF8), shade = rgb(0xE6DFD6), dark = rgb(0x5B4A4A)
            for (x, s, col) in [(CGFloat(19), -step, rgb(0x7B6868)), (41, step, rgb(0x7B6868)), (24, step, dark), (37, -step, dark)] { VisitorArt.line(c, p(x, 16), p(x + s * 6, 3 + max(0, s) * 2), 5, col) }
            oval(c, 7, 26, 11, 9, shade, 0.4)
            for (x, y, r) in [(CGFloat(15), CGFloat(20), CGFloat(18)), (30, 18, 21), (43, 21, 17)] { oval(c, x, y, r, r * 0.9, shade) }
            for (x, y, r) in [(CGFloat(14), CGFloat(26), CGFloat(18)), (22, 32, 18), (33, 33, 19), (43, 28, 17), (30, 24, 26)] { oval(c, x, y, r, r, wool) }
            oval(c, 43, 41, 13, 6, dark, 0.5); oval(c, 52, 37, 17, 18.6, dark); oval(c, 54.6, 32.6, 13, 9, rgb(0x7B6868))
            for (x, y) in [(CGFloat(46), CGFloat(46)), (52, 48), (57, 45)] { oval(c, x, y, 9.4, 8.4, wool) }
            oval(c, 54.6, 39, 5, 5.6, rgb(0xFFFFFF)); oval(c, 55.6, 39, 2.8, 3.4, rgb(0x1E1618)); oval(c, 59, 33.6, 2.4, 1.8, rgb(0x2E2224)); oval(c, 50.6, 34.4, 4.4, 2.6, rgb(0xFF9EB0, 0.55))
            c.setStrokeColor(rgb(0x2E2224)); c.setLineWidth(1.1); c.addArc(center: p(56.4, 31.6), radius: 2.4, startAngle: .pi * 1.1, endAngle: .pi * 1.9, clockwise: false); c.strokePath()
        }
    }

    static let snailSize = CGSize(width: 58, height: 42)
    static let snail: [SKTexture] = [CGFloat(0), 1].map { t in
        VisitorArt.texture(58, 42) { c in
            let body = rgb(0xF2C98E), shade = rgb(0xDDAA68)
            shape(c, shade) { $0.move(to: p(2, 1)); $0.addQuadCurve(to: p(16, 9), control: p(8, 2)); $0.addLine(to: p(48, 9)); $0.addLine(to: p(50 + t * 2, 1)) }
            c.setStrokeColor(body); c.setLineWidth(9.4); c.move(to: p(12, 5.6)); c.addLine(to: p(38 + t * 2, 5.6)); c.addQuadCurve(to: p(47 + t * 2, 19), control: p(47 + t * 2, 6)); c.strokePath()
            oval(c, 48 + t * 2, 21, 13, 12, body)
            for dx in [CGFloat(-2.6), 3.4] { let b = p(48 + t * 2 + dx, 25), e = p(b.x + dx * 0.7 + 1, 36); VisitorArt.line(c, b, e, 2, body); oval(c, e.x, e.y, 5.4, 5.4, rgb(0xFFFFFF)); oval(c, e.x + 0.8, e.y, 2.8, 3.2, rgb(0x2E2224)) }
            oval(c, 23, 21, 33, 31, rgb(0xD96C8F)); oval(c, 23, 22, 29, 27, rgb(0xF08FAE))
            c.setStrokeColor(rgb(0xC2527A)); c.setLineWidth(2.8)
            for i in 0..<60 { let a = CGFloat(i) * 0.2, r = 13 - CGFloat(i) * 0.2, q = p(23 + cos(a) * r, 21.4 + sin(a) * r * 0.94); if i == 0 { c.move(to: q) } else { c.addLine(to: q) } }
            c.strokePath(); oval(c, 15, 30, 7, 3.4, rgb(0xFFFFFF, 0.5), 0.7)
            c.setStrokeColor(rgb(0x8C5A44)); c.setLineWidth(1.1); c.addArc(center: p(51 + t * 2, 20), radius: 2.6, startAngle: .pi * 1.1, endAngle: .pi * 1.8, clockwise: false); c.strokePath()
            oval(c, 46 + t * 2, 18.4, 4, 2.4, rgb(0xFF9E8A, 0.7))
        }
    }

    /// A child with a watering can.
    struct Outfit { let shirt: UInt32, overalls: UInt32, boots: UInt32, can: UInt32 }
    static let outfits = [Outfit(shirt: 0xFFE27A, overalls: 0x5A8FD8, boots: 0xE8505B, can: 0x4FB59B), Outfit(shirt: 0xFFFFFF, overalls: 0xF2789F, boots: 0x5A8FD8, can: 0xFFB347), Outfit(shirt: 0xFF9A8B, overalls: 0x5FAE6A, boots: 0xFFC93C, can: 0x7C8FE8)]
    static let childSize = CGSize(width: 76, height: 84)
    private static var childCache: [String: SKTexture] = [:]
    /// `pour`: 0 while walking, 1 or 2 for two moments of the water.
    static func child(step s: CGFloat, pour: Int, _ index: Int) -> SKTexture {
        let key = "\(s)-\(pour)-\(index)"
        if let t = childCache[key] { return t }
        let o = outfits[index]
        let t = VisitorArt.texture(childSize.width, childSize.height) { c in
            let skin = rgb(0xC98A5E), hair = rgb(0x2B1B17)
            for (hip, k) in [(CGFloat(26), -s), (31, s)] {
                let f = p(hip + k * 7, 4.4 + (k < 0 ? abs(k) * 2 : 0)), knee = p(hip + k * 4, 13)
                VisitorArt.line(c, p(hip, 23), knee, 8.4, rgb(o.overalls)); VisitorArt.line(c, knee, f, 7.4, rgb(o.boots)); oval(c, f.x + 2, f.y - 0.6, 12, 6, rgb(o.boots))
            }
            shape(c, rgb(o.shirt)) { $0.move(to: p(22.6, 44)); $0.addQuadCurve(to: p(20, 22), control: p(19.6, 32)); $0.addLine(to: p(37, 22)); $0.addQuadCurve(to: p(34.4, 44), control: p(37.4, 32)) }
            shape(c, rgb(o.overalls)) { $0.move(to: p(20, 20)); $0.addLine(to: p(20.4, 31)); $0.addLine(to: p(25, 38)); $0.addLine(to: p(34, 38)); $0.addLine(to: p(37, 31)); $0.addLine(to: p(37.2, 20)) }
            VisitorArt.line(c, p(25.4, 37), p(24.6, 43.4), 2.6, rgb(o.overalls)); oval(c, 26.4, 36, 2.4, 2.4, rgb(0xFFE9A8)); oval(c, 32.8, 36, 2.4, 2.4, rgb(0xFFE9A8))
            VisitorArt.line(c, p(18, 58), p(12, 46), 6, hair); oval(c, 14.6, 53.6, 5, 5, rgb(o.boots))              // pony tail
            oval(c, 26, 56, 23, 23, hair); oval(c, 30, 54, 18.6, 18.6, skin)
            c.saveGState(); c.addEllipse(in: CGRect(x: 20.7, y: 44.7, width: 18.6, height: 18.6)); c.clip(); oval(c, 27, 63, 22, 9, hair, 0.25); c.restoreGState()
            oval(c, 31.4, 54.6, 2.6, 3.4, rgb(0x1E1414)); oval(c, 36.8, 54.6, 2.4, 3.4, rgb(0x1E1414)); oval(c, 32, 55.6, 0.9, 0.9, rgb(0xFFFFFF)); oval(c, 37.3, 55.6, 0.9, 0.9, rgb(0xFFFFFF)); oval(c, 29, 50.4, 4, 2.4, rgb(0xF08A7A, 0.6))
            c.setLineWidth(1.3); c.setStrokeColor(rgb(0x7A2F28)); c.addArc(center: p(34.4, 51.4), radius: 2.8, startAngle: .pi * 1.1, endAngle: .pi * 1.9, clockwise: false); c.strokePath()
            for (i, col) in [UInt32(0xFFFFFF), 0xFF9DBD, 0xFFE27A, 0xFFFFFF, 0xFF9DBD].enumerated() {                   // flower crown
                let a = 2.5 - CGFloat(i) * 0.46; oval(c, 27 + cos(a) * 11.4, 57 + sin(a) * 10.4, 6.4, 6.4, rgb(col)); oval(c, 27 + cos(a) * 11.4, 57 + sin(a) * 10.4, 2.4, 2.4, rgb(0xF5B02E)) }
            let hand = pour > 0 ? p(45, 37) : p(44, 28)
            VisitorArt.line(c, p(32, 40), hand, 4.8, rgb(o.shirt)); oval(c, hand.x, hand.y, 5.4, 5.4, skin)
            c.saveGState(); c.translateBy(x: hand.x + 5, y: hand.y - 4); c.rotate(by: pour > 0 ? -0.5 : 0)
            VisitorArt.line(c, p(7, -4), p(18, 6), 3, rgb(o.can)); VisitorArt.line(c, p(15.6, 8), p(20.4, 3.4), 3, rgb(o.can))
            c.setFillColor(rgb(o.can)); c.addPath(CGPath(roundedRect: CGRect(x: -7, y: -9, width: 15, height: 13), cornerWidth: 2.6, cornerHeight: 2.6, transform: nil)); c.fillPath()
            c.setStrokeColor(rgb(o.can)); c.setLineWidth(2.2); c.addArc(center: p(-2, 4), radius: 6, startAngle: 0, endAngle: .pi, clockwise: false); c.strokePath(); oval(c, -2, -1, 4, 3, rgb(0xFFFFFF, 0.5))
            c.restoreGState()
            if pour > 0 {
                for i in 0..<9 { let u = CGFloat(i / 3) / 3 + (pour == 1 ? 0 : 0.17) + 0.08, k = CGFloat(i % 3); oval(c, 64 + k * 3 + u * 4, 27 - u * 26, 2, 3.6, rgb(0x7CC4F0)) }
            }
        }
        childCache[key] = t
        return t
    }
}
