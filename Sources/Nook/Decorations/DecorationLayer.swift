import SpriteKit

/// Shows every decoration on one screen. Each screen draws all decorations shifted by its own
/// position, so items (and string lights) can span screens naturally.
final class DecorationLayer: SKNode {
    private let origin: CGPoint
    private var nodes: [UUID: DecorationSprite] = [:]
    private var hasSynced = false

    /// Decorations sit in front of settled snow but behind the nearest falling flakes.
    static let baseZ: CGFloat = 12

    init(screenOrigin: CGPoint) {
        origin = screenOrigin
        super.init()
    }

    required init?(coder aDecoder: NSCoder) { fatalError("not used") }

    func sync() {
        let store = DecorationStore.shared
        isHidden = store.isHidden
        var seen = Set<UUID>()
        // The decoration being designed in the menu is shown on top of the others.
        var all = store.items
        if let p = store.preview { all.append(p) }
        for (i, d) in all.enumerated() {
            seen.insert(d.id)
            let node: DecorationSprite
            if let n = nodes[d.id] { node = n } else {
                node = DecorationSprite()
                nodes[d.id] = node
                addChild(node)
                if hasSynced {   // a new decoration: a little "pop" so you can see where it landed
                    node.setScale(0.4)
                    let pop = SKAction.scale(to: 1, duration: 0.35)
                    pop.timingMode = .easeOut
                    node.run(pop)
                }
            }
            node.zPosition = DecorationLayer.baseZ + CGFloat(i) * 0.01
            // The decoration you clicked is outlined, so you can see what Delete will remove.
            node.update(d, origin: origin, selected: store.selectedID == d.id && d.id != store.preview?.id)
        }
        hasSynced = true
        for (id, node) in nodes where !seen.contains(id) {
            node.removeFromParent()
            nodes[id] = nil
        }
    }
}

final class DecorationSprite: SKNode {
    private let sprite = SKSpriteNode()
    private let extras = SKNode()
    /// Holds the picture, its glows and its selection box, centred, so the whole thing turns together.
    private let body = SKNode()
    private var outline: SKShapeNode?
    private var contentKey = ""
    private var outlineKey = ""

    override init() {
        super.init()
        sprite.anchorPoint = CGPoint(x: 0.5, y: 0)
        addChild(body)
        body.addChild(sprite)
        body.addChild(extras)
    }

    required init?(coder aDecoder: NSCoder) { fatalError("not used") }

