import AppKit
import SpriteKit

struct AutumnSeason: Season {
    let id = "autumn"
    let displayName = "Autumn"
    func makeScene(screenFrame: CGRect, visibleTop: CGFloat) -> SeasonScene { AutumnScene(screenFrame: screenFrame, visibleTop: visibleTop) }
}

/// Autumn on one screen: leaves drifting down and piling up on windows and the Dock with pumpkins and toadstools
/// among them, gusts of wind that whirl them about, maple branches in the top corners, mist, visitors, and a
/// harvest moon with geese whenever you like. Everything but the mist stays behind your open windows.
final class AutumnScene: LedgeScene {
    private struct Falling { let node: SKSpriteNode; var pos: CGPoint; let size, speed, phase, spin: CGFloat; var push = CGVector.zero }
    private struct Streak { let node: SKSpriteNode; let y, lag, k: CGFloat }
    private struct Star { let node: SKSpriteNode; let at: CGPoint; let phase: CGFloat }

    private let air = SKNode(), wind = SKNode(), night = SKNode()
    private let boughs = Boughs(AutumnArt.branches), mist = WinterFog(), visitors = AutumnVisitors()
    private let dusk = SKSpriteNode(texture: AutumnArt.nightSky), moon = SKSpriteNode(texture: AutumnArt.moon)
    private var falling: [Falling] = [], streaks: [Streak] = [], stars: [Star] = [], geese: [SKSpriteNode] = []
    private var moonShown: CGFloat = 0, nightClock: CGFloat = 0, flock: (x: CGFloat, y: CGFloat) = (-60, 0.7), nextFlock: CGFloat = 2.5
    private var nextGust = Double.random(in: 7...12), gust: (t: CGFloat, dir: CGFloat)?

    private var heaps: [SurfaceKey: LeafHeap] = [:]
    /// The heap is drawn by LeafHeap; patches only mark where pumpkins grow and where visitors like to stop.
    override var patchTexture: SKTexture { LedgeScene.clear }
    override var bitTexture: SKTexture { AutumnArt.leaves.randomElement()! }
    override var bitGravity: CGFloat { 300 }
    override var patchSpacing: CGFloat { 170 }
    override var patchWidth: ClosedRange<CGFloat> { 100...200 }
    override var patchHeight: (low: CGFloat, high: CGFloat) { (6, 25) }
    override func shaken(_ key: SurfaceKey, velocity: CGVector) { visitors.shaken(key, velocity: velocity) }
    override func bitLanded(_ l: Ledge, x: CGFloat) { settle(on: l, x: x, size: 13) }

    override init(screenFrame: CGRect, visibleTop: CGFloat) {
        super.init(screenFrame: screenFrame, visibleTop: visibleTop)
        night.zPosition = 0.1; boughs.layer.zPosition = 0.5; wind.zPosition = 0.8; mist.layer.zPosition = 1; air.zPosition = 5; settled.zPosition = 10
        dusk.anchorPoint = .zero; dusk.zPosition = 0; moon.zPosition = 0.02
        night.addChild(dusk); night.addChild(moon); night.isHidden = true
        addChild(night)                                  // not with the weather: the moon shows while autumn is paused too
        mist.isCovered = { [unowned self] p in self.insideWindow(p) }
        weatherNodes = [boughs.layer, wind, mist.layer, air, settled, visitors.layer]
        weatherNodes.forEach(addChild)
        visitors.ledges = { [unowned self] in self.ledges }
        visitors.depth = { [unowned self] l, x in self.depth(l, x) }
        visitors.scatter = { [unowned self] p, strength in self.scatter(at: p, strength: strength) }
    }
    required init?(coder aDecoder: NSCoder) { fatalError("not used") }

    override func weatherStep(_ dt: CGFloat) {
        let blow = moveGust(dt)
        moveLeaves(dt, blow)
        boughs.step(dt, on: branchesOn, in: self, clock: CGFloat(clock), sway: 1 + abs(blow) / 90)
        mist.level = fogLevel
        mist.step(dt: dt, size: size, wind: 14 + blow * 0.5, clock: clock)
        stepHeaps(dt, blow)
        visitors.step(dt: dt, visibleTop: visibleTop)
    }

    // MARK: - Heaps

    private func depth(_ l: Ledge, _ x: CGFloat) -> CGFloat { heaps[l.key]?.depth(at: x - l.minX) ?? 0 }

