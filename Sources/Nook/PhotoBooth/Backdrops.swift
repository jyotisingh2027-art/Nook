import AppKit
import CoreImage

/// Things that move in a backdrop. Where everything is depends only on the time.
enum BackdropMotion {
    case confetti([UInt32]), petals([UInt32]), hearts([UInt32]), snow, fireworks, bats, skyLanterns
    case bokeh([UInt32]), powder([UInt32]), disco([UInt32]), bubbles, sparkle(UInt32)
}

/// A celebration wall that goes behind you in the photos. All drawn in code.
struct Backdrop: Identifiable {
    enum Group: String, CaseIterable, Identifiable {
        case party = "Party", love = "Love", festivals = "Festivals", cozy = "Aesthetic"
        var id: String { rawValue }
    }
    let id: String
    let title: String
    let group: Group
    let motions: [BackdropMotion]
    let paint: (BackdropPainter) -> Void

    static let width: CGFloat = 960, height: CGFloat = 720

    static func find(_ id: String?) -> Backdrop? { all.first { $0.id == id } }

    // MARK: Drawing

    private final class Still {
        let image: CGImage
        let lights: [BackdropPainter.Light]
        init(_ i: CGImage, _ l: [BackdropPainter.Light]) { image = i; lights = l }
    }
    private static let stills: NSCache<NSString, Still> = { let c = NSCache<NSString, Still>(); c.countLimit = 5; return c }()
    private static let thumbs = NSCache<NSString, CGImage>()

    private func still() -> Still {
        if let s = Backdrop.stills.object(forKey: id as NSString) { return s }
        var lights: [BackdropPainter.Light] = []
        let img = Paint.image(Backdrop.width, Backdrop.height) { ctx in
            let p = BackdropPainter(ctx, seed: UInt64(id.utf8.reduce(7) { $0 &* 31 &+ Int($1) } & 0xFFFFFF))
            paint(p)
            lights = p.lights
        }
        let s = Still(img, lights)
        Backdrop.stills.setObject(s, forKey: id as NSString)
        return s
    }

    /// The backdrop at a moment in time.
    func frame(at t: Double, width: CGFloat = Backdrop.width) -> CGImage {
        let s = still()
        let scale = width / Backdrop.width
        return Paint.image(Backdrop.width, Backdrop.height, scale: scale) { ctx in
            ctx.picture(s.image, in: CGRect(x: 0, y: 0, width: Backdrop.width, height: Backdrop.height))
            for (i, l) in s.lights.enumerated() {
                let k = 0.45 + 0.55 * abs(sin(t * 1.4 + Double(i) * 1.9))
                ctx.glow(l.x, l.y, l.r * 5, Paint.shade(l.color, 0, alpha: 0.5 * k))
                ctx.circle(l.x, l.y, l.r, Paint.shade(l.color, 0.55, alpha: 0.6 + 0.4 * k))
            }
            for m in motions { BackdropAnimator.draw(m, ctx, t) }
        }
    }

    var thumbnail: CGImage {
        if let c = Backdrop.thumbs.object(forKey: id as NSString) { return c }
        let img = frame(at: 2.6, width: 240)
        Backdrop.thumbs.setObject(img, forKey: id as NSString)
        return img
    }
}

// MARK: - Movement

enum BackdropAnimator {
    /// A steady random number (0...1) for item i.
    private static func h(_ i: Int, _ k: Int) -> CGFloat {
        let v = sin(Double(i) * 127.1 + Double(k) * 311.7) * 43758.5453
        return CGFloat(v - v.rounded(.down))
    }

    static func draw(_ m: BackdropMotion, _ ctx: CGContext, _ time: Double) {
        let W = Backdrop.width, H = Backdrop.height, t = CGFloat(time)
        func fall(_ i: Int, _ speed: CGFloat) -> CGFloat { (h(i, 2) * 1.15 + t * speed * (0.6 + h(i, 3) * 0.8)).truncatingRemainder(dividingBy: 1.15) * H - 40 }
        switch m {
        case .confetti(let colors):
            for i in 0..<70 {
                let y = fall(i, 0.13), x = h(i, 1) * W + sin(t * 1.5 + h(i, 4) * 6) * 18
                ctx.saveGState()
                ctx.translateBy(x: x, y: y); ctx.rotate(by: t * (1 + h(i, 5) * 2) + h(i, 6) * 6)
                let w = 6 + h(i, 7) * 9
                ctx.box(CGRect(x: -w / 2, y: -w * 0.28 * abs(cos(t * 3 + h(i, 8) * 6)) - 1, width: w, height: w * 0.56 * abs(cos(t * 3 + h(i, 8) * 6)) + 2), Paint.hex(colors[i % colors.count]), radius: 1.5)
                ctx.restoreGState()
            }
        case .petals(let colors):
            for i in 0..<34 {
                let y = fall(i, 0.09), x = h(i, 1) * W + sin(t + h(i, 4) * 6) * 34
                ctx.saveGState()
                ctx.translateBy(x: x, y: y); ctx.rotate(by: sin(t * 1.2 + h(i, 5) * 6) * 1.6)
                let s = 7 + h(i, 7) * 9
                ctx.setFillColor(Paint.hex(colors[i % colors.count], 0.92))
                ctx.fillEllipse(in: CGRect(x: -s / 2, y: -s * 0.3, width: s, height: s * 0.62))
                ctx.restoreGState()
            }
        case .hearts(let colors):
            for i in 0..<22 {
                let y = H - fall(i, 0.09)
                ctx.heart(h(i, 1) * W + sin(t * 1.1 + h(i, 4) * 6) * 16, y, 12 + h(i, 7) * 22, Paint.hex(colors[i % colors.count], 0.85))
            }
        case .snow:
            for i in 0..<90 { ctx.circle(h(i, 1) * W + sin(t + h(i, 4) * 6) * 14, fall(i, 0.1), 1.5 + h(i, 7) * 5, Paint.hex(0xFFFFFF, 0.55 + h(i, 5) * 0.4)) }
        case .fireworks:
            for i in 0..<6 {
                let period: CGFloat = 2.6
                let local = (t + h(i, 1) * period).truncatingRemainder(dividingBy: period) / period
                let round = Int((t + h(i, 1) * period) / period)
                let cx = (0.08 + h(i + round * 7, 2) * 0.84) * W, cy = (0.08 + h(i + round * 7, 3) * 0.32) * H
                let c = [0xFFD36B, 0xFF7FB0, 0x8FD8FF, 0xC9A2FF, 0xFFFFFF, 0xFF9C5B][(i + round) % 6] as UInt32
                let grow = 1 - pow(1 - local, 3), fade = max(0, 1 - local * local)
                ctx.glow(cx, cy, 120 * grow + 20, Paint.hex(c, 0.28 * fade))
                for ring in 0..<2 {
                    for k in 0..<22 {
                        let a = CGFloat(k) / 22 * .pi * 2 + CGFloat(ring) * 0.14
                        let r = (ring == 0 ? 105 : 62) * grow
                        let p = CGPoint(x: cx + cos(a) * r, y: cy + sin(a) * r + 34 * local * local)
                        let q = CGPoint(x: cx + cos(a) * r * 0.8, y: cy + sin(a) * r * 0.8 + 24 * local * local)
                        ctx.line([q, p], Paint.hex(c, fade), 2.4)
                    }
                }
            }
        case .bats:
            for i in 0..<9 {
                let x = (h(i, 1) + t * 0.05 * (0.6 + h(i, 3))).truncatingRemainder(dividingBy: 1.1) * W - 40
                let y = 50 + h(i, 2) * 250 + sin(t * 1.6 + CGFloat(i)) * 18, s = 15 + h(i, 5) * 17, f = sin(t * 9 + CGFloat(i)) * 0.5
                let c = Paint.hex(0x1B0F24)
                for d in [CGFloat(-1), 1] {
                    ctx.poly([CGPoint(x: x, y: y - s * 0.1), CGPoint(x: x + d * s * 0.7, y: y - s * (0.35 + f)), CGPoint(x: x + d * s * 1.5, y: y - s * f * 0.6),
                              CGPoint(x: x + d * s, y: y + s * 0.12), CGPoint(x: x + d * s * 0.5, y: y + s * 0.1), CGPoint(x: x, y: y + s * 0.35)], c)
                }
                ctx.circle(x, y, s * 0.24, c)
            }
        case .skyLanterns:
            for i in 0..<12 {
                let y = H - fall(i, 0.035), x = h(i, 1) * W + sin(t * 0.5 + h(i, 4) * 6) * 16, s = 15 + h(i, 7) * 25
                ctx.glow(x, y, s * 2.4, Paint.hex(0xFFA544, 0.5))
                ctx.poly([CGPoint(x: x - s * 0.42, y: y - s * 0.6), CGPoint(x: x + s * 0.42, y: y - s * 0.6), CGPoint(x: x + s * 0.55, y: y + s * 0.3), CGPoint(x: x + s * 0.3, y: y + s * 0.6), CGPoint(x: x - s * 0.3, y: y + s * 0.6), CGPoint(x: x - s * 0.55, y: y + s * 0.3)], Paint.hex(0xFFC46B, 0.95))
                ctx.circle(x, y + s * 0.36, s * 0.22, Paint.hex(0xFFF3C4))
            }
        case .bokeh(let colors):
            for i in 0..<20 {
                let r = 16 + h(i, 7) * 40
                ctx.circle(h(i, 1) * W + sin(t * 0.4 + h(i, 4) * 6) * 26, h(i, 2) * H + cos(t * 0.3 + h(i, 5) * 6) * 20, r,
                           Paint.hex(colors[i % colors.count], 0.07 + 0.13 * abs(sin(t * 0.8 + h(i, 6) * 6))))
            }
        case .powder(let colors):
            for i in 0..<9 {
                let life = (t * 0.22 + h(i, 1)).truncatingRemainder(dividingBy: 1)
                let side: CGFloat = i.isMultiple(of: 2) ? 0 : W
                let x = side + (side == 0 ? 1 : -1) * life * W * (0.15 + h(i, 3) * 0.3)
                ctx.glow(x, H * (0.25 + h(i, 2) * 0.6) - life * 120, 70 + life * 190, Paint.hex(colors[i % colors.count], 0.6 * (1 - life)))
            }
        case .disco(let colors):
            for i in 0..<46 {
                let a = h(i, 1) * 6.28 + t * 0.35, r = (0.15 + h(i, 2) * 0.85) * W * 0.62
                let x = W / 2 + cos(a) * r, y = H * 0.42 + sin(a) * r * 0.62
                ctx.setFillColor(Paint.hex(colors[i % colors.count], 0.3 + 0.35 * abs(sin(t * 2 + CGFloat(i)))))
                ctx.fillEllipse(in: CGRect(x: x - 9, y: y - 6, width: 18, height: 12))
            }
        case .bubbles:
            for i in 0..<20 {
                let y = H - fall(i, 0.07), x = h(i, 1) * W + sin(t + h(i, 4) * 6) * 20, r = 9 + h(i, 7) * 20
                ctx.circle(x, y, r, Paint.hex(0xFFFFFF, 0.16))
                ctx.setStrokeColor(Paint.hex(0xFFFFFF, 0.6)); ctx.setLineWidth(1.6)
                ctx.strokeEllipse(in: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2))
                ctx.circle(x - r * 0.35, y - r * 0.4, r * 0.17, Paint.hex(0xFFFFFF, 0.9))
            }
        case .sparkle(let color):
            for i in 0..<30 {
                let k = abs(sin(t * 1.6 + h(i, 4) * 6))
                ctx.star(h(i, 1) * W, h(i, 2) * H * 0.85, 3 + 11 * k * h(i, 6), Paint.hex(color, 0.9 * k), points: 4, inner: 0.22)
            }
        }
    }
}