    func update(_ d: PlacedDecoration, origin: CGPoint, selected: Bool) {
        if d.kind == .lights {
            position = .zero
            body.position = .zero
            body.zRotation = 0
            sprite.position = .zero
            extras.position = .zero
            let key = "\(d.x),\(d.y),\(d.x2),\(d.y2),\(d.sag),\(String(describing: d.bends)),\(d.option("colors")),\(d.option("wire")),\(d.option("bulb")),\(origin)"
            if key != contentKey {
                contentKey = key
                buildLights(d, origin: origin)
            }
            setOutline(selected, key: "L\(key)") { self.lightsOutline(d, origin: origin) }
            return
        }

        position = CGPoint(x: d.x - origin.x, y: d.y - origin.y)
        let r = DecorationRenderer.shared.render(d)
        // Turn around the middle of the decoration.
        body.position = CGPoint(x: 0, y: r.size.height / 2)
        body.zRotation = CGFloat(d.rotation ?? 0)
        sprite.position = CGPoint(x: 0, y: -r.size.height / 2)
        extras.position = sprite.position
        let opts = d.options.sorted { $0.key < $1.key }.map { "\($0.key)=\($0.value)" }.joined(separator: ",")
        let key = "\(d.kind)|\(d.scale)|\(opts)|\(d.seed)"
        if key != contentKey {
            contentKey = key
            sprite.isHidden = false
            sprite.texture = SKTexture(cgImage: r.image)
            sprite.size = r.size
            extras.removeAllChildren()
            for light in r.lights {
                let g = glowNode(color: light.color, size: light.radius * 2)
                g.position = CGPoint(x: light.p.x - r.size.width / 2, y: light.p.y)
                twinkle(g)
                extras.addChild(g)
            }
            for f in r.flames {
                let g = glowNode(color: CGColor(red: 1, green: 0.75, blue: 0.35, alpha: 1), size: 34 * CGFloat(d.scale))
                g.position = CGPoint(x: f.x - r.size.width / 2, y: f.y)
                flicker(g)
                extras.addChild(g)
            }
        }
        setOutline(selected, key: "S\(r.size)") {
            let b = DecorationStore.shared.box(d)
            let rect = CGRect(x: -b.half.width, y: -b.half.height, width: b.half.width * 2, height: b.half.height * 2)
            let o = SKShapeNode(rect: rect, cornerRadius: 6)
            // Square handles on the corners to resize.
            for c in b.corners {
                let h = SKShapeNode(rect: CGRect(x: c.x - 6, y: c.y - 6, width: 12, height: 12), cornerRadius: 2)
                h.fillColor = .white
                h.strokeColor = NSColor(red: 0.2, green: 0.55, blue: 1, alpha: 1)
                h.lineWidth = 2
                h.zPosition = 1
                o.addChild(h)
            }
            // A round handle on a short stalk above the box to turn it.
            let stalk = CGMutablePath()
            stalk.move(to: CGPoint(x: 0, y: b.half.height))
            stalk.addLine(to: CGPoint(x: 0, y: b.rotateHandle.y - 8))
            let stalkNode = SKShapeNode(path: stalk)
            stalkNode.strokeColor = NSColor(red: 0.2, green: 0.55, blue: 1, alpha: 1)
            stalkNode.lineWidth = 2
            o.addChild(stalkNode)
            let turn = SKShapeNode(circleOfRadius: 8)
            turn.position = b.rotateHandle
            turn.fillColor = .white
            turn.strokeColor = NSColor(red: 0.2, green: 0.55, blue: 1, alpha: 1)
            turn.lineWidth = 2
            turn.zPosition = 1
            let arrow = SKLabelNode(text: "↻")
            arrow.fontName = "HelveticaNeue-Bold"
            arrow.fontSize = 12
            arrow.fontColor = NSColor(red: 0.2, green: 0.55, blue: 1, alpha: 1)
            arrow.verticalAlignmentMode = .center
            turn.addChild(arrow)
            o.addChild(turn)
            o.addChild(self.removeButton(at: b.removeHandle))
            return o
        }
    }

    // MARK: - String lights

    private func buildLights(_ d: PlacedDecoration, origin: CGPoint) {
        sprite.isHidden = true
        extras.removeAllChildren()
        let pts = StringLightsGeometry.points(d, count: 60).map { CGPoint(x: $0.x - origin.x, y: $0.y - origin.y) }
        let wire = CGMutablePath()
        wire.addLines(between: pts)
        let wireNode = SKShapeNode(path: wire)
        wireNode.strokeColor = NSColor(cgColor: BulbArt.wireColor(d.option("wire"))) ?? .darkGray
        wireNode.lineWidth = 2
        wireNode.isAntialiased = true
        extras.addChild(wireNode)

        // Bulbs every ~26 points along the wire.
        let colors = lightColors(d.option("colors"))
        var lengthSoFar: CGFloat = 0, next: CGFloat = 8, index = 0
        for (a, b) in zip(pts, pts.dropFirst()) {
            let seg = hypot(b.x - a.x, b.y - a.y)
            while next <= lengthSoFar + seg {
                let t = (next - lengthSoFar) / max(seg, 0.001)
                let p = CGPoint(x: a.x + (b.x - a.x) * t, y: a.y + (b.y - a.y) * t + 1)
                let c = colors[index % colors.count]
                let shape = d.option("bulb")
                // A coloured glass bulb in a dark socket, hanging from the wire.
                let bulb = SKSpriteNode(texture: BulbArt.texture(shape, colour: c))
                bulb.size = BulbArt.size(shape)
                bulb.anchorPoint = CGPoint(x: 0.5, y: 1)
                bulb.position = p
                bulb.zRotation = CGFloat.random(in: -0.12...0.12)
                bulb.zPosition = 0.3
                extras.addChild(bulb)
                // A small soft halo behind the glass, so the bulb itself stays clearly visible.
                let g = glowNode(color: c, size: 24)
                g.position = CGPoint(x: p.x, y: p.y - bulb.size.height * 0.6)
                g.zPosition = 0.2
                twinkle(g)
                extras.addChild(g)
                next += 26
                index += 1
            }
            lengthSoFar += seg
        }
    }

