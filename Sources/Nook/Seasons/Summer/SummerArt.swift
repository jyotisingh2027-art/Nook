import AppKit
import SpriteKit

/// Everything drawn for summer: the sun, sea, bubbles, sand and what lies on it, the sunset, and the beach visitors.
enum SummerArt: ArtKit {

    // MARK: - Sky

    /// The sun and its soft glow (400 × 400).
    static let sun = disc([0xFFF6C8, 0xFFD84D, 0xFFB72E], glow: 0xFFDF80)
    static let settingSun = disc([0xFFE9B0, 0xFF9A4D, 0xF4604F], glow: 0xFF8F5A)
    private static func disc(_ body: [UInt32], glow: UInt32) -> SKTexture {
        picture(400, 400, scale: 2) { c in
            let m = p(200, 200)
            c.drawRadialGradient(gradient([rgb(glow, 0.75), rgb(glow, 0.22), rgb(glow, 0)], [0.25, 0.5, 1]), startCenter: m, startRadius: 0, endCenter: m, endRadius: 200, options: [])
            c.addEllipse(in: CGRect(x: 145, y: 145, width: 110, height: 110)); c.clip()
            c.drawRadialGradient(gradient(body.map { rgb($0) }, [0, 0.6, 1]), startCenter: p(185, 218), startRadius: 0, endCenter: m, endRadius: 62, options: [.drawsAfterEndLocation])
        }
    }

    /// Two sets of rays that take turns, so the sun seems to shimmer.
    static let rays: [SKTexture] = [0, 1].map { set in
        picture(400, 400) { c in
            c.translateBy(x: 200, y: 200)
            for i in 0..<12 {
                c.saveGState(); c.rotate(by: (CGFloat(i) + CGFloat(set) / 2) * .pi / 6)
                let long: CGFloat = i % 2 == 0 ? 126 : 104
                let path = CGMutablePath(); path.move(to: p(-8, 66)); path.addQuadCurve(to: p(0, long), control: p(-4, 84)); path.addQuadCurve(to: p(8, 66), control: p(4, 84)); path.closeSubpath()
                c.addPath(path); c.clip()
                c.drawLinearGradient(gradient([rgb(0xFFD04A, 0.95), rgb(0xFFE28A, 0.35)], [0, 1]), start: p(0, 66), end: p(0, long), options: [])
                c.restoreGState()
            }
        }
    }

    /// Faint warm light falling across the screen from the top left.
    static let beams = picture(480, 300) { c in
        c.drawRadialGradient(gradient([rgb(0xFFE9A8, 0.9), rgb(0xFFE9A8, 0.35), rgb(0xFFE9A8, 0)], [0, 0.4, 1]), startCenter: p(60, 280), startRadius: 0, endCenter: p(60, 280), endRadius: 470, options: [])
    }

    /// The evening sky, stretched over the whole screen.
    static let sunsetSky = picture(8, 400) { c in
        c.drawLinearGradient(gradient([rgb(0xFF8A3D, 0.72), rgb(0xFF7A66, 0.6), rgb(0xD85F9E, 0.46), rgb(0x6D4BB0, 0.36), rgb(0x2B2E74, 0.42)], [0, 0.22, 0.48, 0.75, 1]), start: .zero, end: p(0, 400), options: [])
    }
    static let firefly = picture(32, 32, scale: 2) { c in
        c.drawRadialGradient(gradient([rgb(0xFFFFE0), rgb(0xFFF07A, 0.9), rgb(0xD8F05A, 0.3), rgb(0xD8F05A, 0)], [0, 0.14, 0.4, 1]), startCenter: p(16, 16), startRadius: 0, endCenter: p(16, 16), endRadius: 16, options: [])
    }

    // MARK: - Sea