// MARK: - Painter

/// The brushes used to build the walls: planks, foil, balloons, roses, lights and so on.
final class BackdropPainter {
    struct Light { let x, y, r: CGFloat; let color: CGColor }
    let c: CGContext
    var g: PaintRandom
    var lights: [Light] = []
    let W = Backdrop.width, H = Backdrop.height

    init(_ ctx: CGContext, seed: UInt64) { c = ctx; g = PaintRandom(seed) }

    func r(_ a: CGFloat, _ b: CGFloat) -> CGFloat { .random(in: a...b, using: &g) }
    func pick(_ list: [UInt32]) -> UInt32 { list.randomElement(using: &g)! }

    func wall(_ colors: UInt32...) { c.gradient(CGRect(x: 0, y: 0, width: W, height: H), colors.map { Paint.hex($0) }) }

    func floor(_ y: CGFloat, _ a: UInt32, _ b: UInt32) {
        c.gradient(CGRect(x: 0, y: y, width: W, height: H - y), [Paint.hex(a), Paint.hex(b)])
        c.gradient(CGRect(x: 0, y: y - 22, width: W, height: 22), [Paint.hex(0, 0), Paint.hex(0, 0.22)])
    }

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

    func foil(_ colors: [UInt32]) {
        wall(colors[0], colors[1])
        for _ in 0..<2600 {
            let x = r(-20, W), y = r(-20, H), s = r(10, 46)
            let base = Paint.hex(pick(colors))
            c.poly([CGPoint(x: x, y: y), CGPoint(x: x + r(-s, s), y: y + r(4, s)), CGPoint(x: x + r(-s, s) * 0.6, y: y + r(-s, s))],
                   Paint.shade(base, r(-0.5, 0.45), alpha: r(0.35, 0.85)))
        }
        for _ in 0..<420 {
            let x = r(0, W), y = r(0, H)
            c.line([CGPoint(x: x, y: y), CGPoint(x: x + r(-14, 14), y: y + r(-14, 14))], Paint.hex(0xFFFFFF, r(0.25, 0.8)), r(0.8, 2))
        }
    }

    func tinsel(_ colors: [UInt32]) {
        for _ in 0..<900 {
            let x = r(0, W), w = r(1.5, 5), sway = r(-6, 6), base = Paint.shade(Paint.hex(pick(colors)), r(-0.45, 0.4))
            c.line(stride(from: -10, through: H + 10, by: 90).map { CGPoint(x: x + sin($0 / 160 + x) * sway, y: $0) }, base, w)
        }
        for _ in 0..<700 {
            let x = r(0, W), y = r(0, H)
            c.line([CGPoint(x: x, y: y), CGPoint(x: x, y: y + r(4, 26))], Paint.hex(0xFFFFFF, r(0.2, 0.85)), r(1, 2.4))
        }
    }