    private func lightsOutline(_ d: PlacedDecoration, origin: CGPoint) -> SKShapeNode {
        let path = CGMutablePath()
        for p in [d.point, d.point2] {
            path.addEllipse(in: CGRect(x: p.x - origin.x - 9, y: p.y - origin.y - 9, width: 18, height: 18))
        }
        // Two more handles along the strand for shaping it.
        for p in StringLightsGeometry.bendPoints(d) {
            path.addEllipse(in: CGRect(x: p.x - origin.x - 7, y: p.y - origin.y - 7, width: 14, height: 14))
        }
        let o = SKShapeNode(path: path)
        let b = DecorationStore.shared.removeButtonPoint(d)
        o.addChild(removeButton(at: CGPoint(x: b.x - origin.x, y: b.y - origin.y)))
        return o
    }

    private func lightColors(_ name: String) -> [CGColor] {
        let hex: [UInt32]
        switch name {
        case "multi": hex = [0xff3b3b, 0x2fd16b, 0xffc928, 0x3d8bff, 0xff8a2a, 0xff5fbf, 0x3fe0e0]
        case "icy": hex = [0xbfe8ff, 0x8fd0ff, 0xffffff]
        case "candy": hex = [0xff4d5e, 0xffffff]
        case "pink": hex = [0xff8ad8, 0xffc2e6, 0xff5fa8]
        default: hex = [0xffd88a, 0xffe7b0, 0xffc66b]
        }
        return hex.map { rgb($0) }
    }

    // MARK: - Helpers

    private func setOutline(_ show: Bool, key: String, make: () -> SKShapeNode) {
        if !show {
            outline?.removeFromParent(); outline = nil; outlineKey = ""
            return
        }
        guard key != outlineKey || outline == nil else { return }
        outline?.removeFromParent()
        let o = make()
        o.strokeColor = NSColor(red: 0.2, green: 0.55, blue: 1, alpha: 1)
        o.lineWidth = 3
        o.glowWidth = 0
        o.fillColor = NSColor(red: 0.2, green: 0.55, blue: 1, alpha: 0.1)
        o.zPosition = 0.5
        body.addChild(o)
        outline = o
        outlineKey = key
    }

    /// A red circle with a white ✕: click it to remove the selected decoration.
    private func removeButton(at p: CGPoint) -> SKNode {
        let circle = SKShapeNode(circleOfRadius: 11)
        circle.fillColor = NSColor(red: 0.9, green: 0.22, blue: 0.24, alpha: 1)
        circle.strokeColor = .white
        circle.lineWidth = 2
        circle.glowWidth = 0
        circle.position = p
        circle.zPosition = 1
        let cross = CGMutablePath()
        cross.move(to: CGPoint(x: -4.5, y: -4.5)); cross.addLine(to: CGPoint(x: 4.5, y: 4.5))
        cross.move(to: CGPoint(x: -4.5, y: 4.5)); cross.addLine(to: CGPoint(x: 4.5, y: -4.5))
        let x = SKShapeNode(path: cross)
        x.strokeColor = .white
        x.lineWidth = 2.5
        x.lineCap = .round
        circle.addChild(x)
        return circle
    }

