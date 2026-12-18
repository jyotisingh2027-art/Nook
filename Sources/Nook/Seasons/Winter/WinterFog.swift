import AppKit
import SpriteKit

/// Winter fog: a cold, misty haze over the whole screen with big soft clouds rolling across it,
/// over your windows too. Low is a light mist; High makes the screen properly cloudy.
/// It never takes clicks, so everything underneath still works.
final class WinterFog {
    let layer = SKNode()
    /// An even haze over the whole screen, underneath the moving clouds.
    private let haze = SKSpriteNode(color: NSColor(red: 0.9, green: 0.93, blue: 0.98, alpha: 1), size: .zero)

    /// 0 is off; 1 is thick fog.
    var level: Double = 0

    /// Hooks into the winter scene: true where a window is.
    var isCovered: (CGPoint) -> Bool = { _ in false }

    private struct Puff {
        let node: SKSpriteNode
        var x: CGFloat
        let y: CGFloat
        let drift: CGFloat      // its own slow sideways speed
        let weight: CGFloat     // how dense this puff is compared with the others
        let phase: CGFloat
        var shown: CGFloat      // current opacity, eased so puffs fade rather than pop
    }

    private var puffs: [Puff] = []

    /// A soft round cloud that fades to nothing at its edges; sprites stretch it wide.
    private static let texture: SKTexture = {
        let px = 128
        let ctx = CGContext(data: nil, width: px, height: px, bitsPerComponent: 8, bytesPerRow: 0,
                            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        let c = CGPoint(x: px / 2, y: px / 2)
        var colors: [CGColor] = []
        var stops: [CGFloat] = []
        for i in 0...8 {
            let t = CGFloat(i) / 8
            let a = 1 - t * t * (3 - 2 * t)             // smooth falloff
            colors.append(CGColor(red: 0.96, green: 0.97, blue: 1, alpha: a))
            stops.append(t)
        }
        let g = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors as CFArray, locations: stops)!
        ctx.drawRadialGradient(g, startCenter: c, startRadius: 0, endCenter: c, endRadius: CGFloat(px) / 2, options: [])
        let t = SKTexture(cgImage: ctx.makeImage()!)
        t.filteringMode = .linear
        return t
    }()

    func step(dt: CGFloat, size: CGSize, wind: CGFloat, clock: Double) {
        guard size.width > 10 else { return }
        if haze.parent == nil {
            haze.anchorPoint = .zero
            haze.alpha = 0
            layer.addChild(haze)
        }
        haze.size = size
        let hazeTarget = CGFloat(level <= 0 ? 0 : 0.05 + level * 0.17)        // low ≈ 0.1, high ≈ 0.22
        haze.alpha += (hazeTarget - haze.alpha) * min(1, dt * 1.2)

        // More clouds on bigger screens and in thicker fog.
        let area = size.width * size.height / (1440 * 900)
        let wanted = level <= 0 ? 0 : Int((12 + level * 30) * Double(area))
        while puffs.count < wanted { addPuff(size: size) }
        if puffs.count > wanted {
            for p in puffs[wanted...] { p.node.removeFromParent() }
            puffs.removeLast(puffs.count - wanted)
        }

        let density = CGFloat(0.12 + level * 0.3)                              // low ≈ 0.22, high ≈ 0.42
        for i in puffs.indices {
            var p = puffs[i]
            p.x += (p.drift + wind * 0.4) * dt
            let half = p.node.size.width / 2
            if p.x > size.width + half { p.x = -half } else if p.x < -half { p.x = size.width + half }
            p.node.position = CGPoint(x: p.x, y: p.y)
            // The clouds thicken and thin as they roll along.
            let breathe = 0.7 + 0.3 * CGFloat(sin(clock * 0.2 + Double(p.phase)))
            let target = density * p.weight * breathe
            p.shown += (target - p.shown) * min(1, dt * 1.5)
            p.node.alpha = p.shown
            puffs[i] = p
        }
    }

    private func addPuff(size: CGSize) {
        let node = SKSpriteNode(texture: Self.texture)
        let w = size.width * CGFloat.random(in: 0.35...0.75)
        node.size = CGSize(width: w, height: w * CGFloat.random(in: 0.35...0.55))
        node.alpha = 0
        // Clouds everywhere on the screen, a little thicker towards the bottom.
        let y = size.height * pow(CGFloat.random(in: 0...1), 1.2)
        layer.addChild(node)
        puffs.append(Puff(node: node, x: CGFloat.random(in: 0...size.width), y: y,
                          drift: CGFloat.random(in: 18...45) * (Bool.random() ? 1 : 0.7),
                          weight: CGFloat.random(in: 0.6...1.2), phase: CGFloat.random(in: 0...6.28), shown: 0))
    }
}