    /// Hanging cloth with soft folds.
    func drape(_ color: UInt32, folds: Int = 14, x0: CGFloat = 0, x1: CGFloat? = nil) {
        let end = x1 ?? W, w = (end - x0) / CGFloat(folds), base = Paint.hex(color)
        for i in 0..<folds {
            c.gradient(CGRect(x: x0 + CGFloat(i) * w, y: 0, width: w + 1, height: H),
                       [Paint.shade(base, -0.2), Paint.shade(base, 0.16), Paint.shade(base, 0.03), Paint.shade(base, -0.2)], horizontal: true)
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

    /// A big arch of balloons around the edges, leaving the middle free for you.
    func balloonArch(_ colors: [UInt32], chrome: [UInt32] = []) {
        var spots: [(CGFloat, CGFloat, CGFloat)] = []
        for i in 0...46 {
            let a = CGFloat(i) / 46 * .pi * 1.2 - .pi * 0.1
            let x = W / 2 - cos(a) * W * 0.49, y = H * 0.62 - sin(a) * H * 0.62
            spots.append((x + r(-34, 34), y + r(-30, 30), r(26, 60)))
        }
        for _ in 0..<22 { let left = Bool.random(using: &g); spots.append((left ? r(-10, 110) : W - r(-10, 110), r(H * 0.55, H), r(24, 52))) }
        for s in spots.sorted(by: { $0.2 > $1.2 }) {
            let shiny = !chrome.isEmpty && r(0, 1) < 0.35
            balloon(s.0, s.1, s.2, shiny ? pick(chrome) : pick(colors), chrome: shiny)
        }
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
    func archPoints(_ n: Int, inset: CGFloat = 26) -> [CGPoint] {
        (0..<n).map { i in
            let u = CGFloat(i) / CGFloat(n - 1) * (2 * H + W)
            if u < H { return CGPoint(x: inset, y: H - u) }
            if u < H + W { return CGPoint(x: u - H, y: inset) }
            return CGPoint(x: W - inset, y: u - H - W)
        }
    }

    /// A sagging string of little lights that twinkle.
    func string(_ x0: CGFloat, _ y0: CGFloat, _ x1: CGFloat, _ y1: CGFloat, sag: CGFloat, n: Int, colors: [UInt32] = [0xFFD27A], size: CGFloat = 5) {
        let pt = { (u: CGFloat) in CGPoint(x: x0 + (x1 - x0) * u, y: y0 + (y1 - y0) * u + sin(u * .pi) * sag) }
        c.line((0...30).map { pt(CGFloat($0) / 30) }, Paint.hex(0x2B2018, 0.6), 1.6)
        for i in 0..<n {
            let p = pt((CGFloat(i) + 0.5) / CGFloat(n))
            lights.append(Light(x: p.x, y: p.y + size, r: size, color: Paint.hex(colors[i % colors.count])))
        }
    }

    func bunting(_ y: CGFloat, _ colors: [UInt32], sag: CGFloat = 60, n: Int = 13) {
        for i in 0..<n {
            let u = (CGFloat(i) + 0.5) / CGFloat(n), x = u * W, yy = y + sin(u * .pi) * sag, w = W / CGFloat(n) * 0.42
            c.poly([CGPoint(x: x - w, y: yy), CGPoint(x: x + w, y: yy), CGPoint(x: x, y: yy + w * 2.1)], Paint.hex(colors[i % colors.count]))
        }
        c.line((0...30).map { let u = CGFloat($0) / 30; return CGPoint(x: u * W, y: y + sin(u * .pi) * sag) }, Paint.hex(0xFFFFFF, 0.9), 3)
    }

    func neon(_ s: String, _ x: CGFloat, _ y: CGFloat, _ size: CGFloat, _ color: UInt32) {
        for blur in [CGFloat(34), 16, 6] {
            c.saveGState(); c.setShadow(offset: .zero, blur: blur, color: Paint.hex(color))
            c.text(s, x, y, Paint.script(size), Paint.shade(Paint.hex(color), 0.72)); c.restoreGState()
        }
        c.text(s, x, y, Paint.script(size), Paint.hex(0xFFFFFF))
    }

    /// A pleated paper fan.
    func fan(_ x: CGFloat, _ y: CGFloat, _ rad: CGFloat, _ color: UInt32) {
        c.circle(x + 4, y + 7, rad, Paint.hex(0, 0.2))
        let n = 36
        for i in 0..<n {
            let a = CGFloat(i) / CGFloat(n) * .pi * 2, b = CGFloat(i + 1) / CGFloat(n) * .pi * 2
            c.poly([CGPoint(x: x, y: y), CGPoint(x: x + cos(a) * rad, y: y + sin(a) * rad), CGPoint(x: x + cos(b) * rad, y: y + sin(b) * rad)],
                   Paint.shade(Paint.hex(color), i.isMultiple(of: 2) ? 0.14 : -0.14))
        }
        c.circle(x, y, rad * 0.16, Paint.shade(Paint.hex(color), 0.35))
    }

    func letters() {
        for _ in 0..<130 {
            c.saveGState(); c.translateBy(x: r(0, W), y: r(0, H)); c.rotate(by: r(-0.2, 0.2))
            let w = r(90, 150), h = w * 1.25
            c.setShadow(offset: CGSize(width: 0, height: -3), blur: 6, color: Paint.hex(0x5A3A12, 0.4))
            c.box(CGRect(x: -w / 2, y: -h / 2, width: w, height: h), Paint.shade(Paint.hex(0xF5DFB0), r(-0.1, 0.3)))
            c.setShadow(offset: .zero, blur: 0, color: nil)
            for k in 0..<9 { c.line([CGPoint(x: -w * 0.38, y: -h * 0.36 + CGFloat(k) * h * 0.085), CGPoint(x: w * r(0.15, 0.38), y: -h * 0.36 + CGFloat(k) * h * 0.085)], Paint.hex(0x8A6A3C, 0.45), 1.5) }
            c.restoreGState()
        }
    }

    func present(_ x: CGFloat, _ bottom: CGFloat, _ w: CGFloat, _ h: CGFloat, _ color: UInt32, _ ribbon: UInt32) {
        c.gradient(CGRect(x: x, y: bottom - h, width: w, height: h), [Paint.shade(Paint.hex(color), 0.12), Paint.shade(Paint.hex(color), -0.18)])
        c.box(CGRect(x: x - 4, y: bottom - h, width: w + 8, height: h * 0.2), Paint.shade(Paint.hex(color), 0.2), radius: 3)
        c.box(CGRect(x: x + w * 0.43, y: bottom - h, width: w * 0.14, height: h), Paint.hex(ribbon))
        c.bow(x + w / 2, bottom - h, w * 0.62, Paint.hex(ribbon))
    }

    func marigolds(_ x: CGFloat, _ y: CGFloat, _ len: CGFloat) {
        var yy = y
        while yy < y + len {
            let color: UInt32 = Int((yy - y) / 130).isMultiple(of: 2) ? 0xFF8A1F : 0xFFC02E
            for k in 0..<9 { let a = CGFloat(k) / 9 * 6.28; c.circle(x + cos(a) * 9, yy + sin(a) * 9, 7, Paint.shade(Paint.hex(color), k.isMultiple(of: 2) ? 0.08 : -0.12)) }
            c.circle(x, yy, 8, Paint.shade(Paint.hex(color), -0.05)); yy += 21
        }
        leaf(x, yy, 34, 1.2, 0x3F7A35); leaf(x, yy, 34, 1.9, 0x3F7A35)
    }

    func diya(_ x: CGFloat, _ y: CGFloat, _ s: CGFloat) {
        c.glow(x, y - s * 0.7, s * 4, Paint.hex(0xFFB03A, 0.65))
        let p = CGMutablePath(); p.move(to: CGPoint(x: x - s, y: y))
        p.addQuadCurve(to: CGPoint(x: x + s, y: y), control: CGPoint(x: x, y: y + s * 1.5)); p.closeSubpath()
        c.setFillColor(Paint.hex(0xB4562A)); c.addPath(p); c.fillPath()
        c.setFillColor(Paint.hex(0xE58A3E)); c.fillEllipse(in: CGRect(x: x - s, y: y - s * 0.2, width: s * 2, height: s * 0.4))
        for (k, col) in [(CGFloat(1), UInt32(0xFF9A2B)), (0.62, 0xFFF0B0)] {
            let f = CGMutablePath(); f.move(to: CGPoint(x: x, y: y - s * 1.5 * k))
            f.addQuadCurve(to: CGPoint(x: x, y: y), control: CGPoint(x: x + s * 0.75 * k, y: y - s * 0.3)); f.addQuadCurve(to: CGPoint(x: x, y: y - s * 1.5 * k), control: CGPoint(x: x - s * 0.75 * k, y: y - s * 0.3))
            c.setFillColor(Paint.hex(col)); c.addPath(f); c.fillPath()
        }
        lights.append(Light(x: x, y: y - s * 0.7, r: s * 0.18, color: Paint.hex(0xFFD27A)))
    }

    func rangoli(_ x: CGFloat, _ y: CGFloat, _ rad: CGFloat, _ colors: [UInt32]) {
        for (i, k) in [CGFloat(1), 0.82, 0.62, 0.42, 0.22].enumerated() {
            let n = 16 - i * 2
            for j in 0..<n {
                let a = CGFloat(j) / CGFloat(n) * .pi * 2 + CGFloat(i) * 0.2
                c.circle(x + cos(a) * rad * k * 0.8, y + sin(a) * rad * k * 0.8, rad * 0.17 * (0.6 + k * 0.6), Paint.hex(colors[i % colors.count]))
            }
            c.circle(x, y, rad * k * 0.72, Paint.hex(colors[(i + 1) % colors.count]))
        }
    }

    func crescent(_ x: CGFloat, _ y: CGFloat, _ rad: CGFloat, _ color: UInt32) {
        c.glow(x, y, rad * 2.4, Paint.hex(color, 0.35))
        let p = CGMutablePath()
        p.addArc(center: CGPoint(x: x, y: y), radius: rad, startAngle: -0.9, endAngle: 0.9, clockwise: true)
        p.addArc(center: CGPoint(x: x + rad * 0.4, y: y), radius: rad * 0.8, startAngle: 1.35, endAngle: -1.35, clockwise: false)
        p.closeSubpath()
        c.setFillColor(Paint.hex(color)); c.addPath(p); c.fillPath()
    }

    /// Hanging metal lantern with a warm light.
    func lantern(_ x: CGFloat, _ y: CGFloat, _ s: CGFloat, _ metal: UInt32 = 0xE0B354) {
        c.line([CGPoint(x: x, y: 0), CGPoint(x: x, y: y)], Paint.hex(metal, 0.8), 2)
        c.glow(x, y + s, s * 2.6, Paint.hex(0xFFC060, 0.55))
        c.poly([CGPoint(x: x, y: y), CGPoint(x: x + s * 0.5, y: y + s * 0.5), CGPoint(x: x - s * 0.5, y: y + s * 0.5)], Paint.hex(metal))
        c.box(CGRect(x: x - s * 0.45, y: y + s * 0.5, width: s * 0.9, height: s), Paint.hex(0xFFE09A))
        for k in 0..<4 { c.box(CGRect(x: x - s * 0.47 + CGFloat(k) * s * 0.3, y: y + s * 0.5, width: s * 0.05, height: s), Paint.hex(metal)) }
        c.box(CGRect(x: x - s * 0.55, y: y + s * 1.5, width: s * 1.1, height: s * 0.14), Paint.hex(metal), radius: 2)
        lights.append(Light(x: x, y: y + s, r: s * 0.12, color: Paint.hex(0xFFE4A0)))
    }

    /// Round red paper lantern.
    func paperLantern(_ x: CGFloat, _ y: CGFloat, _ s: CGFloat, _ color: UInt32) {
        c.line([CGPoint(x: x, y: 0), CGPoint(x: x, y: y - s * 0.8)], Paint.hex(0xE8B84C), 2)
        c.glow(x, y, s * 2.1, Paint.hex(0xFF8040, 0.45))
        c.saveGState(); c.addEllipse(in: CGRect(x: x - s, y: y - s * 0.8, width: s * 2, height: s * 1.6)); c.clip()
        c.gradient(CGRect(x: x - s, y: y - s, width: s * 2, height: s * 2), [Paint.shade(Paint.hex(color), -0.3), Paint.shade(Paint.hex(color), 0.25), Paint.shade(Paint.hex(color), -0.3)], horizontal: true)
        c.restoreGState()
        c.setStrokeColor(Paint.hex(0xFFD27A, 0.5)); c.setLineWidth(1.5)
        for k in [CGFloat(0.35), 0.7] { c.strokeEllipse(in: CGRect(x: x - s * k, y: y - s * 0.8, width: s * 2 * k, height: s * 1.6)) }
        for d in [CGFloat(-1), 1] { c.box(CGRect(x: x - s * 0.4, y: y + d * s * 0.8 - s * 0.08, width: s * 0.8, height: s * 0.16), Paint.hex(0xE8B84C), radius: 3) }
        for k in -2...2 { c.line([CGPoint(x: x + CGFloat(k) * s * 0.08, y: y + s * 0.88), CGPoint(x: x + CGFloat(k) * s * 0.1, y: y + s * 1.45)], Paint.hex(0xE8B84C), 2) }
    }

    func pumpkin(_ x: CGFloat, _ bottom: CGFloat, _ s: CGFloat, face: Bool) {
        let y = bottom - s * 0.75
        c.box(CGRect(x: x - s * 0.08, y: y - s, width: s * 0.17, height: s * 0.4), Paint.hex(0x4F6B2E), radius: 4)
        for k in [CGFloat(-0.55), 0.55, -0.3, 0.3, 0] {
            c.setFillColor(Paint.shade(Paint.hex(0xE8761E), 0.12 - abs(k) * 0.5))
            c.fillEllipse(in: CGRect(x: x + k * s - s * 0.46, y: y - s * 0.72, width: s * 0.92, height: s * 1.48))
        }
        guard face else { return }
        let f = Paint.hex(0xFFDF6B)
        c.glow(x, y, s * 1.5, Paint.hex(0xFFB030, 0.4))
        for d in [CGFloat(-1), 1] { c.poly([CGPoint(x: x + d * s * 0.32, y: y - s * 0.38), CGPoint(x: x + d * s * 0.5, y: y - s * 0.08), CGPoint(x: x + d * s * 0.16, y: y - s * 0.08)], f) }
        c.poly([CGPoint(x: x - s * 0.52, y: y + s * 0.12), CGPoint(x: x - s * 0.28, y: y + s * 0.2), CGPoint(x: x - s * 0.16, y: y + s * 0.14), CGPoint(x: x, y: y + s * 0.24), CGPoint(x: x + s * 0.16, y: y + s * 0.14), CGPoint(x: x + s * 0.28, y: y + s * 0.2), CGPoint(x: x + s * 0.52, y: y + s * 0.12), CGPoint(x: x + s * 0.26, y: y + s * 0.46), CGPoint(x: x - s * 0.26, y: y + s * 0.46)], f)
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
                lights.append(Light(x: ox + w * 0.17, y: base - h * 0.08, r: 3, color: Paint.hex(0xFFE08A)))
            }
        }
        if !ornaments.isEmpty { c.glow(x, bottom - h * 1.04, 60, Paint.hex(0xFFDF80, 0.8)); c.star(x, bottom - h * 1.04, h * 0.055, Paint.hex(0xFFD75E)) }
    }

    func skyline(_ y: CGFloat, _ color: UInt32) {
        var x: CGFloat = 0
        while x < W {
            let w = r(38, 86), h = r(70, 230)
            c.box(CGRect(x: x, y: y - h, width: w + 1, height: h + H), Paint.hex(color))
            for wy in stride(from: y - h + 12, to: y, by: 17) { for wx in stride(from: x + 8, to: x + w - 9, by: 14) where r(0, 1) < 0.42 { c.box(CGRect(x: wx, y: wy, width: 6, height: 9), Paint.hex(0xFFD88A, r(0.4, 0.95))) } }
            x += w
        }
    }

    func blossomBranch(_ x: CGFloat, _ y: CGFloat, _ angle: CGFloat, _ len: CGFloat, _ width: CGFloat, _ colors: [UInt32]) {
        let e = CGPoint(x: x + cos(angle) * len, y: y + sin(angle) * len)
        c.line([CGPoint(x: x, y: y), CGPoint(x: (x + e.x) / 2 + r(-8, 8), y: (y + e.y) / 2 + r(-8, 8)), e], Paint.hex(0x5B3B35), width)
        if len > 34 { for d in [r(-0.75, -0.3), r(0.2, 0.7)] { blossomBranch(e.x, e.y, angle + d, len * r(0.66, 0.84), width * 0.66, colors) } }
        guard width < 9 else { return }
        for _ in 0..<5 {
            let u = r(0, 1), bx = x + (e.x - x) * u + r(-16, 16), by = y + (e.y - y) * u + r(-16, 16), s = r(5, 10), col = Paint.hex(pick(colors))
            for k in 0..<5 { let a = CGFloat(k) / 5 * 6.28; c.circle(bx + cos(a) * s * 0.7, by + sin(a) * s * 0.7, s * 0.62, col) }
            c.circle(bx, by, s * 0.32, Paint.hex(0xD4476F))
        }
    }

    func bareTree(_ x: CGFloat, _ y: CGFloat, _ angle: CGFloat, _ len: CGFloat, _ width: CGFloat) {
        let e = CGPoint(x: x + cos(angle) * len, y: y + sin(angle) * len)
        c.line([CGPoint(x: x, y: y), CGPoint(x: (x + e.x) / 2 + r(-7, 7), y: (y + e.y) / 2), e], Paint.hex(0x170B22), width)
        if len > 26 { for d in [r(-0.75, -0.3), r(0.25, 0.75)] { bareTree(e.x, e.y, angle + d, len * r(0.62, 0.76), width * 0.62) } }
    }

    func cloud(_ x: CGFloat, _ y: CGFloat, _ s: CGFloat, _ color: UInt32 = 0xFFFFFF, _ a: CGFloat = 1) {
        c.saveGState(); c.setAlpha(a); c.beginTransparencyLayer(auxiliaryInfo: nil)
        for (dx, dy, k) in [(CGFloat(-0.9), CGFloat(0.1), CGFloat(0.5)), (-0.35, -0.2, 0.7), (0.35, -0.1, 0.62), (0.9, 0.14, 0.46), (0, 0.2, 0.6)] { c.circle(x + dx * s, y + dy * s, k * s, Paint.hex(color)) }
        c.endTransparencyLayer(); c.restoreGState()
    }
}

// MARK: - The walls

extension Backdrop {
    static let all: [Backdrop] = party + love + festivals + cozy