    /// A soft halo: bright only in a small centre, fading out fast, so light spills around
    /// the object without hiding it.
    static let haloTexture: SKTexture = {
        let n = 64
        let ctx = CGContext(data: nil, width: n, height: n, bitsPerComponent: 8, bytesPerRow: 0,
                            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        let colours = [CGColor(gray: 1, alpha: 0.75), CGColor(gray: 1, alpha: 0.32), CGColor(gray: 1, alpha: 0.1), CGColor(gray: 1, alpha: 0)] as CFArray
        let g = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colours, locations: [0, 0.22, 0.55, 1])!
        let c = CGPoint(x: n / 2, y: n / 2)
        ctx.drawRadialGradient(g, startCenter: c, startRadius: 0, endCenter: c, endRadius: CGFloat(n) / 2, options: [])
        return SKTexture(cgImage: ctx.makeImage()!)
    }()

    private func glowNode(color: CGColor, size: CGFloat) -> SKSpriteNode {
        let g = SKSpriteNode(texture: DecorationSprite.haloTexture)
        g.size = CGSize(width: size, height: size)
        g.color = NSColor(cgColor: color) ?? .white
        g.colorBlendFactor = 1
        g.blendMode = .add
        g.alpha = 0.5
        g.zPosition = 0.2
        return g
    }

    private func twinkle(_ n: SKNode) {
        let down = SKAction.fadeAlpha(to: CGFloat.random(in: 0.2...0.32), duration: Double.random(in: 0.5...1.4))
        let up = SKAction.fadeAlpha(to: CGFloat.random(in: 0.45...0.6), duration: Double.random(in: 0.5...1.4))
        down.timingMode = .easeInEaseOut; up.timingMode = .easeInEaseOut
        n.run(.sequence([.wait(forDuration: Double.random(in: 0...1.5)), .repeatForever(.sequence([down, up]))]))
    }

    private func flicker(_ n: SKNode) {
        var steps: [SKAction] = []
        for _ in 0..<6 {
            steps.append(.group([.scale(to: CGFloat.random(in: 0.8...1.15), duration: Double.random(in: 0.08...0.2)),
                                 .fadeAlpha(to: CGFloat.random(in: 0.35...0.55), duration: Double.random(in: 0.08...0.2))]))
        }
        n.run(.repeatForever(.sequence(steps)))
    }
}

/// Shapes for string-light bulbs (drawn white, then tinted).
enum BulbArt {
    private static var cache: [String: SKTexture] = [:]

    static func wireColor(_ name: String) -> CGColor {
        switch name {
        case "white": return rgb(0xe8ecf2)
        case "brown": return rgb(0x5a3a24)
        default: return rgb(0x1f3a26)
        }
    }

    static func path(_ shape: String, in r: CGRect) -> CGPath {
        switch shape {
        case "classic":   // a little cone-shaped bulb
            let p = CGMutablePath()
            p.move(to: CGPoint(x: r.midX, y: r.minY))
            p.addQuadCurve(to: CGPoint(x: r.minX + r.width * 0.15, y: r.minY + r.height * 0.75), control: CGPoint(x: r.minX - r.width * 0.1, y: r.minY + r.height * 0.3))
            p.addLine(to: CGPoint(x: r.maxX - r.width * 0.15, y: r.minY + r.height * 0.75))
            p.addQuadCurve(to: CGPoint(x: r.midX, y: r.minY), control: CGPoint(x: r.maxX + r.width * 0.1, y: r.minY + r.height * 0.3))
            p.closeSubpath()
            p.addRect(CGRect(x: r.midX - r.width * 0.22, y: r.minY + r.height * 0.75, width: r.width * 0.44, height: r.height * 0.25))
            return p
        case "star":
            let p = CGMutablePath()
            let c = CGPoint(x: r.midX, y: r.midY), R = min(r.width, r.height) / 2
            for i in 0..<10 {
                let a = CGFloat(i) * .pi / 5 + .pi / 2
                let rr = i % 2 == 0 ? R : R * 0.45
                let q = CGPoint(x: c.x + cos(a) * rr, y: c.y + sin(a) * rr)
                if i == 0 { p.move(to: q) } else { p.addLine(to: q) }
            }
            p.closeSubpath()
            return p
        case "classic-glass":   // a C9-style bulb: round at the bottom, tapering up to the socket
            let p = CGMutablePath()
            p.move(to: CGPoint(x: r.midX - r.width * 0.28, y: r.maxY))
            p.addCurve(to: CGPoint(x: r.midX, y: r.minY), control1: CGPoint(x: r.minX - r.width * 0.05, y: r.midY + r.height * 0.05),
                       control2: CGPoint(x: r.minX + r.width * 0.05, y: r.minY))
            p.addCurve(to: CGPoint(x: r.midX + r.width * 0.28, y: r.maxY), control1: CGPoint(x: r.maxX - r.width * 0.05, y: r.minY),
                       control2: CGPoint(x: r.maxX + r.width * 0.05, y: r.midY + r.height * 0.05))
            p.closeSubpath()
            return p
        default:
            return CGPath(ellipseIn: r, transform: nil)
        }
    }