    /// A long strip of waves that repeats every `period`, so it can slide sideways for ever.
    static func wave(width: CGFloat, height: CGFloat, period: CGFloat, rise: CGFloat, top: UInt32, bottom: UInt32, alpha: CGFloat) -> SKTexture {
        picture(width, height, scale: 2) { c in
            func crest(_ x: CGFloat) -> CGFloat { let a = x / period * 2 * .pi; return height - 5 - rise + (sin(a) + sin(a * 2 + 1) * 0.35) * rise * 0.72 }
            let line = CGMutablePath(); line.move(to: p(0, crest(0)))
            for x in stride(from: CGFloat(4), through: width + 4, by: 4) { line.addLine(to: p(x, crest(x))) }
            let body = line.mutableCopy()!; body.addLine(to: p(width + 4, 0)); body.addLine(to: .zero); body.closeSubpath()
            c.saveGState(); c.addPath(body); c.clip()
            c.drawLinearGradient(gradient([rgb(bottom, alpha), rgb(top, alpha)], [0, 1]), start: .zero, end: p(0, height), options: [])
            c.setStrokeColor(rgb(0xFFFFFF, 0.22)); c.setLineWidth(1.6)
            for x in stride(from: period * 0.2, to: width, by: period) {        // glints on the water
                for (dx, dy, w) in [(CGFloat(0), CGFloat(20), CGFloat(26)), (period * 0.45, 32, 18), (period * 0.7, 25, 12)] {
                    c.move(to: p(x + dx, crest(x + dx) - dy)); c.addLine(to: p(x + dx + w, crest(x + dx) - dy)); c.strokePath()
                }
            }
            c.restoreGState()
            c.addPath(line); c.setStrokeColor(rgb(0xFFFFFF, 0.85)); c.setLineWidth(3.2); c.strokePath()
        }
    }

    /// A little sailing boat (70 × 78).
    static let boatSize = CGSize(width: 70, height: 78)
    static let boat = VisitorArt.texture(70, 78) { c in
        VisitorArt.line(c, p(34, 16), p(34, 74), 2.4, rgb(0x8A5A3A))
        shape(c, rgb(0xFFFFFF)) { $0.move(to: p(37, 72)); $0.addQuadCurve(to: p(63, 24), control: p(58, 48)); $0.addLine(to: p(37, 24)) }
        shape(c, rgb(0xFF6F61)) { $0.move(to: p(37, 48)); $0.addLine(to: p(55.6, 42)); $0.addQuadCurve(to: p(60, 33), control: p(58.5, 38)); $0.addLine(to: p(37, 40)) }
        shape(c, rgb(0xFFD166)) { $0.move(to: p(31, 66)); $0.addQuadCurve(to: p(10, 24), control: p(14, 42)); $0.addLine(to: p(31, 24)) }
        shape(c, rgb(0x3E7CC9)) { $0.move(to: p(3, 19)); $0.addLine(to: p(67, 19)); $0.addQuadCurve(to: p(52, 4), control: p(63, 6)); $0.addLine(to: p(18, 4)); $0.addQuadCurve(to: p(3, 19), control: p(7, 6)) }
        c.setStrokeColor(rgb(0xFFFFFF)); c.setLineWidth(2.4); c.move(to: p(6, 15.5)); c.addLine(to: p(64.6, 15.5)); c.strokePath()
        shape(c, rgb(0xFF6F61)) { $0.move(to: p(34, 77)); $0.addLine(to: p(22, 73)); $0.addLine(to: p(34, 70)) }
    }

