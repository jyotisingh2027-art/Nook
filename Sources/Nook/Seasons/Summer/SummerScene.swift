import AppKit
import SpriteKit

struct SummerSeason: Season {
    let id = "summer"
    let displayName = "Summer"
    func makeScene(screenFrame: CGRect, visibleTop: CGFloat) -> SeasonScene { SummerScene(screenFrame: screenFrame, visibleTop: visibleTop) }
}

/// Summer on one screen: a shimmering sun, sea along the bottom with a sailing boat and leaping dolphins,
/// drifting bubbles, sand that gathers on windows and the Dock, beach visitors, and an evening sky with
/// fireflies whenever you like. Everything but the faint warm light stays behind your open windows.
final class SummerScene: LedgeScene {
    private struct Bubble { let node: SKSpriteNode; var pos: CGPoint; let r, speed, phase: CGFloat; var life: CGFloat; var wait: CGFloat }
    private struct Firefly { let node: SKSpriteNode; let home: CGPoint; let a, b, phase: CGFloat }
    private struct Wave { let node: SKSpriteNode; let period, speed, phase, drop: CGFloat; var x: CGFloat = 0 }

    private let sky = SKNode(), sea = SKNode(), air = SKNode(), evening = SKNode()
    private let sun = SKSpriteNode(texture: SummerArt.sun), rays = SummerArt.rays.map { SKSpriteNode(texture: $0) }
    private let beams = SKSpriteNode(texture: SummerArt.beams)
    private let dusk = SKSpriteNode(texture: SummerArt.sunsetSky), lowSun = SKSpriteNode(texture: SummerArt.settingSun)
    private let boat = SKSpriteNode(texture: SummerArt.boat), dolphin = SKSpriteNode(texture: SummerArt.dolphin)
    private let visitors = SummerVisitors()
    private var waves: [Wave] = [], bubbles: [Bubble] = [], fireflies: [Firefly] = []
    private var builtFor: CGSize = .zero
    private var sunShown: CGFloat = 0, duskShown: CGFloat = 0, seaShown: CGFloat = 0, eveningClock: CGFloat = 0
    private var leap: (x: CGFloat, dir: CGFloat, t: CGFloat)?
    private var nextLeap = Double.random(in: 6...10)

    override var patchTexture: SKTexture { SummerArt.sand }
    override var bitTexture: SKTexture { SummerArt.grain }
    override var patchSpacing: CGFloat { 185 }
    override var patchWidth: ClosedRange<CGFloat> { 120...230 }
    override var patchHeight: (low: CGFloat, high: CGFloat) { (3.5, 13) }
    override func bitLanded(_ l: Ledge, x: CGFloat) { if let p = l.patch(at: x) { p.level = min(1, p.level + 0.012) } }
    override func shaken(_ key: SurfaceKey, velocity: CGVector) { visitors.shaken(key, velocity: velocity) }

    override init(screenFrame: CGRect, visibleTop: CGFloat) {
        super.init(screenFrame: screenFrame, visibleTop: visibleTop)
        evening.zPosition = 0.1; sky.zPosition = 0.3; sea.zPosition = 0.5; air.zPosition = 5; settled.zPosition = 10
        dusk.anchorPoint = .zero; dusk.alpha = 0; lowSun.zPosition = 0.05; lowSun.alpha = 0
        evening.addChild(dusk); evening.addChild(lowSun); evening.isHidden = true
        beams.anchorPoint = .zero; beams.zPosition = 0.15; beams.alpha = 0
        for (i, r) in rays.enumerated() { r.zPosition = 0.02 * CGFloat(i + 1); r.alpha = 0; sky.addChild(r) }
        sun.alpha = 0; sky.addChild(sun); sky.addChild(beams)
        boat.size = SummerArt.boatSize; boat.zPosition = 0.1; boat.anchorPoint = CGPoint(x: 0.5, y: 0.12); boat.position.x = -60
        dolphin.size = CGSize(width: SummerArt.dolphinSize.width * 1.15, height: SummerArt.dolphinSize.height * 1.15); dolphin.zPosition = 0.2; dolphin.isHidden = true
        sea.addChild(boat); sea.addChild(dolphin); sea.alpha = 0
        addChild(evening)                                // not with the weather: it shows while summer is paused too
        weatherNodes = [sky, sea, air, settled, visitors.layer]
        weatherNodes.forEach(addChild)
        visitors.ledges = { [unowned self] in self.ledges }
    }
    required init?(coder aDecoder: NSCoder) { fatalError("not used") }