    private func stepHeaps(_ dt: CGFloat, _ blow: CGFloat) {
        for (key, h) in heaps where ledges[key] == nil { h.node.removeFromParent(); heaps[key] = nil }
        for l in order where l.width > 40 {
            let deepest: CGFloat = l.isWindow ? max(8, min(30, visibleTop - l.y - 6)) : 58
            if let h = heaps[l.key], abs(h.width - l.width) > 1 { h.node.removeFromParent(); heaps[l.key] = nil }
            if heaps[l.key] == nil {
                let h = LeafHeap(width: l.width, maxHeight: deepest, fill: 0.55, leaves: l.isWindow ? min(200, Int(l.width / 5)) : min(460, Int(l.width / 2.6)))
                h.node.zPosition = 4.5; settled.addChild(h.node); heaps[l.key] = h
            }
            guard let h = heaps[l.key] else { continue }
            h.maxHeight = deepest
            h.node.position = CGPoint(x: l.minX, y: l.y - 1)
            if leafLevel > 0 { h.grow(dt * deepest * 0.006 * (0.5 + CGFloat(leafLevel))) }         // leaves gather on their own
            if abs(blow) > 20 { h.blow(blow, dt) }
            sweep(h, l, dt)
            h.step(dt, blocked: l.blocked.map { ($0.lowerBound - l.minX)...($0.upperBound - l.minX) })
            for p in l.patches { p.level = h.fullness(at: p.node.position.x - l.minX) }
        }
    }

    /// Moving the pointer through a heap sweeps the leaves along with it.
    private func sweep(_ h: LeafHeap, _ l: Ledge, _ dt: CGFloat) {
        let v = pointerVelocity, speed = hypot(v.dx, v.dy)
        guard speed > 25, let at = pointer else { return }
        let p = CGPoint(x: at.x - l.minX, y: at.y - l.y), deep = h.depth(at: p.x)
        guard p.x > -40, p.x < h.width + 40, p.y > -14, p.y < deep + 38, !h.isCovered(p.x) else { return }
        h.sweep(p, v, dt)
        // A quick swipe throws some up into the air.
        guard deep > 6, Double.random(in: 0...1) < Double(speed / 1000 * 26 * dt) else { return }
        for _ in 0..<2 {
            fling(from: CGPoint(x: at.x + .random(in: -24...24), y: l.y + deep * 0.8), CGVector(dx: v.dx * .random(in: 0.2...0.45), dy: .random(in: 90...200) + max(0, v.dy) * 0.25), size: .random(in: 14...21))
            h.take(at: p.x, 0.8)
        }
    }

    override func shedding(_ l: Ledge, velocity v: CGVector) {
        guard let h = heaps[l.key] else { return }
        for _ in 0..<min(70, Int(l.width / 9)) {
            let x = CGFloat.random(in: 0...l.width)
            guard h.depth(at: x) > 3, !h.isCovered(x) else { continue }
            fling(from: CGPoint(x: l.minX + x, y: l.y + h.depth(at: x) * .random(in: 0.3...1)), CGVector(dx: max(-900, min(900, v.dx * 0.6)) + .random(in: -80...80), dy: max(-500, min(700, v.dy * 0.6)) + .random(in: 40...190)), size: .random(in: 13...20))
        }
        h.keep(0.12)
    }

    // MARK: - Leaves

    private func moveLeaves(_ dt: CGFloat, _ blow: CGFloat) {
        let want = Int(size.width * size.height / 1_000_000 * CGFloat(leafLevel) * (energySaving ? 30 : 62))
        while falling.count < want {
            let n = SKSpriteNode(texture: AutumnArt.leaves.randomElement()!), s = CGFloat.random(in: 18...34)
            n.size = CGSize(width: s, height: s); air.addChild(n)
            falling.append(Falling(node: n, pos: CGPoint(x: .random(in: 0...size.width), y: .random(in: 0...size.height)), size: s, speed: 26 + s * 1.5, phase: .random(in: 0...6.28), spin: .random(in: -1...1)))
        }
        while falling.count > want { falling.removeLast().node.removeFromParent() }
        let t = CGFloat(clock), breeze = sin(t * 0.11) * 20
        for i in falling.indices {
            var p = falling[i]
            let y0 = p.pos.y, swing = sin(t * 1.2 + p.phase)                       // rocks from side to side like a real leaf
            p.pos.y -= (p.speed * (0.6 + 0.55 * abs(swing)) - abs(blow) * 0.12 * (1 + swing)) * dt
            // Leaves in the air are swept along by the pointer too, then drift on.
            if let m = pointer {
                let near = 1 - hypot(p.pos.x - m.x, p.pos.y - m.y) / 110
                if near > 0 { p.push.dx += pointerVelocity.dx * near * 6 * dt; p.push.dy += pointerVelocity.dy * near * 6 * dt }
            }
            let ease = exp(-1.5 * dt)
            p.push = CGVector(dx: max(-520, min(520, p.push.dx * ease)), dy: max(-420, min(420, p.push.dy * ease)))
            p.pos.x += p.push.dx * dt; p.pos.y += p.push.dy * dt
            p.pos.x += (breeze + cos(t * 1.2 + p.phase) * 52 + blow * (0.8 + p.size / 60)) * dt
            let l = landing(x: p.pos.x, from: y0, to: p.pos.y)
            if let l { settle(on: l, x: p.pos.x, size: p.size) }
            if l != nil || p.pos.y < -25 { p.pos = CGPoint(x: .random(in: -40...(size.width + 40)), y: size.height + .random(in: 5...80)) }
            if p.pos.x > size.width + 45 { p.pos.x = -40 } else if p.pos.x < -45 { p.pos.x = size.width + 40 }
            p.node.position = p.pos
            p.node.zRotation = p.phase + t * p.spin + swing * 0.7 - p.push.dx * 0.004
            p.node.yScale = 0.4 + 0.6 * abs(cos(t * 1.4 + p.phase * 2))
            let hide = insideWindow(p.pos)
            if p.node.isHidden != hide { p.node.isHidden = hide }
            falling[i] = p
        }
    }