    private static let party: [Backdrop] = [
        Backdrop(id: "birthday", title: "Birthday", group: .party, motions: [.confetti([0xFF8FB1, 0xFFD36B, 0x9AD9FF, 0xC9A7F5, 0xFFFFFF])]) { p in
            p.wall(0xFFD9E4, 0xFFC3D4); p.floor(640, 0xF6AEC4, 0xE893AE)
            for i in 0..<9 { p.c.box(CGRect(x: CGFloat(i) * 110, y: 0, width: 55, height: 640), Paint.hex(0xFFFFFF, 0.16)) }
            p.balloonArch([0xFF8FB1, 0xFFB7CB, 0xFFF1DC, 0xC9A7F5, 0xFFD36B], chrome: [0xF0C063])
            p.bunting(84, [0xFFFFFF, 0xF2668F, 0xFFD36B, 0x9A7BE0], sag: 46, n: 11)
            p.neon("Happy Birthday", 480, 186, 74, 0xFF4F93)
            p.present(120, 706, 104, 92, 0xC9A7F5, 0xFFFFFF); p.present(740, 706, 120, 108, 0xFFD36B, 0xF2668F)
        },
        Backdrop(id: "letsparty", title: "Let's party", group: .party, motions: [.disco([0xFFFFFF, 0xE3B8FF, 0xFF9ED8])]) { p in
            p.foil([0x8E4FA8, 0x5C2B84, 0xB565B8, 0x74409A]); p.vignette(0.45)
            p.neon("Let's Party", 480, 128, 104, 0xF29BFF)
            for (x, y, s) in [(CGFloat(60), CGFloat(150), CGFloat(62)), (36, 300, 74), (116, 236, 44), (62, 470, 66), (140, 590, 52), (50, 650, 60), (906, 180, 66), (930, 340, 72), (850, 262, 42), (900, 520, 68), (820, 640, 54), (930, 670, 52)] { p.balloon(x, y, s, 0xC9C6DA, chrome: true) }
        },
        Backdrop(id: "tinsel", title: "Disco tinsel", group: .party, motions: [.disco([0xFF9ED8, 0xFFFFFF, 0xB59CFF]), .sparkle(0xFFFFFF)]) { p in
            p.wall(0x2A1430, 0x3B1B42); p.tinsel([0x5B2D6B, 0x8A3E86, 0xC05BA0, 0x3E2358])
            p.c.saveGState(); p.c.setBlendMode(.screen)
            p.c.glow(180, 380, 380, Paint.hex(0xFF5DB0, 0.5)); p.c.glow(800, 360, 380, Paint.hex(0x7A5CFF, 0.55)); p.c.restoreGState()
            p.vignette(0.4)
            let x: CGFloat = 480, y: CGFloat = 96, r: CGFloat = 74
            p.c.line([CGPoint(x: x, y: 0), CGPoint(x: x, y: y - r)], Paint.hex(0xDDDDDD), 3); p.c.glow(x, y, 210, Paint.hex(0xFFFFFF, 0.4))
            p.c.saveGState(); p.c.addEllipse(in: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)); p.c.clip()
            for i in 0..<14 { for j in 0..<14 { p.c.box(CGRect(x: x - r + CGFloat(i) * 11, y: y - r + CGFloat(j) * 11, width: 10, height: 10), Paint.shade(Paint.hex(0xB9A9D8), p.r(-0.5, 0.75))) } }
            p.c.restoreGState()
        },
        Backdrop(id: "newyear", title: "New Year", group: .party, motions: [.fireworks, .sparkle(0xFFE6A8)]) { p in
            p.wall(0x0C0A26, 0x2A1B52, 0x6B3A6E)
            for _ in 0..<130 { p.c.circle(p.r(0, 960), p.r(0, 460), p.r(0.6, 1.9), Paint.hex(0xFFFFFF, p.r(0.3, 0.9))) }
            p.skyline(600, 0x1A1238); p.skyline(690, 0x0E0A22)
            p.neon("Happy New Year", 480, 128, 92, 0xFFC64F)
        },
        Backdrop(id: "graduation", title: "Graduation", group: .party, motions: [.confetti([0xF0C063, 0xFFFFFF, 0x3C5C9E])]) { p in
            p.wall(0x1E2F57, 0x2B4378); p.drape(0x2B4378, folds: 16)
            for (x, y, s, col) in [(CGFloat(80), CGFloat(110), CGFloat(92), UInt32(0xF0C063)), (200, 60, 62, 0xFFFFFF), (30, 250, 64, 0x6F8DC9), (880, 110, 92, 0xF0C063), (760, 56, 62, 0xFFFFFF), (934, 250, 64, 0x6F8DC9)] { p.fan(x, y, s, col) }
            p.neon("Congrats, Grad!", 480, 196, 78, 0xFFD36B)
            for (x, y, k) in [(CGFloat(130), CGFloat(500), CGFloat(1)), (830, 480, 0.9)] {
                p.c.box(CGRect(x: x - 34 * k, y: y, width: 68 * k, height: 40 * k), Paint.hex(0x11182E), radius: 8)
                p.c.poly([CGPoint(x: x - 82 * k, y: y), CGPoint(x: x, y: y - 36 * k), CGPoint(x: x + 82 * k, y: y), CGPoint(x: x, y: y + 36 * k)], Paint.hex(0x1A2340))
                p.c.line([CGPoint(x: x, y: y), CGPoint(x: x + 60 * k, y: y + 10 * k), CGPoint(x: x + 60 * k, y: y + 62 * k)], Paint.hex(0xF0C063), 4)
                p.c.circle(x + 60 * k, y + 66 * k, 8 * k, Paint.hex(0xF0C063))
            }
        }
    ]