    // MARK: - Every frame

    /// The sunset and its fireflies carry on even while the rest of summer is paused.
    override func alwaysStep(_ dt: CGFloat) {
        duskShown += ((sunsetOn ? 1 : 0) - duskShown) * min(1, dt * 1.3)
        let hide = duskShown < 0.01
        if evening.isHidden != hide { evening.isHidden = hide }
        guard !hide else { return }
        eveningClock += dt
        dusk.size = size; dusk.alpha = duskShown; keepBehindWindows(dusk, also: dockLocal)
        lowSun.size = CGSize(width: 460, height: 460); lowSun.alpha = duskShown
        lowSun.position = CGPoint(x: size.width * 0.72, y: seaTop + 42); keepBehindWindows(lowSun, also: dockLocal)
        if fireflies.isEmpty {
            for _ in 0..<Int(max(16, min(44, size.width * size.height / 48_000))) {
                let n = SKSpriteNode(texture: SummerArt.firefly), s = CGFloat.random(in: 16...30)
                n.size = CGSize(width: s, height: s); n.zPosition = 0.07; evening.addChild(n)
                fireflies.append(Firefly(node: n, home: CGPoint(x: .random(in: 0...1), y: .random(in: 0.14...0.8)), a: .random(in: 0.16...0.4), b: .random(in: 0.2...0.5), phase: .random(in: 0...6.28)))
            }
        }
        for f in fireflies {
            let t = eveningClock
            let at = CGPoint(x: f.home.x * size.width + sin(t * f.a + f.phase) * 70 + sin(t * f.b * 2.3) * 16, y: f.home.y * size.height + cos(t * f.b + f.phase) * 44)
            f.node.position = at
            f.node.alpha = insideWindow(at) ? 0 : duskShown * pow(max(0, sin(t * (0.9 + f.a) + f.phase * 3)), 1.5)
        }
    }

    override func weatherStep(_ dt: CGFloat) {
        shine(dt)
        moveSea(dt)
        moveBubbles(dt)
        for l in order { for p in l.patches { p.level = min(1, p.level + dt * 0.007) } }         // sand gathers on its own
        visitors.step(dt: dt, visibleTop: visibleTop)
    }

    // MARK: - Sun

    private func shine(_ dt: CGFloat) {
        // At sunset the high sun gives way to the low one.
        sunShown += (CGFloat(sunLevel) * (1 - duskShown) - sunShown) * min(1, dt * 1.5)
        let on = sunShown > 0.01
        if sky.isHidden == on { sky.isHidden = !on }
        guard on else { return }
        let t = CGFloat(clock), glow = min(1, 0.45 + sunShown * 0.6) * min(1, sunShown * 6), at = CGPoint(x: max(130, size.width * 0.12), y: visibleTop - 112)
        let s = 320 + 80 * sunShown
        for n in [sun] + rays { n.size = CGSize(width: s, height: s); n.position = at; keepBehindWindows(n) }
        sun.alpha = min(1, sunShown * 5)
        rays[0].alpha = glow * (0.55 + 0.45 * sin(t * 1.1)); rays[1].alpha = glow * (0.55 - 0.45 * sin(t * 1.1))
        beams.size = size; beams.alpha = sunShown * (0.2 + 0.03 * sin(t * 0.5))
    }

    // MARK: - Sea

    /// The sea comes a little above the Dock, so visitors on the Dock stroll along the shore.
    private var seaTop: CGFloat { max(64, (dockLocal?.maxY ?? 0) + 22) }