    /// A leaf lies where it lands for a while; on a pile it makes the pile a little bigger.
    private func settle(on l: Ledge, x: CGFloat, size s: CGFloat) {
        heaps[l.key]?.add(at: x - l.minX, 1.4)
        let top = depth(l, x)
        guard effects < 80 else { return }
        let n = SKSpriteNode(texture: bitTexture)
        n.size = CGSize(width: s, height: s * 0.55); n.position = CGPoint(x: x, y: l.y + max(s * 0.22, top * 0.95)); n.zPosition = 6; n.zRotation = .random(in: -0.35...0.35)
        play(n, in: settled, [(0, 0), (0.25, 1), (6, 1), (8, 0)])
    }

    private func scatter(at p: CGPoint, strength: CGFloat) {
        for _ in 0..<Int(4 + 13 * strength) {
            fling(from: CGPoint(x: p.x + .random(in: -20...20), y: p.y + 14), CGVector(dx: .random(in: -130...130) * strength, dy: .random(in: 90...230) * (0.5 + strength / 2)), size: .random(in: 11...18))
        }
    }

    override func decorate(_ p: Patch, on l: Ledge) {
        let index = l.patches.firstIndex { $0 === p } ?? 0
        guard index % 3 != 2, !l.isWindow || visibleTop - l.y > 60 else { p.node.children.first?.alpha = 0; return }
        if p.node.children.isEmpty {
            let f = AutumnArt.finds[(index + Int(l.patches.first?.fullWidth ?? 0)) % AutumnArt.finds.count], n = SKSpriteNode(texture: f.texture)
            n.size = f.size; n.anchorPoint = CGPoint(x: 0.5, y: 0); n.zPosition = -0.5; n.alpha = 0
            p.node.addChild(n)
        }
        guard let n = p.node.children.first else { return }
        n.position = CGPoint(x: (p.place - 0.5) * 24, y: depth(l, p.node.position.x) * 0.55)
        n.alpha = max(0, min(1, (p.level - 0.3) * 6))
    }

    // MARK: - Wind