    private static let love: [Backdrop] = [
        Backdrop(id: "valentine", title: "Valentine's", group: .love, motions: [.hearts([0xFF5C8A, 0xFFFFFF, 0xFFB3C9])]) { p in
            p.wall(0xF7A6BD, 0xE96A90); p.drape(0xF08CAA, folds: 15)
            for i in [0, 1, 2, 6, 7, 8] { let x = 60 + CGFloat(i) * 105, l = p.r(50, 210) + (i == 2 || i == 6 ? 120 : 0); p.c.line([CGPoint(x: x, y: 0), CGPoint(x: x, y: l)], Paint.hex(0xFFFFFF, 0.7), 1.6); p.c.heart(x, l + 18, p.r(44, 74), Paint.hex(i.isMultiple(of: 2) ? 0xD42A5B : 0xFFE4EC)) }
            p.neon("be mine", 480, 130, 112, 0xFF2F6E)
            p.garland(stride(from: CGFloat(0), through: 960, by: 34).map { CGPoint(x: $0, y: 706) }, [0xD42A5B, 0xFF8FB1, 0xFFE4EC], size: 26)
        },
        Backdrop(id: "roses", title: "Roses & letters", group: .love, motions: [.petals([0xF7B7A8, 0xFFFFFF, 0xE88590])]) { p in
            p.wall(0x3A2818, 0x2A1C10); p.letters(); p.c.glow(480, 250, 560, Paint.hex(0xFFC862, 0.4)); p.vignette(0.4)
            p.garland(p.archPoints(74), [0xE8837A, 0xF7D9C8, 0xFFFFFF, 0xC95B6B], size: 25)
            for i in 0..<4 { p.string(CGFloat(i) * 240, 10, CGFloat(i + 1) * 240, 10, sag: 68, n: 6, size: 6) }
        },
        Backdrop(id: "youandme", title: "You & me", group: .love, motions: [.sparkle(0xFFFFFF)]) { p in
            p.wall(0x7C86C4, 0x5C66A8)
            for (x, y, s, col) in [(CGFloat(70), CGFloat(90), CGFloat(108), UInt32(0xE9D9A6)), (210, 54, 72, 0xD88FA6), (36, 260, 80, 0xB07FB8), (150, 200, 58, 0xF4E6CF), (892, 600, 104, 0xD88FA6), (780, 680, 72, 0xE9D9A6), (936, 450, 70, 0xB07FB8)] { p.fan(x, y, s, col) }
            for i in 0..<26 { p.leaf(120 + p.r(-90, 130), 130 + p.r(-90, 110), p.r(70, 130), CGFloat(i) * 0.5, p.pick([0x6A4B86, 0x8E6CA8, 0x5E8C78])) }
            for i in 0..<22 { p.leaf(870 + p.r(-80, 80), 620 + p.r(-80, 80), p.r(60, 120), CGFloat(i) * 0.6, p.pick([0x6A4B86, 0x8E6CA8, 0x5E8C78])) }
            p.neon("you & me", 590, 170, 104, 0xFFD9F2)
        },
        Backdrop(id: "wedding", title: "Wedding", group: .love, motions: [.petals([0xFFFFFF, 0xFBE3DC]), .bokeh([0xFFE7B8])]) { p in
            p.wall(0xFBF4EA, 0xEFE0CE); p.drape(0xF7ECDD, folds: 18)
            p.garland(p.archPoints(80, inset: 34), [0xFFFFFF, 0xF8E1D8, 0xF0C9BE], size: 28, leaves: 0x8FA88A)
            for i in 0..<12 { p.string(110 + CGFloat(i) * 67, 70, 110 + CGFloat(i) * 67, 300 + CGFloat(i % 3) * 40, sag: 0, n: 7, size: 3.4) }
            p.c.text("just married", 480, 176, Paint.script(82), Paint.hex(0xB98A4E))
        },
        Backdrop(id: "baby", title: "Baby shower", group: .love, motions: [.bubbles]) { p in
            p.wall(0xCFE6F7, 0xF3E4F3)
            for (x, y, s) in [(CGFloat(120), CGFloat(120), CGFloat(80)), (840, 110, 86), (300, 60, 44), (60, 640, 110), (900, 660, 110), (700, 700, 80), (260, 706, 86)] { p.cloud(x, y, s, 0xFFFFFF, 0.95) }
            for (x, y, s, col) in [(CGFloat(96), CGFloat(330), CGFloat(50), UInt32(0xF9C5D5)), (180, 260, 40, 0xFFF0C9), (60, 440, 38, 0xBFE0F5), (860, 320, 52, 0xBFE0F5), (780, 250, 38, 0xF9C5D5), (906, 440, 40, 0xFFF0C9)] { p.balloon(x, y, s, col, string: true) }
            p.crescent(480, 84, 50, 0xFFE3A3); p.c.text("oh baby", 480, 184, Paint.script(82), Paint.hex(0x8A9CCB))
        }
    ]