    /// A leaping dolphin, facing right (88 × 50).
    static let dolphinSize = CGSize(width: 88, height: 50)
    static let dolphin = VisitorArt.texture(88, 50) { c in
        let blue = rgb(0x4E8FBF), deep = rgb(0x3A749F)
        shape(c, deep) { $0.move(to: p(15, 17)); $0.addQuadCurve(to: p(0, 24), control: p(6, 24)); $0.addQuadCurve(to: p(6, 14), control: p(6, 18)); $0.addQuadCurve(to: p(2, 3), control: p(6, 8)); $0.addQuadCurve(to: p(16, 12), control: p(11, 5)) }
        shape(c, deep) { $0.move(to: p(36, 34)); $0.addQuadCurve(to: p(30, 48), control: p(36, 42)); $0.addQuadCurve(to: p(52, 35), control: p(44, 46)) }
        shape(c, blue) { $0.move(to: p(12, 15)); $0.addCurve(to: p(74, 28), control1: p(28, 42), control2: p(58, 42)); $0.addQuadCurve(to: p(87, 18.5), control: p(79, 21)); $0.addQuadCurve(to: p(74, 16), control: p(84, 14)); $0.addCurve(to: p(12, 15), control1: p(54, 12), control2: p(32, 18)) }
        shape(c, rgb(0xE4F2FA)) { $0.move(to: p(26, 17.6)); $0.addCurve(to: p(82, 17), control1: p(44, 24), control2: p(64, 22)); $0.addQuadCurve(to: p(74, 16), control: p(80, 15)); $0.addCurve(to: p(26, 17.6), control1: p(56, 12), control2: p(38, 15)) }
        shape(c, deep) { $0.move(to: p(56, 20)); $0.addQuadCurve(to: p(46, 5), control: p(47, 14)); $0.addQuadCurve(to: p(64, 19), control: p(58, 9)) }
        oval(c, 70, 25.4, 3.2, 3.6, rgb(0x14232E)); oval(c, 70.7, 26.3, 1.1, 1.1, rgb(0xFFFFFF))
        c.setStrokeColor(rgb(0x2C5C80)); c.setLineWidth(1); c.move(to: p(84, 18.2)); c.addQuadCurve(to: p(73, 20.6), control: p(77, 18)); c.strokePath()
    }

    // MARK: - Bubbles

    static let bubble = VisitorArt.texture(44, 44) { c in
        let box = CGRect(x: 2, y: 2, width: 40, height: 40)
        c.saveGState(); c.addEllipse(in: box); c.clip()
        c.drawRadialGradient(gradient([rgb(0xFFFFFF, 0.04), rgb(0xBFEFFF, 0.14), rgb(0xFFC4F0, 0.42), rgb(0x9CE8FF, 0.75)], [0, 0.62, 0.86, 1]), startCenter: p(22, 22), startRadius: 0, endCenter: p(22, 22), endRadius: 20, options: [])
        c.restoreGState()
        c.setStrokeColor(rgb(0xFFFFFF, 0.75)); c.setLineWidth(1.1); c.strokeEllipse(in: box)
        oval(c, 14.5, 31, 10, 5.4, rgb(0xFFFFFF, 0.92), 0.75); oval(c, 30, 12, 4.4, 2.6, rgb(0xFFFFFF, 0.7), 0.7)
    }
    /// The little burst when a bubble pops.
    static let pop: [SKTexture] = [CGFloat(0.55), 0.8, 1].map { t in
        VisitorArt.texture(44, 44) { c in
            for i in 0..<9 {
                let a = CGFloat(i) / 9 * 2 * .pi, r = 20 * t
                oval(c, 22 + cos(a) * r, 22 + sin(a) * r, 3.4 * (1.3 - t), 3.4 * (1.3 - t), rgb(0xE8FBFF))
            }
        }
    }

    // MARK: - Sand, and what lies on it

    static let sand = VisitorArt.texture(120, 14) { c in
        let path = CGMutablePath(); path.move(to: .zero)
        path.addCurve(to: p(44, 12), control1: p(14, 1), control2: p(26, 11)); path.addCurve(to: p(82, 10), control1: p(58, 13.4), control2: p(68, 9)); path.addCurve(to: p(120, 0), control1: p(98, 11), control2: p(108, 1)); path.closeSubpath()
        c.addPath(path); c.clip()
        c.drawLinearGradient(gradient([rgb(0xDDAF6A), rgb(0xF0CE90), rgb(0xFBE7BC)], [0, 0.6, 1]), start: .zero, end: p(0, 13), options: [])
        for i in 0..<70 { let n = CGFloat(i); oval(c, (n * 37.3).truncatingRemainder(dividingBy: 120), (n * 5.7).truncatingRemainder(dividingBy: 12), 1, 0.9, rgb(i % 3 == 0 ? 0xFFF6DE : 0xBF8F4E, 0.7)) }
    }
    static let grain = VisitorArt.texture(8, 8) { c in oval(c, 4, 4, 7, 7, rgb(0xE2B672)); oval(c, 3.2, 5, 3, 2.6, rgb(0xFBE7BC)) }

