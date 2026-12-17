import AppKit
import SpriteKit

/// Drawings for Ski Run: the skier, the things on the slope, and the mountain on the title screen.
/// Everything is drawn in code (in points, y pointing up) at 3× so it stays sharp.
enum SkiArt {

    enum SkierPose: Hashable { case ski, tuck, air, crash }

    struct Art {
        let texture: SKTexture
        let size: CGSize
    }

    static let skierSize = CGSize(width: 44, height: 64)
    /// Where the skier's boots are in the drawing (the point that collides with things).
    static let skierFeet = CGPoint(x: 22, y: 19)

    private static var cache: [String: Art] = [:]

    // MARK: - Drawing helpers

    private static func rgb(_ hex: UInt32, _ a: CGFloat = 1) -> CGColor {
        CGColor(red: CGFloat((hex >> 16) & 0xff) / 255, green: CGFloat((hex >> 8) & 0xff) / 255,
                blue: CGFloat(hex & 0xff) / 255, alpha: a)
    }

    private static func make(_ key: String, _ size: CGSize, scale s: CGFloat = 3, _ draw: (CGContext) -> Void) -> Art {
        if let a = cache[key] { return a }
        let ctx = CGContext(data: nil, width: Int(size.width * s), height: Int(size.height * s), bitsPerComponent: 8,
                            bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(),
                            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        ctx.scaleBy(x: s, y: s)
        ctx.setLineCap(.round)
        ctx.setLineJoin(.round)
        draw(ctx)
        let t = SKTexture(cgImage: ctx.makeImage()!)
        t.filteringMode = .linear
        let art = Art(texture: t, size: size)
        cache[key] = art
        return art
    }

    private static func oval(_ ctx: CGContext, _ c: CGPoint, _ w: CGFloat, _ h: CGFloat, _ col: CGColor) {
        ctx.setFillColor(col)
        ctx.fillEllipse(in: CGRect(x: c.x - w / 2, y: c.y - h / 2, width: w, height: h))
    }

    private static func line(_ ctx: CGContext, _ a: CGPoint, _ b: CGPoint, _ w: CGFloat, _ col: CGColor) {
        ctx.setStrokeColor(col)
        ctx.setLineWidth(w)
        ctx.move(to: a)
        ctx.addLine(to: b)
        ctx.strokePath()
    }

    private static func poly(_ ctx: CGContext, _ pts: [CGPoint], _ col: CGColor) {
        ctx.setFillColor(col)
        ctx.addLines(between: pts)
        ctx.closePath()
        ctx.fillPath()
    }

    private static func box(_ ctx: CGContext, _ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ r: CGFloat, _ col: CGColor) {
        ctx.addPath(CGPath(roundedRect: CGRect(x: x, y: y, width: w, height: h), cornerWidth: r, cornerHeight: r, transform: nil))
        ctx.setFillColor(col)
        ctx.fillPath()
    }

    private static func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x, y: y) }

    // MARK: - The skier (faces down the slope, towards you)

    static func skier(_ pose: SkierPose) -> Art {
        make("skier|\(pose)", skierSize) { c in
            let ski = rgb(0xe23b3b), skiTip = rgb(0xa32626), pole = rgb(0x9aa3ad), pants = rgb(0x2b3a67)
            let jacket = rgb(0x18a0a8), seam = rgb(0x0f7a80), hat = rgb(0xf2c14e), skin = rgb(0xf1c7a3)
            let goggles = rgb(0xff8a3d), glove = rgb(0x222831)

            if pose == .crash {
                // Tumbled over: skis crossed, poles flung, a puff of snow.
                oval(c, p(22, 12), 34, 12, rgb(0xdfe9f7))
                line(c, p(6, 6), p(38, 22), 3.4, ski)
                line(c, p(8, 22), p(36, 6), 3.4, ski)
                line(c, p(4, 30), p(16, 40), 1.3, pole)
                line(c, p(40, 28), p(30, 42), 1.3, pole)
                box(c, 12, 18, 20, 12, 5, jacket)
                oval(c, p(10, 26), 8, 8, pants)
                oval(c, p(33, 26), 11, 11, skin)
                oval(c, p(35, 29), 10, 6, hat)
                for (x, y, r) in [(6, 40, 5), (38, 44, 4), (22, 46, 3.5), (14, 8, 3)] as [(CGFloat, CGFloat, CGFloat)] {
                    oval(c, p(x, y), r * 2, r * 2, rgb(0xffffff))
                }
                return
            }

            let tuck = pose == .tuck, air = pose == .air
            let hip: CGFloat = tuck ? 30 : 34
            let top: CGFloat = tuck ? 42 : 50

            // Skis, tips pointing down the slope.
            let spread: CGFloat = air ? 3 : 0
            for x in [15 - spread, 29 + spread] {
                box(c, x - 2.2, 2, 4.4, 34, 2.2, ski)
                box(c, x - 2.2, 2, 4.4, 5, 2.2, skiTip)
            }

            // Poles: planted behind normally, tucked under the arms, or waved in the air.
            let hands: [CGPoint]
            if air {
                hands = [p(9, top - 4), p(35, top - 4)]
                line(c, hands[0], p(3, top + 12), 1.3, pole)
                line(c, hands[1], p(41, top + 12), 1.3, pole)
            } else if tuck {
                hands = [p(12, hip + 4), p(32, hip + 4)]
                line(c, hands[0], p(3, hip + 18), 1.3, pole)
                line(c, hands[1], p(41, hip + 18), 1.3, pole)
            } else {
                hands = [p(9, 38), p(35, 38)]
                line(c, hands[0], p(4, 54), 1.3, pole)
                line(c, hands[1], p(40, 54), 1.3, pole)
                oval(c, p(4, 54), 4, 2, rgb(0x6b7480))
                oval(c, p(40, 54), 4, 2, rgb(0x6b7480))
            }

            // Legs and boots.
            line(c, p(17, hip), p(15, 20), 5, pants)
            line(c, p(27, hip), p(29, 20), 5, pants)
            oval(c, p(15, 19), 6, 5, glove)
            oval(c, p(29, 19), 6, 5, glove)

            // Jacket and arms.
            box(c, 13, hip - 2, 18, top - hip + 2, 6, jacket)
            line(c, p(22, hip), p(22, top - 2), 0.8, seam)
            line(c, p(15, top - 4), hands[0], 3.6, jacket)
            line(c, p(29, top - 4), hands[1], 3.6, jacket)
            for h in hands { oval(c, h, 4, 4, glove) }

            // Head: woolly hat with a pompom, and goggles.
            let hy = top + 5
            oval(c, p(22, hy), 11, 11, skin)
            c.setFillColor(hat)
            c.addArc(center: p(22, hy + 1), radius: 5.8, startAngle: 0, endAngle: .pi, clockwise: false)
            c.fillPath()
            oval(c, p(22, hy + 7), 3.4, 3.4, rgb(0xffffff))
            box(c, 16.5, hy - 1.4, 11, 3.2, 1.6, goggles)
            box(c, 18, hy - 0.8, 8, 2, 1, rgb(0x3b4a6b))
        }
    }

    /// A soft shadow under the skier, which stays on the snow during jumps.
    static var shadow: Art {
        make("shadow", CGSize(width: 40, height: 14)) { c in
            oval(c, p(20, 7), 38, 12, rgb(0x6f8db8, 0.35))
        }
    }

    // MARK: - Things on the slope

    /// A snowy pine. `big` ones are taller.
    static func pine(big: Bool) -> Art {
        let size = big ? CGSize(width: 56, height: 84) : CGSize(width: 44, height: 66)
        return make("pine|\(big)", size) { c in
            let w = size.width, h = size.height, cx = w / 2
            oval(c, p(cx, 6), w * 0.8, 10, rgb(0x9fb6d6, 0.45))
            box(c, cx - 3, 4, 6, 12, 1.5, rgb(0x6b4a2f))
            let green = rgb(0x1f5c43), shade = rgb(0x174633), snow = rgb(0xffffff)
            let tiers: [(CGFloat, CGFloat, CGFloat)] = [(12, w * 0.92, h * 0.38), (h * 0.36, w * 0.74, h * 0.33), (h * 0.6, w * 0.52, h * 0.36)]
            for (y0, tw, th) in tiers {
                poly(c, [p(cx - tw / 2, y0), p(cx + tw / 2, y0), p(cx, y0 + th)], green)
                poly(c, [p(cx, y0), p(cx + tw / 2, y0), p(cx, y0 + th)], shade)
                poly(c, [p(cx - tw * 0.32, y0 + th * 0.36), p(cx, y0 + th), p(cx + tw * 0.32, y0 + th * 0.36),
                         p(cx + tw * 0.12, y0 + th * 0.46), p(cx, y0 + th * 0.4), p(cx - tw * 0.14, y0 + th * 0.48)], snow)
                oval(c, p(cx - tw * 0.25, y0 + 1.5), tw * 0.32, 4, snow)
                oval(c, p(cx + tw * 0.22, y0 + 1.5), tw * 0.28, 3.4, rgb(0xeef4ff))
            }
        }
    }

    static var rock: Art {
        make("rock", CGSize(width: 40, height: 30)) { c in
            oval(c, p(20, 7), 36, 9, rgb(0x9fb6d6, 0.45))
            poly(c, [p(4, 6), p(10, 20), p(20, 25), p(31, 21), p(37, 8), p(28, 3), p(12, 3)], rgb(0x7d8794))
            poly(c, [p(20, 25), p(31, 21), p(37, 8), p(28, 3), p(22, 10)], rgb(0x646d79))
            poly(c, [p(9, 18), p(14, 24), p(20, 26), p(28, 23), p(31, 20), p(24, 19), p(16, 21)], rgb(0xffffff))
        }
    }

    /// A bump of snow. Skiing over one slows you down a little.
    static var mogul: Art {
        make("mogul", CGSize(width: 48, height: 22)) { c in
            oval(c, p(26, 9), 44, 15, rgb(0xb8cbe6))
            oval(c, p(22, 12), 40, 14, rgb(0xffffff))
            oval(c, p(18, 14), 16, 5, rgb(0xffffff))
        }
    }

    /// A snow kicker. Ski over it to fly.
    static var ramp: Art {
        make("ramp", CGSize(width: 64, height: 40)) { c in
            oval(c, p(32, 8), 62, 12, rgb(0x9fb6d6, 0.5))
            poly(c, [p(4, 6), p(60, 6), p(54, 34), p(10, 34)], rgb(0xe3edf9))
            poly(c, [p(14, 10), p(50, 10), p(47, 30), p(17, 30)], rgb(0xf6faff))
            poly(c, [p(4, 6), p(60, 6), p(58, 12), p(6, 12)], rgb(0xbccde6))
            line(c, p(10, 34), p(54, 34), 2.4, rgb(0xe2533f))
            for x in [16, 28, 40, 52] as [CGFloat] { line(c, p(x - 4, 34), p(x, 34), 2.4, rgb(0xf6c445)) }
        }
    }

    /// One flag of a slalom gate.
    static func flag(red: Bool) -> Art {
        make("flag|\(red)", CGSize(width: 24, height: 44)) { c in
            oval(c, p(6, 3), 10, 4, rgb(0x9fb6d6, 0.5))
            line(c, p(6, 3), p(6, 40), 1.6, rgb(0x4a4f5c))
            poly(c, [p(6, 40), p(22, 34), p(6, 28)], red ? rgb(0xe23b3b) : rgb(0x2f6ae0))
        }
    }

    /// Ski tracks and little drifts that dot the snow.
    static var track: Art {
        make("track", CGSize(width: 4, height: 4)) { c in oval(c, p(2, 2), 3.4, 3.4, rgb(0x9db3d3, 0.55)) }
    }

    static var drift: Art {
        make("drift", CGSize(width: 30, height: 10)) { c in
            oval(c, p(16, 4), 26, 6, rgb(0xc9d8ee, 0.7))
            oval(c, p(14, 6), 22, 5, rgb(0xffffff))
        }
    }

    // MARK: - Mountain for the title screen

    /// A snowy mountain range at dawn, with pines in front. Drawn once at a large size.
    static var mountain: Art {
        let size = CGSize(width: 1600, height: 1000)
        return make("mountain", size, scale: 1) { c in
            var seed: UInt64 = 7
            func rand() -> CGFloat {
                seed = seed &* 6364136223846793005 &+ 1442695040888963407
                return CGFloat((seed >> 33) % 10_000) / 10_000
            }
            // Sky.
            let sky = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(),
                                 colors: [rgb(0x3f5f9e), rgb(0x8fa6d8), rgb(0xf6c6c9)] as CFArray,
                                 locations: [0, 0.55, 1])!
            c.drawLinearGradient(sky, start: p(0, size.height), end: p(0, size.height * 0.35), options: [.drawsAfterEndLocation, .drawsBeforeStartLocation])
            oval(c, p(1180, 560), 260, 260, rgb(0xfff1d6, 0.35))
            oval(c, p(1180, 560), 120, 120, rgb(0xfff6e6, 0.8))

            // Three ranges of peaks, far to near, each with snowy tops.
            let ranges: [(base: CGFloat, height: CGFloat, rock: UInt32, peaks: Int)] = [
                (430, 380, 0x8d9ccb, 6), (330, 330, 0x6c7fb3, 5), (220, 260, 0x546a9e, 4)
            ]
            for r in ranges {
                var pts = [p(0, 0), p(0, r.base)]
                var tops: [CGPoint] = []
                let step = size.width / CGFloat(r.peaks)
                for i in 0..<r.peaks {
                    let x0 = CGFloat(i) * step
                    let peak = p(x0 + step * (0.3 + rand() * 0.4), r.base + r.height * (0.6 + rand() * 0.4))
                    pts.append(peak)
                    tops.append(peak)
                    pts.append(p(x0 + step, r.base + r.height * (0.15 + rand() * 0.25)))
                }
                pts += [p(size.width, 0)]
                poly(c, pts, rgb(r.rock))
                for t in tops {
                    let w = r.height * 0.42, d = r.height * 0.3
                    poly(c, [t, p(t.x + w * 0.5, t.y - d), p(t.x + w * 0.22, t.y - d * 0.8), p(t.x, t.y - d * 1.05),
                             p(t.x - w * 0.24, t.y - d * 0.78), p(t.x - w * 0.5, t.y - d)], rgb(0xf7faff))
                }
            }

            // The near slope, white and smooth, sweeping down.
            c.setFillColor(rgb(0xf4f8fe))
            c.move(to: p(0, 0))
            c.addLine(to: p(0, 260))
            c.addCurve(to: p(size.width, 120), control1: p(500, 330), control2: p(1100, 120))
            c.addLine(to: p(size.width, 0))
            c.closePath()
            c.fillPath()
            c.setFillColor(rgb(0xdfe8f6))
            c.move(to: p(0, 0))
            c.addLine(to: p(0, 120))
            c.addCurve(to: p(size.width, 40), control1: p(600, 190), control2: p(1200, 30))
            c.addLine(to: p(size.width, 0))
            c.closePath()
            c.fillPath()

            // Pines along the edges.
            for i in 0..<18 {
                let left = i < 9
                let x = left ? CGFloat(i) * 40 + rand() * 20 : size.width - CGFloat(i - 9) * 42 - rand() * 20
                let ground: CGFloat = left ? 250 - CGFloat(i) * 6 : 120 + CGFloat(i - 9) * 4
                let h = 90 + rand() * 70, w = h * 0.55
                for k in 0..<3 {
                    let y0 = ground + CGFloat(k) * h * 0.26
                    let tw = w * (1 - CGFloat(k) * 0.25)
                    poly(c, [p(x - tw / 2, y0), p(x + tw / 2, y0), p(x, y0 + h * 0.42)], rgb(0x1c4d3b))
                    poly(c, [p(x - tw * 0.18, y0 + h * 0.3), p(x, y0 + h * 0.42), p(x + tw * 0.18, y0 + h * 0.3)], rgb(0xf7faff))
                }
            }
        }
    }
}
