import AppKit

/// Repeatable random numbers, so a drawing looks the same every time.
struct PaintRandom: RandomNumberGenerator {
    var state: UInt64
    init(_ seed: UInt64) { state = seed &* 0x9E3779B97F4A7C15 &+ 0x1234567 }
    mutating func next() -> UInt64 {
        state &+= 0x9E3779B97F4A7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
        z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
        return z ^ (z >> 31)
    }
}

/// Small drawing helpers shared by the Photo Booth. Everything uses (0, 0) as the top-left corner.
enum Paint {
    static func image(_ w: CGFloat, _ h: CGFloat, scale: CGFloat = 1, _ body: (CGContext) -> Void) -> CGImage {
        let ctx = CGContext(data: nil, width: max(1, Int(w * scale)), height: max(1, Int(h * scale)),
                            bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        ctx.translateBy(x: 0, y: h * scale)
        ctx.scaleBy(x: scale, y: -scale)
        ctx.interpolationQuality = .high
        withText(ctx) { body(ctx) }
        return ctx.makeImage()!
    }

    /// Lets AppKit text be drawn into a top-left context.
    static func withText(_ ctx: CGContext, _ body: () -> Void) {
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(cgContext: ctx, flipped: true)
        body()
        NSGraphicsContext.restoreGraphicsState()
    }

    static func hex(_ v: UInt32, _ a: CGFloat = 1) -> CGColor {
        CGColor(srgbRed: CGFloat((v >> 16) & 255) / 255, green: CGFloat((v >> 8) & 255) / 255,
                blue: CGFloat(v & 255) / 255, alpha: a)
    }

    /// Lighter (positive) or darker (negative) version of a colour.
    static func shade(_ c: CGColor, _ amount: CGFloat, alpha: CGFloat? = nil) -> CGColor {
        let k = c.components ?? [0, 0, 0, 1]
        let rgb = k.count >= 3 ? [k[0], k[1], k[2]] : [k[0], k[0], k[0]]
        let t: CGFloat = amount > 0 ? 1 : 0, a = abs(amount)
        let m = rgb.map { $0 + (t - $0) * a }
        return CGColor(srgbRed: m[0], green: m[1], blue: m[2], alpha: alpha ?? c.alpha)
    }

    static func font(_ names: [String], _ size: CGFloat) -> NSFont {
        for n in names { if let f = NSFont(name: n, size: size) { return f } }
        return StripRenderer.roundedFont(size: size, weight: .bold)
    }
    static func script(_ size: CGFloat) -> NSFont { font(["SnellRoundhand-Bold", "SavoyeLetPlain"], size) }
}

extension CGContext {
    func circle(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat, _ c: CGColor) {
        setFillColor(c); fillEllipse(in: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2))
    }
    func box(_ r: CGRect, _ c: CGColor, radius: CGFloat = 0) {
        setFillColor(c)
        if radius <= 0 { fill(r); return }
        addPath(CGPath(roundedRect: r, cornerWidth: min(radius, r.width / 2), cornerHeight: min(radius, r.height / 2), transform: nil))
        fillPath()
    }
    func poly(_ p: [CGPoint], _ c: CGColor) {
        guard p.count > 2 else { return }
        beginPath(); addLines(between: p); closePath(); setFillColor(c); fillPath()
    }
    func line(_ p: [CGPoint], _ c: CGColor, _ w: CGFloat) {
        guard p.count > 1 else { return }
        setLineCap(.round); setLineJoin(.round); setStrokeColor(c); setLineWidth(w)
        beginPath(); addLines(between: p); strokePath()
    }
    func gradient(_ r: CGRect, _ colors: [CGColor], horizontal: Bool = false) {
        guard let g = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB), colors: colors as CFArray, locations: nil) else { return }
        saveGState(); clip(to: r)
        drawLinearGradient(g, start: r.origin, end: horizontal ? CGPoint(x: r.maxX, y: r.minY) : CGPoint(x: r.minX, y: r.maxY), options: [])
        restoreGState()
    }
    func glow(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat, _ c: CGColor) {
        guard let g = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB),
                                 colors: [c, Paint.shade(c, 0, alpha: c.alpha * 0.35), Paint.shade(c, 0, alpha: 0)] as CFArray,
                                 locations: [0, 0.35, 1]) else { return }
        drawRadialGradient(g, startCenter: CGPoint(x: x, y: y), startRadius: 0, endCenter: CGPoint(x: x, y: y), endRadius: r, options: [])
    }
    /// Draws a picture the right way up in a top-left context.
    func picture(_ image: CGImage, in r: CGRect) {
        saveGState()
        translateBy(x: r.minX, y: r.maxY); scaleBy(x: 1, y: -1)
        draw(image, in: CGRect(origin: .zero, size: r.size))
        restoreGState()
    }
    /// Text centred on a point.
    func text(_ s: String, _ x: CGFloat, _ y: CGFloat, _ font: NSFont, _ c: CGColor, kern: CGFloat = 0) {
        let str = NSAttributedString(string: s, attributes: [.font: font, .foregroundColor: NSColor(cgColor: c) ?? .white, .kern: kern])
        let sz = str.size()
        str.draw(at: CGPoint(x: x - sz.width / 2, y: y - sz.height / 2))
    }
    func heart(_ x: CGFloat, _ y: CGFloat, _ s: CGFloat, _ c: CGColor) {
        let p = CGMutablePath()
        p.move(to: CGPoint(x: x, y: y + s * 0.5))
        p.addCurve(to: CGPoint(x: x, y: y - s * 0.22), control1: CGPoint(x: x - s * 0.85, y: y - s * 0.05), control2: CGPoint(x: x - s * 0.42, y: y - s * 0.72))
        p.addCurve(to: CGPoint(x: x, y: y + s * 0.5), control1: CGPoint(x: x + s * 0.42, y: y - s * 0.72), control2: CGPoint(x: x + s * 0.85, y: y - s * 0.05))
        setFillColor(c); addPath(p); fillPath()
    }
    func star(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat, _ c: CGColor, points n: Int = 5, inner: CGFloat = 0.5, turn: CGFloat = 0) {
        poly((0..<(n * 2)).map { i in
            let a = CGFloat(i) * .pi / CGFloat(n) - .pi / 2 + turn, k = i.isMultiple(of: 2) ? r : r * inner
            return CGPoint(x: x + cos(a) * k, y: y + sin(a) * k)
        }, c)
    }
    /// A ribbon bow.
    func bow(_ x: CGFloat, _ y: CGFloat, _ s: CGFloat, _ c: CGColor) {
        let dark = Paint.shade(c, -0.22)
        for d in [CGFloat(-1), 1] {
            poly([CGPoint(x: x, y: y), CGPoint(x: x + d * s * 0.42, y: y + s * 0.62), CGPoint(x: x + d * s * 0.24, y: y + s * 0.56), CGPoint(x: x + d * s * 0.12, y: y + s * 0.66)], dark)
            let p = CGMutablePath()
            p.move(to: CGPoint(x: x, y: y))
            p.addCurve(to: CGPoint(x: x + d * s * 0.62, y: y + s * 0.2), control1: CGPoint(x: x + d * s * 0.2, y: y - s * 0.5), control2: CGPoint(x: x + d * s * 0.75, y: y - s * 0.5))
            p.addCurve(to: CGPoint(x: x, y: y), control1: CGPoint(x: x + d * s * 0.55, y: y + s * 0.42), control2: CGPoint(x: x + d * s * 0.2, y: y + s * 0.25))
            setFillColor(c); addPath(p); fillPath()
            line([CGPoint(x: x + d * s * 0.1, y: y), CGPoint(x: x + d * s * 0.38, y: y - s * 0.06)], dark, s * 0.035)
        }
        box(CGRect(x: x - s * 0.11, y: y - s * 0.13, width: s * 0.22, height: s * 0.26), Paint.shade(c, 0.15), radius: s * 0.08)
    }
}