    struct Ornament { let texture: SKTexture, size: CGSize }
    private static func ornament(_ w: CGFloat, _ h: CGFloat, _ draw: (CGContext) -> Void) -> Ornament { Ornament(texture: VisitorArt.texture(w, h, draw), size: CGSize(width: w, height: h)) }
    /// Small things found on any sand…
    static let finds: [Ornament] = [
        ornament(26, 22) { c in                                                   // scallop shell
            shape(c, rgb(0xE77F8E)) { $0.move(to: p(9, 5)); $0.addLine(to: p(6, 1)); $0.addLine(to: p(20, 1)); $0.addLine(to: p(17, 5)) }
            for i in 0..<5 { let a = CGFloat(i) * 0.42 - 0.84; VisitorArt.line(c, p(13, 5), p(13 + sin(a) * 11, 5 + cos(a) * 12), 6, rgb(i % 2 == 0 ? 0xFFB3B8 : 0xFFCFCB)) }
            for i in 0..<4 { let a = CGFloat(i) * 0.42 - 0.63; VisitorArt.line(c, p(13, 4), p(13 + sin(a) * 11.6, 4 + cos(a) * 13), 0.9, rgb(0xDD6E80, 0.8)) }
        },
        ornament(28, 26) { c in                                                   // starfish
            func star(_ r: CGFloat, _ color: CGColor, _ w: CGFloat) { for i in 0..<5 { let a = CGFloat(i) * 2 * .pi / 5 + 0.2; VisitorArt.line(c, p(14, 13), p(14 + sin(a) * r, 13 + cos(a) * r), w, color) } }
            star(8.8, rgb(0xE8703A), 7); star(8.6, rgb(0xFF9458), 4.6)
            for i in 0..<5 { let a = CGFloat(i) * 2 * .pi / 5 + 0.2; oval(c, 14 + sin(a) * 6, 13 + cos(a) * 6, 1.6, 1.6, rgb(0xFFE0B8)) }
            oval(c, 12, 14, 1.8, 2.2, rgb(0x4A2412)); oval(c, 16.4, 14, 1.8, 2.2, rgb(0x4A2412))
        }
    ]
    /// …and taller ones, for the Dock and roomy windows.
    static let castles: [Ornament] = [
        ornament(64, 52) { c in                                                   // sandcastle
            let light = rgb(0xF6D79C), mid = rgb(0xE7BD78), dark = rgb(0xC8995A)
            func tower(_ x: CGFloat, _ w: CGFloat, _ h: CGFloat) {
                c.setFillColor(mid); c.fill(CGRect(x: x, y: 0, width: w, height: h)); c.setFillColor(light); c.fill(CGRect(x: x, y: 0, width: w * 0.45, height: h))
                for i in 0..<3 { let s = w / 5; c.setFillColor(i == 0 ? light : mid); c.fill(CGRect(x: x + CGFloat(i) * 2 * s, y: h, width: s, height: 4)) }
            }
            tower(23, 18, 32); tower(6, 15, 21); tower(43, 15, 21)
            c.setFillColor(dark); c.fill(CGRect(x: 28, y: 0, width: 8, height: 8)); oval(c, 32, 8, 8, 8, dark)
            for x in [CGFloat(13.5), 50.5] { oval(c, x, 13, 3.6, 5.4, dark) }; oval(c, 32, 23, 4, 6, dark)
            VisitorArt.line(c, p(32, 33), p(32, 50), 1.4, rgb(0x8A5A3A)); shape(c, rgb(0xFF6F61)) { $0.move(to: p(32.6, 50)); $0.addLine(to: p(45, 45.6)); $0.addLine(to: p(32.6, 41)) }
        },
        ornament(74, 74) { c in                                                   // beach umbrella and a ball of shade
            VisitorArt.line(c, p(31, 0), p(39, 66), 2.6, rgb(0xB98556))
            c.translateBy(x: 39, y: 40); c.rotate(by: -0.12)
            for i in 0..<6 {
                func rim(_ u: CGFloat) -> CGFloat { -cos(u * .pi) * 33 }
                let a = CGFloat(i) / 6, b = CGFloat(i + 1) / 6
                shape(c, rgb([0xFF6F61, 0xFFF6E5][i % 2])) { $0.move(to: p(0, 27)); $0.addQuadCurve(to: p(rim(a), 0), control: p(rim(a) * 0.86, 22)); $0.addQuadCurve(to: p(rim(b), 0), control: p((rim(a) + rim(b)) / 2, 5)); $0.addQuadCurve(to: p(0, 27), control: p(rim(b) * 0.86, 22)) }
            }
            oval(c, 0, 28, 4, 4, rgb(0xFFD166))
        },
        ornament(36, 34) { c in                                                   // bucket and spade
            VisitorArt.line(c, p(29, 2), p(31, 26), 2.4, rgb(0xFFD166)); oval(c, 31.4, 28, 8, 4, rgb(0xFFD166))
            shape(c, rgb(0x2FA7C4)) { $0.move(to: p(3, 21)); $0.addLine(to: p(25, 21)); $0.addLine(to: p(21.6, 0)); $0.addLine(to: p(6.4, 0)) }
            oval(c, 14, 21, 22, 5, rgb(0xF0CE90)); c.setStrokeColor(rgb(0x1F87A2)); c.setLineWidth(1.6); c.strokeEllipse(in: CGRect(x: 3, y: 18.5, width: 22, height: 5))
            c.setStrokeColor(rgb(0xFFFFFF)); c.addArc(center: p(14, 21), radius: 10.4, startAngle: 0.1, endAngle: .pi - 0.1, clockwise: false); c.strokePath()
            oval(c, 14, 10, 6, 6, rgb(0xFFFFFF, 0.9))
        }
    ]