    /// Every so often a gust sweeps across, carrying falling leaves with it and lifting some off the piles.
    private func moveGust(_ dt: CGFloat) -> CGFloat {
        if gust == nil, gustsOn, clock >= nextGust {
            nextGust = clock + .random(in: 15...28)
            gust = (0, Bool.random() ? 1 : -1)
            for _ in 0..<5 {
                let n = SKSpriteNode(texture: AutumnArt.gust), k = CGFloat.random(in: 0.7...1.3)
                n.alpha = 0; n.zPosition = 0.01 * CGFloat(streaks.count); wind.addChild(n)
                streaks.append(Streak(node: n, y: .random(in: 0.18...0.86) * size.height, lag: .random(in: 0...0.35), k: k))
            }
        }
        guard var g = gust else { return 0 }
        let long: CGFloat = 4.2
        g.t += dt
        let k = g.t / long, force = sin(min(1, k) * .pi), blow = g.dir * force * 330
        for s in streaks {
            let u = (k - s.lag) / 0.65, w = 240 * s.k, h = 60 * s.k, path = size.width + w * 2
            s.node.isHidden = u <= 0 || u >= 1
            guard !s.node.isHidden else { continue }
            let x = -w + path * u, right = g.dir > 0
            // The drawing curls to the right; for a wind from the right the picture itself is flipped.
            if !right, s.node.userData == nil { s.node.userData = [:]; s.node.texture = AutumnScene.gustLeft }
            s.node.size = CGSize(width: w, height: h)
            s.node.position = CGPoint(x: right ? x : size.width - x, y: s.y + sin(u * 5) * 16)
            s.node.alpha = sin(u * .pi) * 0.6
            keepBehindWindows(s.node)
        }
        for l in order { for p in l.patches where p.level > 0.15 && !p.node.isHidden && Double.random(in: 0...1) < Double(dt * force * 3.4) {
            heaps[l.key]?.take(at: p.node.position.x - l.minX, 1)
            fling(from: CGPoint(x: p.node.position.x + .random(in: -0.4...0.4) * p.node.size.width, y: l.y + 4 + depth(l, p.node.position.x)), CGVector(dx: g.dir * .random(in: 90...260), dy: .random(in: 60...210)), size: .random(in: 11...18))
        } }
        if g.t >= long { streaks.forEach { $0.node.removeFromParent() }; streaks = []; gust = nil } else { gust = g }
        return blow
    }
    private static let gustLeft: SKTexture = {
        let i = AutumnArt.gust.cgImage(), c = CGContext(data: nil, width: i.width, height: i.height, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        c.translateBy(x: CGFloat(i.width), y: 0); c.scaleBy(x: -1, y: 1); c.draw(i, in: CGRect(x: 0, y: 0, width: i.width, height: i.height))
        return SKTexture(cgImage: c.makeImage()!)
    }()
    /// For the preview: brings the next gust forward.
    func gustSoon() { nextGust = 0 }

    // MARK: - Harvest moon

    /// The moon, stars and geese carry on even while the rest of autumn is paused.
    override func alwaysStep(_ dt: CGFloat) {
        moonShown += ((moonOn ? 1 : 0) - moonShown) * min(1, dt * 1.3)
        let hide = moonShown < 0.01
        if night.isHidden != hide { night.isHidden = hide }
        guard !hide else { return }
        nightClock += dt
        dusk.size = size; dusk.alpha = moonShown; keepBehindWindows(dusk, also: dockLocal)
        let m = CGPoint(x: size.width * 0.66, y: visibleTop * 0.68)
        moon.size = CGSize(width: 440, height: 440); moon.position = m; moon.alpha = moonShown; keepBehindWindows(moon, also: dockLocal)
        if stars.isEmpty {
            for _ in 0..<Int(max(24, min(80, size.width * size.height / 26_000))) {
                let n = SKSpriteNode(texture: AutumnArt.star), s = CGFloat.random(in: 5...11)
                n.size = CGSize(width: s, height: s); n.zPosition = 0.01; night.addChild(n)
                stars.append(Star(node: n, at: CGPoint(x: .random(in: 0...1), y: .random(in: 0.42...1)), phase: .random(in: 0...6.28)))
            }
            for i in 0..<7 { let n = SKSpriteNode(texture: AutumnArt.goose[0]); n.size = CGSize(width: 38, height: 28.5); n.zPosition = 0.03 + 0.001 * CGFloat(i); n.isHidden = true; night.addChild(n); geese.append(n) }
        }
        for s in stars {
            let at = CGPoint(x: s.at.x * size.width, y: s.at.y * visibleTop)
            s.node.position = at
            s.node.alpha = insideWindow(at) || hypot(at.x - m.x, at.y - m.y) < 100 ? 0 : moonShown * (0.6 + 0.4 * sin(nightClock * 1.7 + s.phase))
        }
        // A V of geese crosses in front of the moon.
        if nextFlock > 0 { nextFlock -= dt; if nextFlock <= 0 { flock = (-60, m.y + .random(in: -50...50)) } else { return } }
        flock.x += 62 * dt
        for (i, g) in geese.enumerated() {
            let row = CGFloat((i + 1) / 2), side: CGFloat = i % 2 == 0 ? 1 : -1, t = nightClock + row * 0.17
            let at = CGPoint(x: flock.x - row * 34, y: flock.y + side * row * 19 + sin(t * 1.6) * 4)
            g.position = at; g.texture = AutumnArt.goose[[0, 1, 2, 1][Int(t / 0.15) % 4]]; g.alpha = moonShown
            g.isHidden = at.x < -30 || at.x > size.width + 30 || insideWindow(at)
        }
        if flock.x > size.width + 160 { nextFlock = .random(in: 6...14) }
    }
}
