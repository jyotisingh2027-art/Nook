import AppKit
import SpriteKit

struct MonsoonSeason: Season {
    let id = "monsoon"
    let displayName = "Monsoon"
    func makeScene(screenFrame: CGRect, visibleTop: CGFloat) -> SeasonScene {
        MonsoonScene(screenFrame: screenFrame, visibleTop: visibleTop)
    }
}

/// The rainy season on one screen: slanting rain that splashes on windows and the Dock, puddles that
/// slowly fill, water trickling off window corners, lightning, a rainbow whenever you like, and rainy-day visitors.
/// Like the snow, rain falls on the desktop only, never across your open windows.
final class MonsoonScene: LedgeScene {
    private struct Drop { let node: SKSpriteNode; var pos: CGPoint; let depth, speed, length: CGFloat; let canLand: Bool }
    private struct Trickle { let node: SKSpriteNode; let key: SurfaceKey; let left: Bool; var fallen: CGFloat; var pause: CGFloat; let speed: CGFloat }

    private var drops: [Drop] = []
    private var trickles: [Trickle] = []
    private let back = SKNode(), rain = SKNode()
    private let mist = WinterFog()
    private let visitors = MonsoonVisitors()
    private let rainbow = SKSpriteNode(texture: MonsoonArt.rainbow)
    private var nextTrickle = 2.0, nextLightning = Double.random(in: 3...6)

    private var pools: [SurfaceKey: Pool] = [:]
    /// The water is drawn by Pool; patches only keep track of where the rain has gathered.
    override var patchTexture: SKTexture { LedgeScene.clear }
    override var patchSpacing: CGFloat { 130 }
    override var bitTexture: SKTexture { MonsoonArt.bead }
    override func bitLanded(_ l: Ledge, x: CGFloat) { hit(l, x: x, depth: 0.5) }
    override func shaken(_ key: SurfaceKey, velocity: CGVector) { visitors.shaken(key, velocity: velocity) }
    override func windowsMoved() { if rainbowOn { updateRainbow() } }

    override init(screenFrame: CGRect, visibleTop: CGFloat) {
        super.init(screenFrame: screenFrame, visibleTop: visibleTop)
        rainbow.anchorPoint = .zero; rainbow.alpha = 0; rainbow.zPosition = 0.4
        addChild(rainbow)                                // not with the weather: it shows while the rain is paused too
        back.zPosition = 0.5
        mist.layer.zPosition = 1
        mist.isCovered = { [unowned self] p in self.insideWindow(p) }
        settled.zPosition = 10
        weatherNodes = [back, mist.layer, settled, visitors.layer, rain]
        weatherNodes.forEach(addChild)
        visitors.ledges = { [unowned self] in self.ledges }
        visitors.water = { [unowned self] l, x in self.pools[l.key]?.depth(at: x - l.minX) ?? 0 }
        visitors.splash = { [unowned self] p, strength in self.bigSplash(at: p, strength: strength) }
    }
    required init?(coder aDecoder: NSCoder) { fatalError("not used") }

    // MARK: - Rain

    private func makeDrop() -> Drop {
        let depth = CGFloat.random(in: 0.2...1)
        let node = SKSpriteNode(texture: MonsoonArt.streak)
        let length = 15 + depth * 32
        node.size = CGSize(width: 1.5 + depth * 1.8, height: length)
        node.alpha = 0.3 + depth * 0.55
        node.zPosition = depth > 0.6 ? 20 : 5
        rain.addChild(node)
        return Drop(node: node, pos: CGPoint(x: .random(in: -100...(size.width + 100)), y: .random(in: 0...size.height)), depth: depth,
                    speed: (430 + depth * 520) * .random(in: 0.9...1.1), length: length, canLand: depth > 0.45)
    }

    private func adjustDropCount() {
        var n = size.width * size.height / 1_000_000 * CGFloat(rainAmount.density)
        if energySaving { n *= 0.5 }
        let target = max(6, min(1500, Int(n)))
        if drops.isEmpty { drops = (0..<target).map { _ in makeDrop() } }
        for _ in 0..<min(10, max(0, target - drops.count)) { var d = makeDrop(); d.pos.y = size.height + .random(in: 10...300); drops.append(d) }
        for _ in 0..<min(10, max(0, drops.count - target)) { drops.removeLast().node.removeFromParent() }
    }