    private static let festivals: [Backdrop] = [
        Backdrop(id: "diwali", title: "Diwali", group: .festivals, motions: [.skyLanterns, .sparkle(0xFFE08A)]) { p in
            p.wall(0x2B0F3F, 0x6A1F4F, 0xB24A3A); p.floor(640, 0x5A1E3A, 0x33102A)
            for i in 0..<13 { p.marigolds(22 + CGFloat(i) * 76.5, 0, i < 3 || i > 9 ? 330 - CGFloat(min(i, 12 - i)) * 70 : 74) }
            p.neon("Happy Diwali", 480, 190, 86, 0xFFB93A)
            p.c.saveGState(); p.c.translateBy(x: 0, y: 470); p.c.scaleBy(x: 1, y: 0.3)
            p.rangoli(480, 690, 250, [0xFF4F7B, 0xFFC02E, 0x37C2A1, 0x8E55D9, 0xFF8A1F]); p.c.restoreGState()
            for (x, s) in [(CGFloat(80), CGFloat(24)), (170, 20), (260, 17), (700, 17), (790, 20), (880, 24)] { p.diya(x, 668, s) }
        },
        Backdrop(id: "holi", title: "Holi", group: .festivals, motions: [.powder([0xFF3F8E, 0xFFC61A, 0x2BC4A9, 0x7B4DFF, 0xFF7A1A])]) { p in
            p.wall(0xFFF9F0, 0xFFF1E3)
            for _ in 0..<44 { p.c.glow(p.r(0, 960), p.r(0, 720), p.r(80, 250), Paint.hex(p.pick([0xFF3F8E, 0xFFC61A, 0x2BC4A9, 0x7B4DFF, 0xFF7A1A, 0x33A6FF]), 0.6)) }
            for _ in 0..<700 { p.c.circle(p.r(0, 960), p.r(0, 720), p.r(0.8, 5), Paint.hex(p.pick([0xFF3F8E, 0xFFC61A, 0x2BC4A9, 0x7B4DFF, 0xFF7A1A]), p.r(0.4, 0.95))) }
            p.c.text("Happy Holi", 480, 150, Paint.script(108), Paint.hex(0xFFFFFF))
        },
        Backdrop(id: "navratri", title: "Navratri", group: .festivals, motions: [.confetti([0xFFC02E, 0xFF4F7B, 0x37C2A1])]) { p in
            p.wall(0xC22A4B, 0x7E1540)
            for i in 0..<12 { let a = CGFloat(i) / 12 * .pi; p.c.saveGState(); p.c.translateBy(x: 480, y: -40); p.c.rotate(by: a); p.c.box(CGRect(x: 0, y: -2, width: 900, height: 120), Paint.hex([0xFFC02E, 0xE84A6F, 0x1FA58A, 0xF27A2A][i % 4], 0.45)); p.c.restoreGState() }
            p.rangoli(480, 20, 190, [0xFFC02E, 0xFFFFFF, 0xE84A6F, 0x1FA58A, 0xF27A2A])
            p.bunting(230, [0xFFC02E, 0x1FA58A, 0xF27A2A, 0xFFFFFF, 0x6B3FC4], sag: 34, n: 17)
            for x in [CGFloat(40), 92, 868, 920] { p.marigolds(x, 0, 520) }
            for (x, d) in [(CGFloat(180), CGFloat(0.6)), (780, -0.6)] { for k in [CGFloat(0), 0.5] { p.c.saveGState(); p.c.translateBy(x: x, y: 610); p.c.rotate(by: d - k * (d > 0 ? 2.4 : -2.4)); for j in 0..<9 { p.c.box(CGRect(x: -7, y: -100 + CGFloat(j) * 22, width: 14, height: 22), Paint.hex(j.isMultiple(of: 2) ? 0xFFC02E : 0x1FA58A)) }; p.c.restoreGState() } }
        },
        Backdrop(id: "eid", title: "Eid", group: .festivals, motions: [.sparkle(0xFFE9B0)]) { p in
            p.wall(0x0B2B33, 0x155055, 0x2E7A72)
            p.crescent(210, 330, 74, 0xF3D489)
            for (x, y, s) in [(CGFloat(90), CGFloat(120), CGFloat(66)), (210, 60, 46), (330, 30, 30), (640, 30, 30), (752, 60, 46), (872, 120, 66)] { p.lantern(x, y, s) }
            for (x, y) in [(CGFloat(110), CGFloat(280)), (310, 270), (690, 190), (810, 280), (390, 90), (580, 90)] { p.c.star(x, y, 13, Paint.hex(0xF3D489)) }
            let sil = Paint.hex(0x0A2329)
            for (x, r) in [(CGFloat(200), CGFloat(80)), (480, 130), (760, 80)] { p.c.circle(x, 610, r, sil); p.c.poly([CGPoint(x: x - r * 0.3, y: 610 - r * 0.92), CGPoint(x: x + r * 0.3, y: 610 - r * 0.92), CGPoint(x: x, y: 610 - r * 1.45)], sil); p.c.box(CGRect(x: x - r, y: 610, width: r * 2, height: 120), sil) }
            for x in [CGFloat(60), 326, 634, 900] { p.c.box(CGRect(x: x - 13, y: 430, width: 26, height: 300), sil); p.c.poly([CGPoint(x: x - 20, y: 432), CGPoint(x: x + 20, y: 432), CGPoint(x: x, y: 376)], sil) }
            p.c.box(CGRect(x: 0, y: 668, width: 960, height: 60), sil)
            p.c.text("Eid Mubarak", 480, 160, Paint.script(92), Paint.hex(0xF8E3AE))
        },
        Backdrop(id: "christmas", title: "Christmas", group: .festivals, motions: [.snow]) { p in
            p.wall(0x7C1F2B, 0x5A1420)
            for i in 0..<12 { p.c.box(CGRect(x: CGFloat(i) * 84, y: 0, width: 40, height: 640), Paint.hex(0x8E2A36, 0.55)) }
            p.floor(640, 0x7A4A2C, 0x4F2D1A)
            p.c.box(CGRect(x: 640, y: 120, width: 210, height: 270), Paint.hex(0xF3E6D2), radius: 8); p.c.gradient(CGRect(x: 654, y: 134, width: 182, height: 242), [Paint.hex(0x1C2E57), Paint.hex(0x5B74A8)])
            p.pine(745, 376, 120, 0x35506E, snow: true); p.c.box(CGRect(x: 741, y: 134, width: 8, height: 242), Paint.hex(0xF3E6D2)); p.c.box(CGRect(x: 654, y: 250, width: 182, height: 8), Paint.hex(0xF3E6D2))
            p.pine(180, 672, 560, 0x1F5A3C, ornaments: [0xE23B4B, 0xF0C063, 0xFFFFFF])
            p.garland(stride(from: CGFloat(0), through: 960, by: 26).map { CGPoint(x: $0, y: 26 + sin($0 / 75) * 16) }, [0xC92A3A, 0xE8505E], size: 17, leaves: 0x2B6B45, per: 4)
            p.string(0, 44, 480, 44, sag: 60, n: 12, colors: [0xFFD36B, 0xFF6B6B, 0x7BE08E, 0x7BC4FF]); p.string(480, 44, 960, 44, sag: 60, n: 12, colors: [0xFFD36B, 0xFF6B6B, 0x7BE08E, 0x7BC4FF])
            p.present(300, 704, 96, 84, 0xF3E6D2, 0xC92A3A); p.present(700, 706, 122, 96, 0x1F6B48, 0xF0C063); p.present(836, 706, 84, 124, 0xC92A3A, 0xF3E6D2)
        },
        Backdrop(id: "halloween", title: "Halloween", group: .festivals, motions: [.bats]) { p in
            p.wall(0x1F1035, 0x5A2A66, 0xE07A3A)
            p.c.glow(700, 190, 250, Paint.hex(0xFFE9B0, 0.5)); p.c.circle(700, 190, 98, Paint.hex(0xFFEFC4)); p.c.circle(670, 170, 15, Paint.hex(0xE8D49E)); p.c.circle(732, 222, 21, Paint.hex(0xE8D49E))
            p.bareTree(30, 730, -1.35, 190, 26); p.bareTree(935, 730, -1.8, 200, 26)
            p.c.setFillColor(Paint.hex(0x170B22)); p.c.fillEllipse(in: CGRect(x: -100, y: 610, width: 1160, height: 260))
            for (x, s) in [(CGFloat(110), CGFloat(64)), (222, 46), (742, 48), (852, 68)] { p.pumpkin(x, 706, s, face: true) }
            p.neon("Boo!", 300, 190, 140, 0xFF8A2B)
        },
        Backdrop(id: "lunar", title: "Lunar New Year", group: .festivals, motions: [.petals([0xFFC3D0, 0xFFFFFF]), .sparkle(0xFFD76B)]) { p in
            p.wall(0xC4202B, 0x8E0F1E)
            for row in 0..<9 { for col in 0..<13 { let x = CGFloat(col) * 84 + (row.isMultiple(of: 2) ? 0 : 42), y = CGFloat(row) * 84; p.c.setStrokeColor(Paint.hex(0xF0C063, 0.18)); p.c.setLineWidth(2); for k in [CGFloat(42), 28, 14] { p.c.strokeEllipse(in: CGRect(x: x - k, y: y - k, width: k * 2, height: k * 2)) } } }
            for (x, y, s) in [(CGFloat(90), CGFloat(150), CGFloat(64)), (228, 92, 46), (732, 92, 46), (870, 150, 64), (150, 330, 40), (812, 330, 40)] { p.paperLantern(x, y, s, 0xE8303A) }
            p.blossomBranch(-10, 730, -0.75, 105, 13, [0xFFC3D0, 0xFFE1E8]); p.blossomBranch(970, 730, -2.4, 105, 13, [0xFFC3D0, 0xFFE1E8])
            p.c.text("Happy Lunar New Year", 480, 200, Paint.script(64), Paint.hex(0xF7D27C))
        },
        Backdrop(id: "easter", title: "Easter", group: .festivals, motions: [.petals([0xFFD6E5, 0xFFF3BF])]) { p in
            p.wall(0xCDEBFA, 0xFDF6DF)
            p.cloud(170, 120, 62); p.cloud(780, 90, 72); p.cloud(480, 170, 46, 0xFFFFFF, 0.8)
            p.c.setFillColor(Paint.hex(0xA9D88B)); p.c.fillEllipse(in: CGRect(x: -260, y: 540, width: 900, height: 420)); p.c.setFillColor(Paint.hex(0x92C976)); p.c.fillEllipse(in: CGRect(x: 380, y: 560, width: 900, height: 400))
            for (x, y, s, col) in [(CGFloat(90), CGFloat(640), CGFloat(44), UInt32(0xF7A8C4)), (180, 676, 36, 0xFFE07A), (262, 640, 30, 0xA9C8F5), (720, 672, 36, 0xC9A7F5), (806, 640, 44, 0xFFE07A), (900, 676, 38, 0xF7A8C4)] {
                p.c.saveGState(); p.c.addEllipse(in: CGRect(x: x - s * 0.8, y: y - s * 1.1, width: s * 1.6, height: s * 2.1)); p.c.clip(); p.c.box(CGRect(x: x - s, y: y - s * 1.2, width: s * 2, height: s * 2.4), Paint.hex(col))
                for k in 0..<7 { p.c.circle(x - s * 0.75 + CGFloat(k) * s * 0.25, y, s * 0.09, Paint.hex(0xFFFFFF)) }; p.c.box(CGRect(x: x - s, y: y - s * 0.55, width: s * 2, height: s * 0.2), Paint.hex(0xFFFFFF, 0.8)); p.c.restoreGState()
            }
            p.garland(p.archPoints(66, inset: 22).filter { $0.y < 480 }, [0xF7A8C4, 0xFFF3BF, 0xFFFFFF, 0xC9A7F5], size: 21, leaves: 0x7DB56B)
        },
        Backdrop(id: "hanukkah", title: "Hanukkah", group: .festivals, motions: [.sparkle(0xDCEBFF), .bokeh([0x9CC4FF])]) { p in
            p.wall(0x14234F, 0x2F4E93)
            for i in 0..<9 { let x = 70 + CGFloat(i) * 102, y = p.r(50, 180); p.c.line([CGPoint(x: x, y: 0), CGPoint(x: x, y: y)], Paint.hex(0xDCE6F7, 0.7), 1.5); for turn in [CGFloat(0), .pi / 3] { p.c.setStrokeColor(Paint.hex(i.isMultiple(of: 2) ? 0xF0D089 : 0xDCE6F7)); p.c.setLineWidth(4); p.c.beginPath(); p.c.addLines(between: (0..<3).map { k in let a = CGFloat(k) * 2.094 - .pi / 2 + turn; return CGPoint(x: x + cos(a) * 25, y: y + 27 + sin(a) * 25) }); p.c.closePath(); p.c.strokePath() } }
            for i in 0..<9 { let x = 160 + CGFloat(i) * 80, mid = i == 4, y: CGFloat = mid ? 520 : 560; p.c.box(CGRect(x: x - 7, y: y - 62, width: 14, height: 62), Paint.hex(0xF4F6FC), radius: 3); p.c.glow(x, y - 76, 66, Paint.hex(0xFFC860, 0.8)); p.c.setFillColor(Paint.hex(0xFFE08A)); p.c.fillEllipse(in: CGRect(x: x - 6, y: y - 90, width: 12, height: 26)); p.c.box(CGRect(x: x - 12, y: y, width: 24, height: 9), Paint.hex(0xE0B354), radius: 3); p.c.box(CGRect(x: x - 3, y: y + 8, width: 6, height: 622 - y), Paint.hex(0xE0B354)) }
            p.c.box(CGRect(x: 150, y: 616, width: 660, height: 13), Paint.hex(0xE0B354), radius: 6)
        },
        Backdrop(id: "harvest", title: "Thanksgiving", group: .festivals, motions: [.petals([0xD9772B, 0xE9A83A, 0xA8442A])]) { p in
            p.planks(0xA9794E, count: 11, gap: 0x4A2F1B); p.c.glow(480, 260, 560, Paint.hex(0xFFC46B, 0.32)); p.vignette(0.3)
            for q in p.archPoints(58, inset: 20).filter({ $0.y < 420 }) { for _ in 0..<5 { p.leaf(q.x + p.r(-18, 18), q.y + p.r(-18, 18), p.r(28, 58), p.r(0, 6.28), p.pick([0xD9772B, 0xE9A83A, 0xA8442A, 0x7A8A3C])) } }
            for i in 0..<4 { p.string(CGFloat(i) * 240, 30, CGFloat(i + 1) * 240, 30, sag: 64, n: 6) }
            p.c.text("grateful", 480, 196, Paint.script(112), Paint.hex(0xFFF1DA))
            for (x, s) in [(CGFloat(80), CGFloat(62)), (190, 42), (770, 46), (876, 66)] { p.pumpkin(x, 710, s, face: false) }
        }
    ]