    private func buildSea() {
        waves.forEach { $0.node.removeFromParent() }
        builtFor = size
        let looks: [(period: CGFloat, rise: CGFloat, speed: CGFloat, drop: CGFloat, top: UInt32, bottom: UInt32, alpha: CGFloat)] =
            [(260, 7, 14, 0, 0x7FD6E8, 0x3FA9CF, 0.72), (320, 8, -20, 15, 0x4FC0DC, 0x2A8FBE, 0.74), (380, 9, 28, 31, 0x33A7CC, 0x1B6FA3, 0.8)]
        waves = looks.enumerated().map { i, l in
            let w = size.width + l.period, h: CGFloat = 170
            let n = SKSpriteNode(texture: SummerArt.wave(width: w, height: h, period: l.period, rise: l.rise, top: l.top, bottom: l.bottom, alpha: l.alpha))
            n.size = CGSize(width: w, height: h); n.anchorPoint = CGPoint(x: 0, y: 1); n.zPosition = [0.05, 0.15, 0.25][i]
            sea.addChild(n)
            return Wave(node: n, period: l.period, speed: l.speed, phase: CGFloat(i) * 1.7, drop: l.drop)
        }
    }

    private func moveSea(_ dt: CGFloat) {
        seaShown += ((wavesOn ? 1 : 0) - seaShown) * min(1, dt * 1.6)
        let on = seaShown > 0.01
        if sea.isHidden == on { sea.isHidden = !on }
        guard on else { leap = nil; return }
        if builtFor != size { buildSea() }
        sea.alpha = seaShown
        let t = CGFloat(clock), top = seaTop
        for i in waves.indices {
            var w = waves[i]
            w.x = (w.x + w.speed * dt).truncatingRemainder(dividingBy: w.period)
            if w.x > 0 { w.x -= w.period }
            w.node.position = CGPoint(x: w.x, y: top - w.drop + sin(t * 0.7 + w.phase) * 3.5)
            keepBehindWindows(w.node, also: dockLocal)
            waves[i] = w
        }
        boat.position = CGPoint(x: boat.position.x + 13 * dt, y: top - 14 + sin(t * 1.3) * 3)
        if boat.position.x > size.width + 60 { boat.position.x = -.random(in: 60...500) }
        keepBehindWindows(boat, also: dockLocal)
        moveDolphin(dt, top: top)
    }

    /// Every so often a dolphin leaps where there's open water to see it.
    private func moveDolphin(_ dt: CGFloat, top: CGFloat) {
        let span: CGFloat = 190, time: CGFloat = 1.7
        if leap == nil, clock >= nextLeap {
            nextLeap = clock + 4
            for _ in 0..<14 {
                let dir: CGFloat = Bool.random() ? 1 : -1, x = CGFloat.random(in: 70...max(71, size.width - 70 - span)) + (dir > 0 ? 0 : span)
                let clear = [CGFloat(0), 0.25, 0.5, 0.75, 1].allSatisfy { k in !insideWindow(CGPoint(x: x + dir * span * k, y: top + sin(k * .pi) * 80)) }
                guard clear else { continue }
                leap = (x, dir, 0); nextLeap = clock + .random(in: 14...30)
                splash(at: CGPoint(x: x, y: top - 8))
                break
            }
        }
        guard var l = leap else { if !dolphin.isHidden { dolphin.isHidden = true }; return }
        l.t += dt / time
        let up = sin(l.t * .pi) * 116 - 32, slope = cos(l.t * .pi) * 116 * .pi / span
        dolphin.position = CGPoint(x: l.x + l.dir * span * l.t, y: top + up)
        dolphin.xScale = l.dir; dolphin.zRotation = l.dir * atan(slope) * 0.8
        dolphin.isHidden = insideWindow(dolphin.position) || dockLocal?.contains(dolphin.position) == true
        dolphin.alpha = min(1, l.t * 8, (1 - l.t) * 8)
        if l.t >= 1 { splash(at: CGPoint(x: dolphin.position.x, y: top - 8)); leap = nil } else { leap = l }
    }

    /// For the preview: brings the next leap forward.
    func leapSoon() { nextLeap = 0 }

