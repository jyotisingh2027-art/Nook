import AppKit

/// Brushes for painted things: the album's covers and table, and the clouds inside the booth.
final class ScenePainter {
    let c: CGContext
    var g: PaintRandom
    let W: CGFloat = 960, H: CGFloat = 720

    init(_ ctx: CGContext, seed: UInt64) { c = ctx; g = PaintRandom(seed) }

    func r(_ a: CGFloat, _ b: CGFloat) -> CGFloat { .random(in: a...b, using: &g) }

    func pick(_ list: [UInt32]) -> UInt32 { list.randomElement(using: &g)! }

    func vignette(_ a: CGFloat = 0.35) {
        guard let grad = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB), colors: [Paint.hex(0, 0), Paint.hex(0, a)] as CFArray, locations: [0.45, 1]) else { return }
        c.drawRadialGradient(grad, startCenter: CGPoint(x: W / 2, y: H * 0.45), startRadius: 0, endCenter: CGPoint(x: W / 2, y: H * 0.45), endRadius: W * 0.72, options: .drawsAfterEndLocation)
    }

    func planks(_ base: UInt32, count: Int, gap: UInt32) {
        c.box(CGRect(x: 0, y: 0, width: W, height: H), Paint.hex(gap))
        let w = W / CGFloat(count)
        for i in 0..<count {
            let tone = Paint.shade(Paint.hex(base), r(-0.16, 0.12)), x = CGFloat(i) * w
            c.gradient(CGRect(x: x + 2, y: 0, width: w - 5, height: H), [Paint.shade(tone, 0.08), tone, Paint.shade(tone, -0.14)], horizontal: true)
            for _ in 0..<9 {
                let gx = x + r(6, w - 8), sway = r(-5, 5)
                c.line(stride(from: 0, through: H, by: 60).map { CGPoint(x: min(max(gx + sin($0 / 130) * sway, x + 4), x + w - 5), y: $0) }, Paint.shade(tone, -0.25, alpha: 0.3), r(0.6, 1.8))
            }
            for _ in 0..<2 {
                let kx = x + r(w * 0.25, w * 0.75), ky = r(0, H)
                c.setFillColor(Paint.shade(tone, -0.45, alpha: 0.55)); c.fillEllipse(in: CGRect(x: kx - 5, y: ky - 9, width: 10, height: 18))
            }
        }
    }

    func balloon(_ x: CGFloat, _ y: CGFloat, _ rad: CGFloat, _ color: UInt32, chrome: Bool = false, string: Bool = false) {
        let base = Paint.hex(color)
        if string { c.line((0...10).map { CGPoint(x: x + sin(CGFloat($0) * 0.7) * 4, y: y + rad + CGFloat($0) * rad * 0.3) }, Paint.hex(0xFFFFFF, 0.6), 1.4) }
        c.poly([CGPoint(x: x - rad * 0.1, y: y + rad * 1.2), CGPoint(x: x + rad * 0.1, y: y + rad * 1.2), CGPoint(x: x, y: y + rad * 1.02)], Paint.shade(base, -0.3))
        let rect = CGRect(x: x - rad, y: y - rad, width: rad * 2, height: rad * 2.14)
        c.saveGState(); c.addEllipse(in: rect); c.clip()
        let colors = chrome ? [Paint.hex(0xFFFFFF), Paint.shade(base, 0.35), Paint.shade(base, -0.45), Paint.shade(base, 0.3), Paint.shade(base, -0.55)]
                            : [Paint.shade(base, 0.5), base, Paint.shade(base, -0.12), Paint.shade(base, -0.38)]
        let grad = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB), colors: colors as CFArray, locations: nil)!
        c.drawRadialGradient(grad, startCenter: CGPoint(x: x - rad * 0.35, y: y - rad * 0.38), startRadius: 0, endCenter: CGPoint(x: x, y: y), endRadius: rad * 1.15, options: .drawsAfterEndLocation)
        c.restoreGState()
        c.setFillColor(Paint.hex(0xFFFFFF, chrome ? 0.95 : 0.6))
        c.fillEllipse(in: CGRect(x: x - rad * 0.55, y: y - rad * 0.62, width: rad * 0.34, height: rad * 0.24))
    }

    func leaf(_ x: CGFloat, _ y: CGFloat, _ len: CGFloat, _ angle: CGFloat, _ color: UInt32) {
        c.saveGState(); c.translateBy(x: x, y: y); c.rotate(by: angle)
        let p = CGMutablePath(); p.move(to: .zero)
        p.addQuadCurve(to: CGPoint(x: len, y: 0), control: CGPoint(x: len * 0.45, y: -len * 0.34))
        p.addQuadCurve(to: .zero, control: CGPoint(x: len * 0.45, y: len * 0.34))
        c.setFillColor(Paint.shade(Paint.hex(color), r(-0.25, 0.18))); c.addPath(p); c.fillPath()
        c.line([.zero, CGPoint(x: len * 0.9, y: 0)], Paint.hex(0xFFFFFF, 0.18), 1)
        c.restoreGState()
    }

    func rose(_ x: CGFloat, _ y: CGFloat, _ rad: CGFloat, _ color: UInt32) {
        let base = Paint.hex(color)
        c.circle(x + 2, y + 4, rad, Paint.hex(0, 0.22))
        for (ring, tone) in [(CGFloat(1), CGFloat(-0.22)), (0.76, -0.05), (0.54, 0.1), (0.32, -0.12)] {
            let turn = r(0, 6)
            for k in 0..<6 {
                let a = CGFloat(k) / 6 * .pi * 2 + turn, d = rad * ring * 0.52
                c.circle(x + cos(a) * d, y + sin(a) * d, rad * ring * 0.5, Paint.shade(base, tone + (k.isMultiple(of: 2) ? 0.07 : 0)))
            }
        }
        c.circle(x, y, rad * 0.12, Paint.shade(base, -0.35))
    }

    /// Flowers and leaves along a path.
    func garland(_ pts: [CGPoint], _ colors: [UInt32], size: CGFloat = 22, leaves: UInt32 = 0x4E7A4A, per: Int = 3) {
        for p in pts { for _ in 0..<per { leaf(p.x + r(-14, 14), p.y + r(-14, 14), r(size, size * 2.4), r(0, 6.28), leaves) } }
        for p in pts where r(0, 1) < 0.8 { rose(p.x + r(-12, 12), p.y + r(-12, 12), r(size * 0.6, size * 1.15), pick(colors)) }
    }

    func crescent(_ x: CGFloat, _ y: CGFloat, _ rad: CGFloat, _ color: UInt32) {
        c.glow(x, y, rad * 2.4, Paint.hex(color, 0.35))
        let p = CGMutablePath()
        p.addArc(center: CGPoint(x: x, y: y), radius: rad, startAngle: -0.9, endAngle: 0.9, clockwise: true)
        p.addArc(center: CGPoint(x: x + rad * 0.4, y: y), radius: rad * 0.8, startAngle: 1.35, endAngle: -1.35, clockwise: false)
        p.closeSubpath()
        c.setFillColor(Paint.hex(color)); c.addPath(p); c.fillPath()
    }

    func pine(_ x: CGFloat, _ bottom: CGFloat, _ h: CGFloat, _ color: UInt32, snow: Bool = false, ornaments: [UInt32] = []) {
        c.box(CGRect(x: x - h * 0.035, y: bottom - h * 0.12, width: h * 0.07, height: h * 0.12), Paint.hex(0x5A3A22))
        for k in 0..<5 {
            let u = CGFloat(k) / 5, w = h * (0.34 - u * 0.055 * 5 * 0.9), top = bottom - h * (0.36 + u * 0.68), base = bottom - h * (0.1 + u * 0.68)
            c.poly([CGPoint(x: x, y: top), CGPoint(x: x + w, y: base), CGPoint(x: x + w * 0.4, y: base - h * 0.02), CGPoint(x: x, y: base + h * 0.02), CGPoint(x: x - w * 0.4, y: base - h * 0.02), CGPoint(x: x - w, y: base)], Paint.shade(Paint.hex(color), u * 0.16 - 0.08))
            if snow { c.poly([CGPoint(x: x, y: top), CGPoint(x: x + w * 0.5, y: top + (base - top) * 0.55), CGPoint(x: x + w * 0.15, y: top + (base - top) * 0.42), CGPoint(x: x - w * 0.2, y: top + (base - top) * 0.6), CGPoint(x: x - w * 0.5, y: top + (base - top) * 0.55)], Paint.hex(0xFFFFFF, 0.9)) }
            for j in 0..<(ornaments.isEmpty ? 0 : 5 - k) {
                let ox = x + (CGFloat(j) - CGFloat(4 - k) / 2) * w * 0.4
                balloon(ox, base - h * 0.035, h * 0.017, pick(ornaments))
            }
        }
        if !ornaments.isEmpty { c.glow(x, bottom - h * 1.04, 60, Paint.hex(0xFFDF80, 0.8)); c.star(x, bottom - h * 1.04, h * 0.055, Paint.hex(0xFFD75E)) }
    }

    func cloud(_ x: CGFloat, _ y: CGFloat, _ s: CGFloat, _ color: UInt32 = 0xFFFFFF, _ a: CGFloat = 1) {
        c.saveGState(); c.setAlpha(a); c.beginTransparencyLayer(auxiliaryInfo: nil)
        for (dx, dy, k) in [(CGFloat(-0.9), CGFloat(0.1), CGFloat(0.5)), (-0.35, -0.2, 0.7), (0.35, -0.1, 0.62), (0.9, 0.14, 0.46), (0, 0.2, 0.6)] { c.circle(x + dx * s, y + dy * s, k * s, Paint.hex(color)) }
        c.endTransparencyLayer(); c.restoreGState()
    }
}
