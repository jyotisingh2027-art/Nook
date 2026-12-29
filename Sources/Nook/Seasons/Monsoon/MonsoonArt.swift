import AppKit
import SpriteKit

/// Everything drawn for the rainy season: drops, splashes, puddles, the rainbow, and the
/// visitors who love wet weather. All in code, drawn once and shared.
enum MonsoonArt {
    private static func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x, y: y) }
    private static func rgb(_ hex: UInt32, _ a: CGFloat = 1) -> CGColor { VisitorArt.rgb(hex, a) }
    private static func oval(_ c: CGContext, _ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ color: CGColor, _ turn: CGFloat = 0) {
        VisitorArt.ellipse(c, p(x, y), w, h, color, rotate: turn)
    }
    private static func shape(_ c: CGContext, _ color: CGColor, _ build: (CGMutablePath) -> Void) {
        let path = CGMutablePath(); build(path); path.closeSubpath()
        c.setFillColor(color); c.addPath(path); c.fillPath()
    }
    private static func gradient(_ colors: [CGColor], _ stops: [CGFloat]) -> CGGradient {
        CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors as CFArray, locations: stops)!
    }

    // MARK: - Water

    /// A falling drop: a thin streak, brightest at its lower end.
    static let streak = VisitorArt.texture(4, 32) { c in
        let path = CGMutablePath()
        path.move(to: p(2, 32)); path.addQuadCurve(to: p(3.4, 3), control: p(2.6, 14))
        path.addArc(center: p(2, 2.6), radius: 1.4, startAngle: 0, endAngle: .pi, clockwise: true)
        path.addQuadCurve(to: p(2, 32), control: p(1.4, 14))
        c.addPath(path); c.clip()
        c.drawLinearGradient(gradient([rgb(0xF4FAFF, 1), rgb(0xCFE4F7, 0.75), rgb(0xCFE4F7, 0)], [0, 0.35, 1]), start: .zero, end: p(0, 32), options: [])
    }

    /// A round bead of water, for drips and flying droplets.
    static let bead = VisitorArt.texture(12, 12) { c in
        c.saveGState(); c.addEllipse(in: CGRect(x: 1, y: 1, width: 10, height: 10)); c.clip()
        c.drawLinearGradient(gradient([rgb(0xE8F5FF, 0.95), rgb(0x8FBFE6, 0.9)], [0, 1]), start: p(6, 1), end: p(6, 11), options: [])
        c.restoreGState()
        oval(c, 4.4, 7.8, 3, 2.4, rgb(0xFFFFFF, 0.95), 0.6)
    }

    /// Three moments of a drop hitting something hard.
    static let splash: [SKTexture] = [0.25, 0.6, 1].map { (t: CGFloat) in
        VisitorArt.texture(30, 18) { c in
            let fade = 1.1 - t * 0.7
            c.setStrokeColor(rgb(0xDCEEFF, 0.8 * fade)); c.setLineWidth(1.3 * fade)
            let w = 5 + 20 * t
            c.strokeEllipse(in: CGRect(x: 15 - w / 2, y: 2, width: w, height: 1.5 + 2.5 * t))
            for (a, r) in [(CGFloat(0.5), CGFloat(13)), (1.05, 10), (1.6, 13), (2.15, 10), (2.65, 13)] {
                let up = sin(a) * r * t * 1.7 - 9 * t * t
                oval(c, 15 + cos(a) * r * t, 3 + max(0, up), 2.8 * fade, 2.8 * fade, rgb(0xEAF6FF, fade))
            }
        }
    }

    /// A ring spreading over a puddle.
    static let ripple = VisitorArt.texture(40, 10) { c in
        c.setStrokeColor(rgb(0xFFFFFF, 0.9)); c.setLineWidth(1.2)
        c.strokeEllipse(in: CGRect(x: 2, y: 1.5, width: 36, height: 7))
    }

    /// A shallow puddle seen from the side: rounded top, flat bottom, sky reflected in it.
    static let puddle = VisitorArt.texture(120, 14) { c in
        let path = CGMutablePath()
        path.move(to: p(0, 0)); path.addCurve(to: p(28, 11), control1: p(6, 5), control2: p(14, 11))
        path.addLine(to: p(92, 11)); path.addCurve(to: p(120, 0), control1: p(106, 11), control2: p(114, 5)); path.closeSubpath()
        c.saveGState(); c.addPath(path); c.clip()
        c.drawLinearGradient(gradient([rgb(0x4E86B8, 0.75), rgb(0x86B9E0, 0.8), rgb(0xCFE8FA, 0.9)], [0, 0.6, 1]), start: .zero, end: p(0, 11), options: [])
        c.setFillColor(rgb(0xFFFFFF, 0.55))
        for (x, y, w) in [(CGFloat(30), CGFloat(8.6), CGFloat(34)), (72, 7, 14), (22, 5.4, 10)] { c.fillEllipse(in: CGRect(x: x, y: y, width: w, height: 1.3)) }
        c.restoreGState()
    }

    /// A soft full rainbow (half circle), fading at its feet.
    static let rainbow: SKTexture = {
        let w = 1200, h = 620
        let c = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        let bands: [UInt32] = [0xA98BEB, 0x7F9CF5, 0x6FD0F0, 0x86E0A0, 0xFFE57A, 0xFFB566, 0xFF7F8A]
        var colors = [rgb(0xA98BEB, 0)], stops: [CGFloat] = [0.76]
        for (i, b) in bands.enumerated() { colors.append(rgb(b, 0.85)); stops.append(0.785 + CGFloat(i) * 0.031) }
        colors.append(rgb(0xFF7F8A, 0)); stops.append(1)
        c.drawRadialGradient(gradient(colors, stops), startCenter: p(600, 0), startRadius: 0, endCenter: p(600, 0), endRadius: 598, options: [])
        c.setBlendMode(.destinationIn)
        c.drawLinearGradient(gradient([rgb(0, 0), rgb(0, 1)], [0, 1]), start: .zero, end: p(0, 260), options: [.drawsAfterEndLocation])
        return SKTexture(cgImage: c.makeImage()!)
    }()

    /// A forked bolt of lightning, different each time.
    static func bolt(height: CGFloat) -> SKTexture {
        VisitorArt.texture(220, height) { c in
            func strike(_ from: CGPoint, _ length: CGFloat, _ lean: CGFloat, _ width: CGFloat, _ depth: Int) {
                var pts = [from], at = from
                while at.y > from.y - length {
                    at = p(at.x + lean + .random(in: -13...13), at.y - .random(in: 14...28)); pts.append(at)
                    if depth < 2, Double.random(in: 0...1) < 0.2 { strike(at, length * 0.28, .random(in: 6...14) * (Bool.random() ? 1 : -1), width * 0.5, depth + 1) }
                }
                for (w, col) in [(width * 5, rgb(0xB9B4FF, 0.18)), (width * 2.4, rgb(0xD5D4FF, 0.45)), (width, rgb(0xFFFFFF, 1))] {
                    c.setLineWidth(w); c.setStrokeColor(col); c.addLines(between: pts); c.strokePath()
                }
            }
            strike(p(110, height - 4), height - 40, 0, 2.6, 0)
        }
    }

    // MARK: - Frog (40 × 34)

    static let frogSize = CGSize(width: 40, height: 34)
    private static func frog(leap: Bool, puffed: Bool = false) -> SKTexture {
        VisitorArt.texture(frogSize.width, frogSize.height) { c in
            let green = rgb(0x6DBB4A), dark = rgb(0x4C9636), belly = rgb(0xE6F2B8)
            if leap {
                VisitorArt.line(c, p(12, 14), p(5, 9), 5, dark); VisitorArt.line(c, p(5, 9), p(2.5, 3), 3, dark)
                VisitorArt.line(c, p(26, 14), p(32, 8), 3, dark)
                oval(c, 19, 17, 25, 14, green, 0.35); oval(c, 21, 14, 17, 7, belly, 0.35)
            } else {
                oval(c, 10, 7.5, 15, 11, dark, 0.35)
                oval(c, 18, 11, 24, 16, green, 0.3); oval(c, 23, 8.5, 14, 10, belly, 0.3)
                oval(c, 9, 3, 13, 3.6, green); VisitorArt.line(c, p(25, 8), p(26.5, 3), 3.4, green); oval(c, 28, 2.7, 7, 2.8, green)
                if puffed { oval(c, 31, 10.5, 12, 10, rgb(0xF4F9D0)) }
            }
            let hx: CGFloat = leap ? 30 : 27, hy: CGFloat = leap ? 23 : 18
            oval(c, hx, hy, 17, 12, green); oval(c, hx + 1, hy - 3, 14, 5, belly)
            for dx in [CGFloat(-3), 4.5] {
                oval(c, hx + dx, hy + 6, 7.4, 7.4, green); oval(c, hx + dx + 0.6, hy + 6.4, 5, 5, rgb(0xFFFFFF)); oval(c, hx + dx + 1.4, hy + 6.4, 2.8, 3.2, rgb(0x22301A))
                oval(c, hx + dx + 1.9, hy + 7.3, 1, 1, rgb(0xFFFFFF))
            }
            c.setStrokeColor(rgb(0x356B25)); c.setLineWidth(1)
            c.move(to: p(hx - 3, hy - 1)); c.addQuadCurve(to: p(hx + 7.4, hy + 0.4), control: p(hx + 3, hy - 3.6)); c.strokePath()
            oval(c, hx - 2.4, hy - 1.4, 3, 1.8, rgb(0xF7A6A0, 0.8))
            for (x, y) in [(CGFloat(12), CGFloat(15)), (17, 17.5), (9, 11)] { oval(c, x, y + (leap ? 3 : 0), 2.6, 2, dark) }
        }
    }
    static let frogSit = frog(leap: false), frogCroak = frog(leap: false, puffed: true), frogLeap = frog(leap: true)

    // MARK: - Ducks (50 × 46; ducklings use the same frames, smaller)

    static let duckSize = CGSize(width: 50, height: 46)
    private static func duck(_ step: CGFloat, baby: Bool) -> SKTexture {
        VisitorArt.texture(duckSize.width, duckSize.height) { c in
            let coat = rgb(baby ? 0xFFD95A : 0xFFFFFF), shade = rgb(baby ? 0xF2B93A : 0xD9E3EE), orange = rgb(0xF28C28)
            for (hip, s) in [(CGFloat(21), step), (26, -step)] {
                VisitorArt.line(c, p(hip, 12), p(hip + s * 4, 4), 2.4, orange)
                shape(c, orange) { $0.move(to: p(hip + s * 4 - 2, 4.4)); $0.addLine(to: p(hip + s * 4 + 6, 1.4)); $0.addLine(to: p(hip + s * 4 - 2, 1.4)) }
            }
            c.translateBy(x: 24, y: 12); c.rotate(by: step * 0.05); c.translateBy(x: -24, y: -12)
            shape(c, coat) {                                                    // body with a perky tail
                $0.move(to: p(4, 25)); $0.addCurve(to: p(24, 9), control1: p(6, 14), control2: p(14, 9))
                $0.addCurve(to: p(39, 22), control1: p(34, 9), control2: p(40, 14)); $0.addCurve(to: p(14, 23), control1: p(36, 27), control2: p(22, 26))
            }
            oval(c, 35, 26, baby ? 13 : 9, 18, coat, -0.12)
            oval(c, 21, 18, 20, 10, shade, 0.18); oval(c, 22, 19.4, 17, 7.6, coat, 0.18)
            let r: CGFloat = baby ? 18 : 15
            oval(c, 36, 35, r, r, coat)
            shape(c, orange) { $0.move(to: p(41, 37)); $0.addQuadCurve(to: p(49.5, 33.4), control: p(46, 37)); $0.addQuadCurve(to: p(41, 31.4), control: p(46, 31)) }
            oval(c, 38.6, 37, 2.6, 3, rgb(0x2A2230)); oval(c, 39.1, 37.9, 0.9, 0.9, rgb(0xFFFFFF))
            oval(c, 36.4, 32.4, 3.4, 2, rgb(0xFF9E9E, 0.55))
        }
    }
    static let duckWalk = [CGFloat(1), 0, -1, 0].map { duck($0, baby: false) }
    static let ducklingWalk = [CGFloat(1), 0, -1, 0].map { duck($0, baby: true) }

    // MARK: - Child with an umbrella (66 × 92)

    struct Raincoat { let coat: UInt32, coatShade: UInt32, boots: UInt32, umbrella: [UInt32] }
    static let raincoats = [
        Raincoat(coat: 0xFFCB3D, coatShade: 0xE9A91F, boots: 0x3E7CC9, umbrella: [0xE8505B, 0xFFF3E6]),
        Raincoat(coat: 0xF2789F, coatShade: 0xD65882, boots: 0xFFCB3D, umbrella: [0x5BB5D6, 0xFFFFFF]),
        Raincoat(coat: 0x4FB59B, coatShade: 0x36937C, boots: 0xE8505B, umbrella: [0xFFC94A, 0xFF8F5A])
    ]
    enum ChildPose { case stepA, pass, stepB, jump }
    static let childSize = CGSize(width: 66, height: 92)
    private static var childCache: [String: SKTexture] = [:]
    static func child(_ pose: ChildPose, _ index: Int) -> SKTexture {
        let key = "\(pose)\(index)"
        if let t = childCache[key] { return t }
        let o = raincoats[index]
        let t = VisitorArt.texture(childSize.width, childSize.height) { c in
            let skin = rgb(0xC98A5E), hair = rgb(0x2B1B17), boots = rgb(o.boots), coat = rgb(o.coat), shade = rgb(o.coatShade)
            let s: CGFloat = pose == .stepA ? 1 : pose == .stepB ? -1 : 0
            for (hip, k) in [(CGFloat(29), -s), (33, s)] {
                let foot = pose == .jump ? p(hip + (hip < 31 ? -5 : 5), 8) : p(hip + k * 7, 4 + abs(k) * (k < 0 ? 2 : 0))
                VisitorArt.line(c, p(hip, 24), foot, 6, skin)
                VisitorArt.line(c, p(hip + (foot.x - hip) * 0.45, 24 + (foot.y - 24) * 0.45), foot, 8, boots); oval(c, foot.x + 2, foot.y, 12, 6, boots)
            }
            shape(c, coat) {                                                     // the raincoat
                $0.move(to: p(25, 48)); $0.addQuadCurve(to: p(19, 19), control: p(20, 34)); $0.addQuadCurve(to: p(43, 19), control: p(31, 15)); $0.addQuadCurve(to: p(37, 48), control: p(42, 34))
            }
            c.setStrokeColor(shade); c.setLineWidth(1.4); c.move(to: p(33, 46)); c.addLine(to: p(34, 18)); c.strokePath()
            for y in [CGFloat(39), 32, 25] { oval(c, 36, y, 2.6, 2.6, rgb(0xFFFFFF)) }
            oval(c, 30, 55, 25, 24, coat); oval(c, 33.5, 54, 18, 18, skin)          // hood and face
            c.saveGState(); c.addEllipse(in: CGRect(x: 24.5, y: 45, width: 18, height: 18)); c.clip(); oval(c, 30, 62.5, 19, 9, hair, 0.25); c.restoreGState()
            oval(c, 34, 54.5, 2.6, 3.2, rgb(0x1E1414)); oval(c, 39.6, 54.5, 2.4, 3.2, rgb(0x1E1414))
            oval(c, 34.6, 55.5, 0.9, 0.9, rgb(0xFFFFFF)); oval(c, 40.1, 55.5, 0.9, 0.9, rgb(0xFFFFFF)); oval(c, 32, 50.6, 4, 2.4, rgb(0xF08A7A, 0.6))
            c.setLineWidth(1.3); c.setStrokeColor(rgb(0x7A2F28)); c.addArc(center: p(37, 51.4), radius: 2.7, startAngle: .pi * 1.1, endAngle: .pi * 1.9, clockwise: false); c.strokePath()
            c.setLineWidth(1.8); c.setStrokeColor(rgb(0x6B4A3A)); c.move(to: p(46, 32)); c.addLine(to: p(41, 88)); c.strokePath()      // umbrella pole
            c.addArc(center: p(48, 31.5), radius: 2.2, startAngle: .pi, endAngle: 0, clockwise: false); c.strokePath()
            VisitorArt.line(c, p(35, 42), p(44.4, 43), 6, shade); oval(c, 45.4, 43.2, 5.4, 5.4, skin)
            c.saveGState(); c.translateBy(x: 40.5, y: 68); c.rotate(by: 0.09)
            for i in 0..<6 {                                                     // striped canopy
                let a = CGFloat(i) / 6, b = CGFloat(i + 1) / 6
                func rim(_ u: CGFloat) -> CGFloat { -cos(u * .pi) * 25 }
                shape(c, rgb(o.umbrella[i % 2])) {
                    $0.move(to: p(0, 21)); $0.addQuadCurve(to: p(rim(a), 0), control: p(rim(a) * 0.86, 17))
                    $0.addQuadCurve(to: p(rim(b), 0), control: p((rim(a) + rim(b)) / 2, 4.5)); $0.addQuadCurve(to: p(0, 21), control: p(rim(b) * 0.86, 17))
                }
            }
            oval(c, 0, 21.5, 3, 3.4, rgb(0x6B4A3A)); oval(c, -9, 14, 9, 2.6, rgb(0xFFFFFF, 0.45), 0.75)
            c.restoreGState()
        }
        childCache[key] = t
        return t
    }

    // MARK: - Paper boat (58 × 38)

    static let boatSize = CGSize(width: 58, height: 38)
    static let boat = VisitorArt.texture(boatSize.width, boatSize.height) { c in
        shape(c, rgb(0xE3ECF5)) { $0.move(to: p(16, 16)); $0.addLine(to: p(29, 35)); $0.addLine(to: p(42, 16)) }
        shape(c, rgb(0xFFFFFF)) { $0.move(to: p(16, 16)); $0.addLine(to: p(29, 35)); $0.addLine(to: p(29, 14)) }
        shape(c, rgb(0xFFFFFF)) { $0.move(to: p(2, 20)); $0.addLine(to: p(14, 3)); $0.addLine(to: p(44, 3)); $0.addLine(to: p(56, 20)); $0.addLine(to: p(29, 13)) }
        shape(c, rgb(0xCBD9E8)) { $0.move(to: p(29, 13)); $0.addLine(to: p(56, 20)); $0.addLine(to: p(44, 3)); $0.addLine(to: p(29, 3)) }
        c.setStrokeColor(rgb(0x8FA9C4, 0.8)); c.setLineWidth(0.9); c.addLines(between: [p(2, 20), p(14, 3), p(44, 3), p(56, 20), p(29, 13), p(2, 20)]); c.strokePath()
        oval(c, 20, 9, 3.4, 3.4, rgb(0xF2789F)); oval(c, 23, 9, 3.4, 3.4, rgb(0xF2789F))
        shape(c, rgb(0xF2789F)) { $0.move(to: p(18.4, 8.4)); $0.addLine(to: p(21.5, 4.6)); $0.addLine(to: p(24.6, 8.4)) }
    }

    // MARK: - Peacock (150 × 110): walks with its train folded, then opens it to dance

    static let peacockSize = CGSize(width: 150, height: 110)
    private static func eye(_ c: CGContext, _ x: CGFloat, _ y: CGFloat, _ s: CGFloat, _ turn: CGFloat) {
        oval(c, x, y, 11 * s, 13 * s, rgb(0x8CC63F), turn); oval(c, x, y, 8.4 * s, 10 * s, rgb(0xD9A441), turn)
        oval(c, x, y, 6 * s, 7 * s, rgb(0x20B2AA), turn); oval(c, x, y, 3.6 * s, 4.2 * s, rgb(0x1B2A83), turn)
    }
    private static func peacock(open: CGFloat, step: CGFloat) -> SKTexture {
        VisitorArt.texture(peacockSize.width, peacockSize.height) { c in
            let blue = rgb(0x1F5FD0), deep = rgb(0x17439B), x0: CGFloat = 78
            if open > 0 {
                let rows: [(Int, CGFloat, CGFloat)] = [(17, 66, 1), (14, 51, 0.85), (11, 36, 0.7)]
                for (n, r, s) in rows {
                    func angle(_ i: Int) -> CGFloat {
                        let u = CGFloat(i) / CGFloat(n - 1) - 0.5
                        return CGFloat.pi / 2 + u * 3.27 * open
                    }
                    func tip(_ a: CGFloat) -> CGPoint { p(x0 + cos(a) * r, 30 + sin(a) * r) }
                    for i in 0..<n {
                        let end = tip(angle(i))
                        VisitorArt.line(c, p(x0, 28), end, 5 * s, rgb(0x2E8B57, 0.9))
                        VisitorArt.line(c, p(x0, 28), end, 1, rgb(0xA8D86A, 0.9))
                    }
                    for i in 0..<n { let a = angle(i), e = tip(a); eye(c, e.x, e.y, s, a - CGFloat.pi / 2) }
                }
            } else {
                shape(c, rgb(0x2E8B57)) { $0.move(to: p(80, 38)); $0.addQuadCurve(to: p(6, 12), control: p(40, 34)); $0.addQuadCurve(to: p(6, 4), control: p(0, 6)); $0.addQuadCurve(to: p(82, 24), control: p(44, 10)) }
                let spots: [(CGFloat, CGFloat, CGFloat)] = [(13, 9, 0.8), (26, 14, 0.75), (39, 19, 0.7), (51, 25, 0.6), (27, 9.5, 0.6), (42, 14, 0.6), (56, 19.5, 0.5)]
                for (x, y, s) in spots { eye(c, x, y, s, 1.2) }
            }
            for (hip, s) in [(CGFloat(78), step), (84, -step)] {
                let foot = p(hip + s * 5, 3)
                VisitorArt.line(c, p(hip, 20), foot, 2.2, rgb(0x8A7A66)); VisitorArt.line(c, p(foot.x - 2, 2.2), p(foot.x + 6, 2.2), 1.8, rgb(0x8A7A66))
            }
            oval(c, 81, 28, 30, 21, deep, 0.25); oval(c, 82, 29.5, 26, 17, blue, 0.25)
            if open == 0 { oval(c, 76, 28.5, 18, 9, rgb(0xC9A57A), 0.2) }
            c.setStrokeColor(blue); c.setLineWidth(9); c.move(to: p(90, 32)); c.addCurve(to: p(94, 62), control1: p(100, 42), control2: p(90, 50)); c.strokePath()
            oval(c, 95, 64, 12.5, 11, blue); oval(c, 97.6, 65, 6.5, 5.4, rgb(0xFFFFFF)); oval(c, 98, 65, 2.7, 3, rgb(0x14142A)); oval(c, 98.6, 65.8, 0.9, 0.9, rgb(0xFFFFFF))
            shape(c, rgb(0xE0B34A)) { $0.move(to: p(100.4, 66)); $0.addLine(to: p(107, 62.6)); $0.addLine(to: p(100.4, 61.4)) }
            for a in [CGFloat(-0.45), -0.15, 0.15] {
                let t: CGPoint = p(94 + sin(a) * 12, 69 + cos(a) * 11)
                VisitorArt.line(c, p(94, 69), t, 0.9, deep); oval(c, t.x, t.y, 3.2, 3.2, rgb(0x20B2AA)) }
        }
    }
    static let peacockWalk = [CGFloat(1), 0, -1, 0].map { peacock(open: 0, step: $0) }
    static let peacockOpening = [CGFloat(0.35), 0.7, 1].map { peacock(open: $0, step: 0) }
}