    override func weatherStep(_ dt: CGFloat) {
        adjustDropCount()

        // The slant changes slowly with the wind; heavier rain leans more.
        let wind = CGFloat(sin(clock * 0.06) * 0.1 + sin(clock * 0.19 + 1) * 0.05) - 0.17 * CGFloat(rainAmount.speed)
        let turn = atan(wind), fast = CGFloat(rainAmount.speed)
        for i in drops.indices {
            var d = drops[i]
            let y0 = d.pos.y - d.length / 2
            let fall = d.speed * fast * dt
            d.pos.y -= fall; d.pos.x += wind * fall
            let tipX = d.pos.x + sin(turn) * d.length / 2
            if d.canLand, let l = landing(x: tipX, from: y0, to: y0 - fall) {
                hit(l, x: tipX, depth: d.depth); restart(&d)
            } else if d.pos.y < -20 { restart(&d) }
            d.node.position = d.pos
            d.node.zRotation = turn
            let hide = insideWindow(d.pos)
            if d.node.isHidden != hide { d.node.isHidden = hide }
            drops[i] = d
        }

        mist.level = fogLevel
        mist.step(dt: dt, size: size, wind: wind * 60, clock: clock)
        for l in order { for p in l.patches { p.level = min(1, p.level + dt * 0.004 * CGFloat(rainAmount.speed)) } }
        stepPools(dt)
        updateTrickles(dt)
        visitors.step(dt: dt, visibleTop: visibleTop)
        if clock >= nextLightning {
            nextLightning = clock + .random(in: rainAmount == .heavy ? 5...12 : rainAmount == .medium ? 10...22 : 20...40)
            if thunderOn { lightning() }
        }
    }

    private func restart(_ d: inout Drop) {
        d.pos = CGPoint(x: .random(in: -100...(size.width + 100)), y: size.height + .random(in: 10...120))
    }

    private func hit(_ l: Ledge, x: CGFloat, depth: CGFloat) {
        (l.patch(at: x) ?? l.patches.randomElement()).map { $0.level = min(1, $0.level + 0.004) }
        let water = pools[l.key]?.depth(at: x - l.minX) ?? 0
        if water > 3, Double.random(in: 0...1) < 0.35 { ripple(at: CGPoint(x: x, y: l.y + water - 1), width: 8 + depth * 10) }
        guard effects < 90 else { return }
        let s = SKSpriteNode(texture: MonsoonArt.splash[0])
        s.anchorPoint = CGPoint(x: 0.5, y: 0.1); s.zPosition = 9.5
        let k = 0.55 + depth * 0.45
        s.size = CGSize(width: 24 * k, height: 14.4 * k)
        s.position = CGPoint(x: x, y: l.y + max(0, water - 2))
        play(s, in: settled, [(0, 1), (0.14, 1), (0.24, 0.5)], frames: MonsoonArt.splash)
    }

    private func ripple(at p: CGPoint, width: CGFloat) {
        let r = SKSpriteNode(texture: MonsoonArt.ripple)
        r.size = CGSize(width: 4, height: 1.4); r.position = p; r.zPosition = 9.4
        play(r, in: settled, [(0, 0.9), (0.55, 0)], grow: width * 1.6)
    }

    // MARK: - Standing water

    private func stepPools(_ dt: CGFloat) {
        for (key, p) in pools where ledges[key] == nil { p.node.removeFromParent(); pools[key] = nil }
        for l in order where l.width > 40 {
            let p = pools[l.key] ?? Pool()
            if p.node.parent == nil { p.node.zPosition = 9; settled.addChild(p.node); pools[l.key] = p }
            let want = l.patches.reduce(0) { $0 + $1.level } / CGFloat(max(1, l.patches.count))
            p.level += (want - p.level) * min(1, dt * 2.5)
            p.place(at: CGPoint(x: l.minX, y: l.y - 0.5), width: l.width, deepest: l.isWindow ? max(6, min(17, visibleTop - l.y - 4)) : 32, blocked: l.blocked.map { ($0.lowerBound - l.minX)...($0.upperBound - l.minX) })
        }
    }

    // MARK: - Trickles