    /// On-screen size of one bulb including its socket.
    static func size(_ shape: String) -> CGSize {
        switch shape {
        case "star": return CGSize(width: 13, height: 17)
        case "classic": return CGSize(width: 9, height: 17)
        default: return CGSize(width: 9, height: 15)
        }
    }

    /// One bulb drawn in its own colour: glass that's lighter in the middle and deeper at the
    /// edge, a little white highlight, and a dark socket on top where it clips to the wire.
    static func texture(_ shape: String, colour: CGColor) -> SKTexture {
        let comps = colour.converted(to: CGColorSpaceCreateDeviceRGB(), intent: .defaultIntent, options: nil)?.components ?? [1, 1, 1, 1]
        let key = "\(shape)-\(comps.map { String(format: "%.2f", $0) }.joined(separator: ","))"
        if let t = cache[key] { return t }
        let s = size(shape)
        let w = Int(s.width * 4), h = Int(s.height * 4)
        let ctx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0,
                            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        let W = CGFloat(w), H = CGFloat(h)
        let socketH = H * 0.24
        // Glass
        let glass = CGRect(x: W * 0.06, y: 0, width: W * 0.88, height: H - socketH + H * 0.04)
        let r = comps[0], g = comps[1], b = comps[2]
        func mix(_ t: CGFloat) -> CGColor { CGColor(red: r + (1 - r) * t, green: g + (1 - g) * t, blue: b + (1 - b) * t, alpha: 1) }
        func deep(_ t: CGFloat) -> CGColor { CGColor(red: r * t, green: g * t, blue: b * t, alpha: 1) }
        ctx.saveGState()
        ctx.addPath(path(shape == "star" ? "star" : shape == "classic" ? "classic-glass" : "round", in: glass))
        ctx.clip()
        let grad = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: [mix(0.65), mix(0.15), deep(0.72)] as CFArray, locations: [0, 0.45, 1])!
        let hot = CGPoint(x: glass.midX - glass.width * 0.1, y: glass.midY + glass.height * 0.05)
        ctx.drawRadialGradient(grad, startCenter: hot, startRadius: 0, endCenter: CGPoint(x: glass.midX, y: glass.midY),
                               endRadius: max(glass.width, glass.height) * 0.62, options: [.drawsAfterEndLocation])
        ctx.restoreGState()
        // Highlight
        ctx.setFillColor(CGColor(gray: 1, alpha: 0.7))
        ctx.fillEllipse(in: CGRect(x: glass.minX + glass.width * 0.22, y: glass.minY + glass.height * 0.5,
                                   width: glass.width * 0.2, height: glass.height * 0.26))
        // Socket
        let socket = CGRect(x: W * 0.26, y: H - socketH, width: W * 0.48, height: socketH)
        ctx.addPath(CGPath(roundedRect: socket, cornerWidth: W * 0.08, cornerHeight: W * 0.08, transform: nil))
        ctx.setFillColor(CGColor(red: 0.1, green: 0.17, blue: 0.11, alpha: 1))
        ctx.fillPath()
        ctx.setFillColor(CGColor(gray: 1, alpha: 0.18))
        ctx.fill(CGRect(x: socket.minX + socket.width * 0.15, y: socket.minY, width: socket.width * 0.18, height: socket.height))
        let t = SKTexture(cgImage: ctx.makeImage()!)
        cache[key] = t
        return t
    }
}