    // MARK: - Beach visitors

    static let crabSize = CGSize(width: 62, height: 42)
    private static func crab(_ step: CGFloat, clawsUp: Bool) -> SKTexture {
        VisitorArt.texture(62, 42) { c in
            let red = rgb(0xF0583F), dark = rgb(0xCB3F2B)
            for side in [CGFloat(-1), 1] {
                for i in 0..<3 {
                    let k = CGFloat(i), lift = (i % 2 == 0 ? step : -step) * 1.6
                    let knee = p(31 + side * (17 + k * 2.6), 13 - k * 2 + lift), foot = p(31 + side * (21 + k * 1.2 - k * 3.4), 2 + max(0, lift))
                    VisitorArt.line(c, p(31 + side * 11, 13), knee, 2.8, dark); VisitorArt.line(c, knee, foot, 2.2, dark)
                }
                let e = p(31 + side * 20, 19), h = clawsUp ? p(31 + side * 23, 33) : p(31 + side * 24, 23)
                VisitorArt.line(c, p(31 + side * 13, 16), e, 3.6, dark); VisitorArt.line(c, e, h, 3.6, dark)
                oval(c, h.x, h.y + 2, 11, 12, red); shape(c, dark) { $0.move(to: p(h.x, h.y + 3)); $0.addLine(to: p(h.x - side * 3.4, h.y + 9)); $0.addLine(to: p(h.x + side * 0.8, h.y + 9.4)) }
                VisitorArt.line(c, p(31 + side * 6, 22), p(31 + side * 7, 30), 2.2, red)
                oval(c, 31 + side * 7, 32, 8, 8, rgb(0xFFFFFF)); oval(c, 31 + side * 7 + 0.8, 32, 3.8, 4.4, rgb(0x24141A)); oval(c, 31 + side * 7 + 1.7, 33.4, 1.3, 1.3, rgb(0xFFFFFF))
            }
            oval(c, 31, 15, 34, 21, dark); oval(c, 31, 16.2, 33, 18.6, red); oval(c, 25, 21, 11, 4, rgb(0xFF9A84, 0.8), 0.2)
            c.setStrokeColor(rgb(0x7A1F16)); c.setLineWidth(1.4); c.addArc(center: p(31, 15.4), radius: 4.4, startAngle: .pi * 1.12, endAngle: .pi * 1.88, clockwise: false); c.strokePath()
            for x in [CGFloat(21), 41] { oval(c, x, 13, 4.4, 2.8, rgb(0xFFB0A0, 0.8)) }
        }
    }
    static let crabWalk = [CGFloat(1), -1].map { crab($0, clawsUp: false) }, crabWave = [crab(0, clawsUp: true), crab(0, clawsUp: false)]