    private static let cozy: [Backdrop] = [
        Backdrop(id: "fairywood", title: "Fairy lights", group: .cozy, motions: []) { p in
            p.planks(0xB57A45, count: 10, gap: 0x2C1B0F); p.vignette(0.35)
            for i in 0..<6 { p.string(p.r(0, 40), 90 + CGFloat(i) * 96, 960, 60 + CGFloat(i) * 100 + p.r(-30, 30), sag: 46, n: 15, size: 4.2) }
            for q in stride(from: CGFloat(-10), through: 970, by: 22) { for _ in 0..<6 { p.leaf(q, 10 + p.r(-14, 26), p.r(50, 112), p.r(0.5, 2.6), p.pick([0x4B7A48, 0x35603A, 0x6A9A5C])) } }
            for (x, d) in [(CGFloat(40), CGFloat(1)), (920, -1)] { for i in 0..<34 { p.leaf(x, 700 - CGFloat(i) * 11, p.r(50, 104), d > 0 ? p.r(-1.3, 0.3) : p.r(2.8, 4.4), p.pick([0x4B7A48, 0x35603A, 0x6A9A5C])) } }
        },
        Backdrop(id: "rustic", title: "Rustic studio", group: .cozy, motions: [.bokeh([0xFFE3B0])]) { p in
            p.planks(0xD9CDBB, count: 9, gap: 0x7F715E); p.floor(640, 0xB99A78, 0x8E7050); p.c.glow(140, 340, 340, Paint.hex(0xFFC46B, 0.4))
            for i in 0..<3 { p.string(70, 60 + CGFloat(i) * 46, 890, 60 + CGFloat(i) * 46, sag: 76 + CGFloat(i) * 26, n: 15, size: 5) }
            for (w, h, y, col) in [(CGFloat(200), CGFloat(80), CGFloat(706), UInt32(0x7A4C2C)), (150, 60, 622, 0x9A6338)] { p.c.box(CGRect(x: 740 + (200 - w) / 2, y: y - h, width: w, height: h), Paint.hex(col), radius: 9); for d in [CGFloat(0.22), 0.72] { p.c.box(CGRect(x: 740 + (200 - w) / 2 + w * d, y: y - h, width: 12, height: h), Paint.hex(0x4F2F1A)) } }
            p.c.box(CGRect(x: 806, y: 500, width: 62, height: 64), Paint.hex(0xF2EADD), radius: 9)
            for i in 0..<16 { p.leaf(837, 504, p.r(50, 92), -.pi / 2 + (CGFloat(i) - 7.5) * 0.17, 0x6F8F62) }
            p.lantern(110, 330, 62, 0x3A2E26)
        },
        Backdrop(id: "winter", title: "Snowy night", group: .cozy, motions: [.snow]) { p in
            p.wall(0x101B42, 0x34508F, 0x9BB6DC)
            for _ in 0..<100 { p.c.circle(p.r(0, 960), p.r(0, 330), p.r(0.6, 2), Paint.hex(0xFFFFFF, p.r(0.4, 1))) }
            p.c.glow(760, 130, 200, Paint.hex(0xFFFFFF, 0.4)); p.c.circle(760, 130, 52, Paint.hex(0xFFF9E8))
            p.c.setFillColor(Paint.hex(0xC9DAF0)); p.c.fillEllipse(in: CGRect(x: -200, y: 500, width: 900, height: 500))
            for i in 0..<14 { p.pine(CGFloat(i) * 76 + p.r(-20, 20), 580 + p.r(-10, 24), p.r(130, 260), 0x2E5270, snow: true) }
            p.c.setFillColor(Paint.hex(0xF4F8FE)); p.c.fillEllipse(in: CGRect(x: -100, y: 570, width: 1200, height: 420))
            p.pine(70, 706, 420, 0x24485A, snow: true); p.pine(890, 706, 450, 0x24485A, snow: true)
            p.string(70, 330, 890, 300, sag: 96, n: 17, size: 5)
        },
        Backdrop(id: "blossom", title: "Cherry blossom", group: .cozy, motions: [.petals([0xFFC3D6, 0xFFE3EC, 0xFFFFFF])]) { p in
            p.wall(0xBFE0F6, 0xFCE4EC); p.cloud(520, 280, 60, 0xFFFFFF, 0.7)
            for (x, y, a) in [(CGFloat(-20), CGFloat(330), CGFloat(-0.7)), (-20, 170, -0.1), (980, 300, -2.5), (980, 120, 3.0), (400, -20, 1.0)] { p.blossomBranch(x, y, a, 140, 16, [0xFFB7CD, 0xFFD3E0, 0xFFF0F4]) }
        },
        Backdrop(id: "beach", title: "Sunset beach", group: .cozy, motions: [.sparkle(0xFFF1C9)]) { p in
            p.wall(0x6C4B94, 0xF2788A, 0xFFC27A)
            p.c.glow(480, 420, 330, Paint.hex(0xFFE7A0, 0.7)); p.c.circle(480, 420, 76, Paint.hex(0xFFF2C8))
            p.c.gradient(CGRect(x: 0, y: 430, width: 960, height: 180), [Paint.hex(0xF08E86), Paint.hex(0x5A5C9E)])
            for i in 0..<46 { let y = 434 + CGFloat(i) * 3.7, w = p.r(20, 130); p.c.box(CGRect(x: 480 + p.r(-120, 60) - w / 2, y: y, width: w, height: 2), Paint.hex(0xFFE3A8, 0.6)) }
            p.c.gradient(CGRect(x: 0, y: 604, width: 960, height: 116), [Paint.hex(0xF4D2A6), Paint.hex(0xD9A878)]); p.c.box(CGRect(x: 0, y: 600, width: 960, height: 7), Paint.hex(0xFFFFFF, 0.75))
            for (x, d) in [(CGFloat(60), CGFloat(1)), (910, -1)] { let top = CGPoint(x: x + d * 60, y: 190); p.c.line([CGPoint(x: x, y: 700), CGPoint(x: x + d * 14, y: 450), top], Paint.hex(0x3B2440), 20); for i in 0..<11 { p.leaf(top.x, top.y, 190, CGFloat(i) * 0.36 - 0.5, 0x2E2A48) } }
        },
        Backdrop(id: "pinkstudio", title: "Pink studio", group: .cozy, motions: []) { p in p.drape(0xF6AFC3, folds: 20); p.vignette(0.12) },
        Backdrop(id: "bluestudio", title: "Blue studio", group: .cozy, motions: []) { p in p.wall(0xC4D8EE, 0xA8C3E2); p.c.glow(480, 300, 520, Paint.hex(0xFFFFFF, 0.6)) },
        Backdrop(id: "clouds", title: "Dreamy clouds", group: .cozy, motions: [.bubbles, .sparkle(0xFFFFFF)]) { p in
            p.wall(0xB9A7E8, 0xF7C3DC, 0xFFE6CF)
            for i in 0..<16 { p.cloud(p.r(0, 960), 150 + CGFloat(i) * 38, p.r(60, 120), i.isMultiple(of: 3) ? 0xFFE3F0 : 0xFFFFFF, 0.55 + CGFloat(i) * 0.028) }
        }
    ]
}
