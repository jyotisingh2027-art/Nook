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
    /// Where the skier's boots touch the snow in the drawing.
    static let skierFeet = CGPoint(x: 22, y: 10)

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

    // MARK: - The skier, seen from behind as they ski away from you

    static func skier(_ pose: SkierPose) -> Art {
        make("skierBack|\(pose)", skierSize) { c in
            let ski = rgb(0xe23b3b), tip = rgb(0xff7b6b), pole = rgb(0x9aa3ad), pants = rgb(0x2b3a67)
            let jacket = rgb(0x18a0a8), hat = rgb(0xf2c14e), strap = rgb(0xff8a3d), glove = rgb(0x222831)
            let pack = rgb(0x2f6ae0), packStrap = rgb(0x1d4fb0), white = rgb(0xffffff)

            if pose == .crash {
                // Tumbled over: skis crossed, poles flung, a puff of snow.
                oval(c, p(22, 12), 36, 12, rgb(0xdfe9f7))
                line(c, p(5, 8), p(39, 22), 3.4, ski)
                line(c, p(6, 22), p(38, 6), 3.4, ski)
                line(c, p(4, 30), p(16, 40), 1.3, pole)
                line(c, p(40, 28), p(30, 42), 1.3, pole)
                box(c, 10, 16, 22, 13, 5, jacket)
                box(c, 14, 18, 10, 9, 3, pack)
                oval(c, p(9, 22), 8, 8, pants)
                oval(c, p(34, 24), 11, 11, hat)
                oval(c, p(38, 28), 4, 4, white)
                for (x, y, r) in [(6, 40, 5), (38, 44, 4), (22, 46, 3.5), (14, 8, 3)] as [(CGFloat, CGFloat, CGFloat)] {
                    oval(c, p(x, y), r * 2, r * 2, white)
                }
                return
            }

            let tuck = pose == .tuck, air = pose == .air
            let hip: CGFloat = tuck ? 22 : 28
            let top: CGFloat = tuck ? 36 : 46
            let spread: CGFloat = air ? 3 : 0

            // Skis: tails near you at the bottom, tips heading away up the slope, peeking out past the legs.
            for side in [-1, 1] as [CGFloat] {
                let tail = 22 + side * (8 + spread), tipX = 22 + side * (10 + spread)
                poly(c, [p(tail - 2.6, 1), p(tail + 2.6, 1), p(tipX + 1.8, 34), p(tipX - 1.8, 34)], ski)
                oval(c, p(tipX, 34), 3.6, 3.2, tip)
            }

            // Poles: planted behind you, tucked under the arms, or waved in the air.
            let hands: [CGPoint]
            if air {
                hands = [p(9, top - 2), p(35, top - 2)]
                line(c, hands[0], p(2, top + 14), 1.3, pole)
                line(c, hands[1], p(42, top + 14), 1.3, pole)
            } else if tuck {
                hands = [p(12, hip + 6), p(32, hip + 6)]
                line(c, hands[0], p(1, hip + 2), 1.3, pole)
                line(c, hands[1], p(43, hip + 2), 1.3, pole)
            } else {
                hands = [p(8, 30), p(36, 30)]
                line(c, hands[0], p(4, 6), 1.3, pole)
                line(c, hands[1], p(40, 6), 1.3, pole)
                oval(c, p(4, 6), 4, 2, rgb(0x6b7480))
                oval(c, p(40, 6), 4, 2, rgb(0x6b7480))
            }

            // Legs and boots.
            line(c, p(18, hip), p(16.5, 13), 5.2, pants)
            line(c, p(26, hip), p(27.5, 13), 5.2, pants)
            oval(c, p(16, 12), 6.5, 5, glove)
            oval(c, p(28, 12), 6.5, 5, glove)

            // Jacket from behind, with a little backpack.
            box(c, 12, hip - 2, 20, top - hip + 2, 6, jacket)
            box(c, 15.5, hip + 1, 13, top - hip - 4, 3.5, pack)
            line(c, p(17, top - 3), p(17, hip + 2), 1.2, packStrap)
            line(c, p(27, top - 3), p(27, hip + 2), 1.2, packStrap)
            line(c, p(14, top - 3), hands[0], 3.8, jacket)
            line(c, p(30, top - 3), hands[1], 3.8, jacket)
            for h in hands { oval(c, h, 4.2, 4.2, glove) }

            // The back of the head: woolly hat, goggle strap, pompom.
            let hy = top + 6
            oval(c, p(22, hy), 12, 12, hat)
            box(c, 15.8, hy - 2.2, 12.4, 3, 1.5, strap)
            oval(c, p(22, hy + 6.5), 4, 4, white)
        }
    }

    /// A soft shadow under the skier, which stays on the snow during jumps.
    static var shadow: Art {
        make("shadow", CGSize(width: 40, height: 14)) { c in
            oval(c, p(20, 7), 38, 12, rgb(0x6f8db8, 0.35))
        }
    }

    // MARK: - Things on the slope

    /// A tall, snowy pine: stacked tiers of branches with snow on each, on a short trunk.
    static func pine(big: Bool) -> Art {
        let size = big ? CGSize(width: 64, height: 170) : CGSize(width: 50, height: 130)
        return make("pine|\(big)", size) { c in
            let w = size.width, h = size.height, cx = w / 2
            oval(c, p(cx, 6), w * 0.8, 10, rgb(0x9fb6d6, 0.45))
            box(c, cx - 3.5, 4, 7, 16, 1.5, rgb(0x6b4a2f))
            let green = rgb(0x1f5c43), shade = rgb(0x174633), snow = rgb(0xffffff)
            let tiers = big ? 5 : 4
            let th = (h - 16) / CGFloat(tiers) * 1.5
            for i in 0..<tiers {
                let f = CGFloat(i) / CGFloat(tiers - 1)
                let y0 = 16 + f * (h - 16 - th)
                let tw = w * (0.96 - 0.62 * f)
                poly(c, [p(cx - tw / 2, y0), p(cx + tw / 2, y0), p(cx, y0 + th)], green)
                poly(c, [p(cx, y0), p(cx + tw / 2, y0), p(cx, y0 + th)], shade)
                poly(c, [p(cx - tw * 0.3, y0 + th * 0.4), p(cx, y0 + th), p(cx + tw * 0.3, y0 + th * 0.4),
                         p(cx + tw * 0.12, y0 + th * 0.5), p(cx, y0 + th * 0.44), p(cx - tw * 0.14, y0 + th * 0.52)], snow)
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

    // MARK: - Sky, distant mountains and the slope (for the run)

    /// Sky with snowy peaks along the bottom edge, which sits on the horizon. Wide, so it can slide sideways.
    static var horizon: Art {
        let size = CGSize(width: 2400, height: 600)
        return make("horizon", size, scale: 1) { c in
            var seed: UInt64 = 11
            func rand() -> CGFloat {
                seed = seed &* 6364136223846793005 &+ 1442695040888963407
                return CGFloat((seed >> 33) % 10_000) / 10_000
            }
            let sky = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(),
                                 colors: [rgb(0x34528f), rgb(0x7f97cf), rgb(0xe9c3cf)] as CFArray,
                                 locations: [0, 0.6, 1])!
            c.drawLinearGradient(sky, start: p(0, size.height), end: p(0, 0), options: [])
            oval(c, p(1700, 330), 220, 220, rgb(0xfff1d6, 0.3))
            oval(c, p(1700, 330), 90, 90, rgb(0xfff6e6, 0.85))

            // Two ranges of peaks with snowy tops, far (paler) then near.
            let ranges: [(base: CGFloat, height: CGFloat, rock: UInt32, step: CGFloat)] = [
                (60, 330, 0x8a9acb, 260), (0, 250, 0x667ab0, 210)
            ]
            for r in ranges {
                var pts = [p(0, 0)]
                var tops: [CGPoint] = []
                var x: CGFloat = -40
                while x < size.width + 40 {
                    let peak = p(x + r.step * (0.3 + rand() * 0.4), r.base + r.height * (0.55 + rand() * 0.45))
                    pts.append(peak)
                    tops.append(peak)
                    x += r.step * (0.8 + rand() * 0.5)
                    pts.append(p(x, r.base + r.height * (0.12 + rand() * 0.22)))
                }
                pts.append(p(size.width + 40, 0))
                poly(c, pts, rgb(r.rock))
                for t in tops {
                    let w = r.height * 0.5, d = r.height * 0.32
                    poly(c, [t, p(t.x + w * 0.5, t.y - d), p(t.x + w * 0.2, t.y - d * 0.78), p(t.x, t.y - d * 1.05),
                             p(t.x - w * 0.22, t.y - d * 0.76), p(t.x - w * 0.5, t.y - d)], rgb(0xf7faff))
                }
            }
            // A soft haze where the slope meets the mountains.
            let haze = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(),
                                  colors: [rgb(0xf2f6fd, 1), rgb(0xf2f6fd, 0)] as CFArray, locations: [0, 1])!
            c.drawLinearGradient(haze, start: p(0, 0), end: p(0, 70), options: [])
        }
    }

    /// The slope: brighter snow up close, a touch of blue towards the horizon.
    static var slope: Art {
        make("slope", CGSize(width: 16, height: 256), scale: 1) { c in
            let g = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(),
                               colors: [rgb(0xfbfdff), rgb(0xeef4fc), rgb(0xdfe8f6)] as CFArray,
                               locations: [0, 0.6, 1])!
            c.drawLinearGradient(g, start: p(0, 0), end: p(0, 256), options: [])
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