    static let turtleSize = CGSize(width: 66, height: 40)
    private static func turtle(_ step: CGFloat) -> SKTexture {
        VisitorArt.texture(66, 40) { c in
            let skin = rgb(0x8CC76A), shade = rgb(0x6BA44D), shell = rgb(0x3F8F6B), deep = rgb(0x2E7053)
            shape(c, shade) { $0.move(to: p(9, 12)); $0.addLine(to: p(1, 8)); $0.addLine(to: p(10, 8)) }
            for (x, s, col) in [(CGFloat(17), -step, shade), (43, step, shade), (21, step, skin), (47, -step, skin)] { VisitorArt.line(c, p(x, 12), p(x + s * 5, 3.6), 7, col) }
            VisitorArt.line(c, p(47, 14), p(55, 23), 8, skin); oval(c, 57, 26, 15, 13, skin)
            shape(c, shell) { $0.move(to: p(7, 11)); $0.addCurve(to: p(51, 11), control1: p(8, 42), control2: p(50, 42)) }
            c.saveGState(); let clip = CGMutablePath(); clip.move(to: p(7, 11)); clip.addCurve(to: p(51, 11), control1: p(8, 42), control2: p(50, 42)); clip.closeSubpath(); c.addPath(clip); c.clip()
            for (x, y, w) in [(CGFloat(29), CGFloat(25), CGFloat(14)), (15, 18, 11), (43, 18, 11), (29, 13, 13)] { oval(c, x, y, w, w * 0.78, rgb(0x74BE8C)) }
            c.restoreGState()
            VisitorArt.line(c, p(7, 11), p(51, 11), 3.6, deep)
            oval(c, 59.4, 28, 3, 3.6, rgb(0x1E2A1A)); oval(c, 60, 29, 1, 1, rgb(0xFFFFFF)); oval(c, 56.6, 23.6, 3.6, 2.2, rgb(0xFF9E8A, 0.7))
            c.setStrokeColor(rgb(0x3F6B2C)); c.setLineWidth(1.1); c.addArc(center: p(60.4, 24.8), radius: 2.6, startAngle: .pi * 1.1, endAngle: .pi * 1.8, clockwise: false); c.strokePath()
        }
    }
    static let turtleWalk = [CGFloat(1), 0, -1, 0].map(turtle)