    /// Water gathers at a window's top corner, runs down its side in fits and starts, and drips off the bottom.
    private func updateTrickles(_ dt: CGFloat) {
        if clock >= nextTrickle {
            nextTrickle = clock + .random(in: 0.5...1.6) / rainAmount.speed
            let windows = order.filter { $0.isWindow && $0.y - $0.bottom > 60 }
            if trickles.count < 14, let l = windows.randomElement() {
                let left = Bool.random(), x = left ? l.minX - 2 : l.maxX + 2
                if x > 4, x < size.width - 4, !l.isBlocked(left ? l.minX + 1 : l.maxX - 1) {
                    let n = SKSpriteNode(texture: MonsoonArt.bead), s = CGFloat.random(in: 4...6.5)
                    n.size = CGSize(width: s, height: s * 1.5); n.zPosition = 7; n.alpha = 0
                    n.run(.fadeIn(withDuration: 0.4)); settled.addChild(n)
                    trickles.append(Trickle(node: n, key: l.key, left: left, fallen: 0, pause: 0.5, speed: .random(in: 70...150)))
                }
            }
        }
        var i = 0
        while i < trickles.count {
            var t = trickles[i]
            guard let l = ledges[t.key] else { t.node.removeFromParent(); trickles.remove(at: i); continue }
            if t.pause > 0 { t.pause -= dt } else {
                t.fallen += t.speed * dt
                if Double.random(in: 0...1) < Double(dt) * 1.4 { t.pause = .random(in: 0.15...0.7) }
            }
            let p = CGPoint(x: t.left ? l.minX - 2 : l.maxX + 2, y: l.y - t.fallen)
            if p.y <= l.bottom || p.y < 0 {
                t.node.removeFromParent(); trickles.remove(at: i)
                fling(from: p, .zero, size: t.node.size.width, visibleFor: 0)
                continue
            }
            t.node.position = p
            t.node.isHidden = insideWindow(p)
            trickles[i] = t
            i += 1
        }
    }

    private func bigSplash(at p: CGPoint, strength: CGFloat) {
        for _ in 0..<Int(6 + 14 * strength) {
            fling(from: CGPoint(x: p.x + .random(in: -8...8), y: p.y + 2), CGVector(dx: .random(in: -170...170) * strength, dy: .random(in: 90...290) * (0.5 + strength / 2)), size: .random(in: 3...6))
        }
        ripple(at: CGPoint(x: p.x, y: p.y + 3), width: 20 + 24 * strength)
    }

    // MARK: - Sky

    /// Switching lightning on answers with a strike straight away.
    override var thunderOn: Bool { didSet { if thunderOn, !oldValue, weatherVisible { nextLightning = clock + 0.4 } } }

    /// One soft flash and a fainter echo: gentle on the eyes, and never for people who've asked macOS for less motion.
    func lightning() {
        guard !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion else { return }
        let flash = SKSpriteNode(color: NSColor(red: 0.86, green: 0.87, blue: 1, alpha: 1), size: size)
        flash.anchorPoint = .zero
        play(flash, in: back, [(0, 0), (0.1, 0.32), (0.55, 0.06), (0.8, 0.06), (0.95, 0.16), (2.0, 0)])
        // The bolt looks for open desktop; if windows fill the screen it flickers over them for a moment.
        let h = size.height * .random(in: 0.4...0.6)
        for attempt in 0..<12 {
            let x = CGFloat.random(in: 120...max(121, size.width - 120)), top = visibleTop
            let clear = stride(from: CGFloat(0), through: h, by: 30).allSatisfy { dy in [-50, 0, 50].allSatisfy { !insideWindow(CGPoint(x: x + $0, y: top - dy)) } }
            guard clear || attempt == 11 else { continue }
            let bolt = SKSpriteNode(texture: MonsoonArt.bolt(height: h))
            bolt.size = CGSize(width: 220, height: h)
            bolt.anchorPoint = CGPoint(x: 0.5, y: 1); bolt.position = CGPoint(x: x, y: top); bolt.zPosition = 0.1
            play(bolt, in: back, [(0, 0), (0.06, 1), (0.35, 0.95), (1.1, 0)])
            return
        }
    }

    // MARK: - Rainbow

    /// The rainbow has nothing to do with the rain: it stays until it's switched off, even while the rain is paused.
    /// Like the rain, it's behind your open windows.
    override var rainbowOn: Bool {
        didSet {
            guard rainbowOn != oldValue else { return }
            updateRainbow()
            let to: CGFloat = rainbowOn ? 0.62 : 0
            rainbow.removeAllActions()
            if view?.window == nil { rainbow.alpha = to } else { rainbow.run(.fadeAlpha(to: to, duration: rainbowOn ? 2.5 : 1.2)) }
        }
    }

    private func updateRainbow() {
        let w = min(size.width * 0.94, (visibleTop - 40) * 1200 / 620)
        rainbow.size = CGSize(width: w, height: w * 620 / 1200)
        rainbow.position = CGPoint(x: (size.width - w) / 2, y: 20)
        keepBehindWindows(rainbow)
    }
}