    private func splash(at p: CGPoint) {
        for (dx, s) in [(CGFloat(-12), CGFloat(50)), (12, 62)] {
            let n = SKSpriteNode(texture: MonsoonArt.splash[0])
            n.anchorPoint = CGPoint(x: 0.5, y: 0.1); n.size = CGSize(width: s, height: s * 0.75); n.position = CGPoint(x: p.x + dx, y: p.y); n.zPosition = 0.3
            play(n, in: sea, [(0, 1), (0.2, 1), (0.45, 0)], frames: MonsoonArt.splash)
        }
    }

    // MARK: - Bubbles

    private func moveBubbles(_ dt: CGFloat) {
        let area = size.width * size.height / 1_000_000, want = Int(area * CGFloat(bubbleLevel) * (energySaving ? 20 : 38))
        while bubbles.count < want {
            let r = 6 + pow(CGFloat.random(in: 0...1), 2) * 20, n = SKSpriteNode(texture: SummerArt.bubble)
            n.size = CGSize(width: r * 2, height: r * 2); n.isHidden = true; air.addChild(n)
            bubbles.append(Bubble(node: n, pos: .zero, r: r, speed: .random(in: 22...40) + (26 - r) * 0.7, phase: .random(in: 0...6.28), life: 0, wait: .random(in: 0...3)))
        }
        while bubbles.count > want { bubbles.removeLast().node.removeFromParent() }
        let t = CGFloat(clock)
        for i in bubbles.indices {
            var b = bubbles[i]
            if b.wait > 0 {
                b.wait -= dt
                if b.wait <= 0 {                          // starts somewhere open, mostly low down
                    let y = pow(CGFloat.random(in: 0...1), 1.6) * size.height * 0.6 + 20, p = CGPoint(x: .random(in: 10...(size.width - 10)), y: y)
                    if insideWindow(p) || dockLocal?.contains(p) == true { b.wait = 0.4 } else { b.pos = p; b.life = .random(in: 9...24); b.node.alpha = 0; b.node.isHidden = false }
                }
                bubbles[i] = b; continue
            }
            b.life -= dt
            b.pos.y += b.speed * dt; b.pos.x += (sin(t * 0.9 + b.phase) * 13 + 5) * dt
            b.node.position = b.pos; b.node.alpha = min(0.95, b.node.alpha + dt * 1.4)
            b.node.zRotation = sin(t * 0.7 + b.phase) * 0.25
            // Pops when its time is up, or when it bumps into a window.
            if b.life <= 0 || b.pos.y > visibleTop - b.r || [-b.r, 0, b.r].contains(where: { insideWindow(CGPoint(x: b.pos.x + $0, y: b.pos.y + b.r * 0.7)) }) {
                let n = SKSpriteNode(texture: SummerArt.pop[0]); n.size = CGSize(width: b.r * 2.5, height: b.r * 2.5); n.position = b.pos
                play(n, in: air, [(0, 1), (0.12, 1), (0.25, 0)], frames: SummerArt.pop)
                b.node.isHidden = true; b.wait = .random(in: 0.3...2.5)
            }
            bubbles[i] = b
        }
    }

    // MARK: - Sand

    /// Once there's enough sand, something turns up on it: shells and starfish, or a castle where there's room.
    override func decorate(_ p: Patch, on l: Ledge) {
        if p.node.children.isEmpty {
            let index = l.patches.firstIndex { $0 === p } ?? 0
            let roomy = !l.isWindow || (l.width > 420 && l.y + 90 < visibleTop)
            let list = roomy && index % 3 != 0 ? SummerArt.castles : SummerArt.finds
            let o = list[(index + Int((l.patches.first?.fullWidth ?? 0))) % list.count], n = SKSpriteNode(texture: o.texture)
            n.size = o.size; n.anchorPoint = CGPoint(x: 0.5, y: 0); n.zPosition = -0.5; n.alpha = 0
            p.node.addChild(n)
        }
        guard let n = p.node.children.first else { return }
        n.position = CGPoint(x: 0, y: p.node.size.height * 0.45)
        n.alpha = max(0, min(1, (p.level - 0.3) * 6))
    }
}