    static let flamingoSize = CGSize(width: 64, height: 98)
    private static func flamingo(_ step: CGFloat, resting: Bool = false) -> SKTexture {
        VisitorArt.texture(64, 98) { c in
            let pink = rgb(0xFF8FA8), deep = rgb(0xEE6A8A), leg = rgb(0xE8738F)
            if resting {
                VisitorArt.line(c, p(26, 42), p(27, 3), 2.4, leg); VisitorArt.line(c, p(27, 2.4), p(34, 2.4), 2.2, leg)
                VisitorArt.line(c, p(29, 42), p(39, 30), 2.4, leg); VisitorArt.line(c, p(39, 30), p(28, 25), 2.4, leg)
            } else {
                for (hip, s) in [(CGFloat(24), step), (29, -step)] {
                    let foot = p(hip + s * 7, 3 + max(0, s) * 3), knee = p(hip + s * 5, 23)
                    VisitorArt.line(c, p(hip, 42), knee, 2.4, leg); VisitorArt.line(c, knee, foot, 2.4, leg); VisitorArt.line(c, foot, p(foot.x + 7, foot.y - 0.6), 2.2, leg)
                }
            }
            shape(c, deep) { $0.move(to: p(20, 56)); $0.addLine(to: p(2, 44)); $0.addLine(to: p(18, 41)) }
            oval(c, 25, 49, 34, 23, pink, -0.1); oval(c, 21, 50, 24, 13, deep, -0.15); oval(c, 22, 52, 21, 9, rgb(0xFFB3C4), -0.15)
            c.setStrokeColor(pink); c.setLineWidth(6.4); c.move(to: p(38, 50)); c.addCurve(to: p(42, 72), control1: p(56, 56), control2: p(50, 64)); c.addCurve(to: p(46, 90), control1: p(35, 80), control2: p(37, 90)); c.strokePath()
            oval(c, 47, 88.6, 13, 11.6, pink)
            shape(c, rgb(0xFFF0E6)) { $0.move(to: p(52, 92)); $0.addQuadCurve(to: p(60, 82), control: p(60, 90)); $0.addLine(to: p(55, 82)); $0.addLine(to: p(51.6, 85)) }
            shape(c, rgb(0x2D2430)) { $0.move(to: p(60, 84)); $0.addQuadCurve(to: p(57, 76), control: p(61, 78)); $0.addLine(to: p(54.8, 83)) }
            oval(c, 48.4, 90, 2.8, 3.2, rgb(0x2D2430)); oval(c, 49, 90.8, 1, 1, rgb(0xFFFFFF))
        }
    }
    static let flamingoWalk = [CGFloat(1), 0, -1, 0].map { flamingo($0) }, flamingoRest = flamingo(0, resting: true)

    /// A child in a sun hat with an ice cream.
    struct Beachwear { let top: UInt32, stripe: UInt32, shorts: UInt32, band: UInt32, ice: UInt32 }
    static let beachwear = [Beachwear(top: 0xFFFFFF, stripe: 0x3E9FD0, shorts: 0xFF6F61, band: 0xFF6F61, ice: 0xFF9EB5),
                            Beachwear(top: 0xFFD94F, stripe: 0xFFF3C0, shorts: 0x2FA7A0, band: 0x2FA7A0, ice: 0xB8E6C1),
                            Beachwear(top: 0xFF9EB5, stripe: 0xFFE0E8, shorts: 0x5A7BD8, band: 0x5A7BD8, ice: 0xFFE9A8)]
    static let childSize = CGSize(width: 62, height: 84)
    private static var childCache: [String: SKTexture] = [:]
    static func child(step s: CGFloat, licking: Bool, _ index: Int) -> SKTexture {
        let key = "\(s)\(licking)\(index)"
        if let t = childCache[key] { return t }
        let o = beachwear[index]
        let t = VisitorArt.texture(childSize.width, childSize.height) { c in
            let skin = rgb(0xC98A5E), hair = rgb(0x2B1B17)
            for (hip, k) in [(CGFloat(26), -s), (31, s)] {
                let foot = p(hip + k * 7, 4 + (k < 0 ? abs(k) * 2 : 0))
                VisitorArt.line(c, p(hip, 22), foot, 5.4, skin); oval(c, foot.x + 2, foot.y - 1, 11, 4.4, rgb(o.band))
                VisitorArt.line(c, p(hip, 23), p(hip + k * 3, 15.6), 8.4, rgb(o.shorts))
            }
            let body = CGMutablePath(); body.move(to: p(23, 43)); body.addQuadCurve(to: p(20, 22), control: p(20, 32)); body.addLine(to: p(37, 22)); body.addQuadCurve(to: p(34, 43), control: p(37, 32)); body.closeSubpath()
            c.saveGState(); c.addPath(body); c.clip(); c.setFillColor(rgb(o.top)); c.fill(CGRect(x: 0, y: 20, width: 62, height: 26))
            c.setFillColor(rgb(o.stripe)); for y in [CGFloat(25), 31, 37] { c.fill(CGRect(x: 0, y: y, width: 62, height: 2.8)) }; c.restoreGState()
            oval(c, 26, 52, 21, 22, hair); oval(c, 30, 51, 18.6, 18.6, skin); oval(c, 21.6, 46, 9, 12, hair)
            oval(c, 31.4, 52, 2.6, 3.4, rgb(0x1E1414)); oval(c, 36.8, 52, 2.4, 3.4, rgb(0x1E1414)); oval(c, 32, 53, 0.9, 0.9, rgb(0xFFFFFF)); oval(c, 37.3, 53, 0.9, 0.9, rgb(0xFFFFFF))
            oval(c, 29, 47.6, 4, 2.4, rgb(0xF08A7A, 0.6))
            if licking { oval(c, 36, 46.6, 4.4, 4, rgb(0x8E2F33)); oval(c, 38, 46, 4.4, 2.6, rgb(0xFF7F8E)) } else {
                c.setLineWidth(1.3); c.setStrokeColor(rgb(0x7A2F28)); c.addArc(center: p(34.4, 48.6), radius: 2.8, startAngle: .pi * 1.1, endAngle: .pi * 1.9, clockwise: false); c.strokePath() }
            oval(c, 28.6, 60, 40, 8.6, rgb(0xE7BE74), 0.1)                         // straw hat
            shape(c, rgb(0xF6DA9C)) { $0.move(to: p(17, 60)); $0.addCurve(to: p(39, 62.4), control1: p(17, 79), control2: p(37, 80)) }
            VisitorArt.line(c, p(18, 62), p(38.4, 64), 3.6, rgb(o.band)); oval(c, 28.6, 59.4, 39, 4.6, rgb(0xF2D08E), 0.1)
            let hand = licking ? p(44, 37) : p(45, 33)
            VisitorArt.line(c, p(33, 39), hand, 4.8, skin)
            shape(c, rgb(0xE0A050)) { $0.move(to: p(hand.x, hand.y - 5)); $0.addLine(to: p(hand.x - 4.4, hand.y + 6)); $0.addLine(to: p(hand.x + 4.4, hand.y + 6)) }
            oval(c, hand.x, hand.y + 8.4, 10.6, 9.6, rgb(o.ice)); oval(c, hand.x - 1.8, hand.y + 10.4, 3.4, 2.4, rgb(0xFFFFFF, 0.6)); oval(c, hand.x, hand.y + 13.6, 3.2, 3.2, rgb(0xE23E4F))
            oval(c, hand.x, hand.y, 5.2, 5.2, skin)
        }
        childCache[key] = t
        return t
    }

    /// A beach ball, at eight points of a roll.
    static let ballSize = CGSize(width: 36, height: 36)
    static let ball: [SKTexture] = (0..<8).map { i in
        VisitorArt.texture(36, 36) { c in
            c.saveGState(); c.addEllipse(in: CGRect(x: 1, y: 1, width: 34, height: 34)); c.clip()
            c.translateBy(x: 18, y: 18); c.rotate(by: -CGFloat(i) / 8 * 2 * .pi)
            let colors: [UInt32] = [0xFF6F61, 0xFFFFFF, 0xFFD166, 0xFFFFFF, 0x3E9FD0, 0xFFFFFF]
            for (k, col) in colors.enumerated() {
                let a = CGFloat(k) * .pi / 3
                shape(c, rgb(col)) { $0.move(to: p(3, 4)); $0.addArc(center: .zero, radius: 20, startAngle: a, endAngle: a + .pi / 3, clockwise: false) }
            }
            oval(c, 3, 4, 7, 7, rgb(0xFFFFFF)); c.restoreGState()
            c.setStrokeColor(rgb(0x2A4A66, 0.25)); c.setLineWidth(1.2); c.strokeEllipse(in: CGRect(x: 1.6, y: 1.6, width: 32.8, height: 32.8))
            oval(c, 12, 26, 9, 5, rgb(0xFFFFFF, 0.65), 0.6)
        }
    }
}
