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
final class MonsoonScene: SeasonScene {

    /// Somewhere rain can land and visitors can walk.
    final class Ledge {
        let key: SurfaceKey
        var minX: CGFloat = 0, maxX: CGFloat = 0, y: CGFloat = 0
        var bottom: CGFloat = 0                          // where water running down the side drops off
        var blocked: [ClosedRange<CGFloat>] = []         // parts behind a window in front
        var puddles: [Puddle] = []
        init(_ key: SurfaceKey) { self.key = key }
        var width: CGFloat { maxX - minX }
        func isBlocked(_ x: CGFloat) -> Bool { blocked.contains { $0.contains(x) } }
        func puddle(at x: CGFloat) -> Puddle? { puddles.first { abs($0.node.position.x - x) < $0.node.size.width * 0.45 && !$0.node.isHidden } }
    }
    final class Puddle {
        let node = SKSpriteNode(texture: MonsoonArt.puddle)
        let place: CGFloat, fullWidth: CGFloat           // place: 0…1 along the ledge
        var level: CGFloat
        init(place: CGFloat, width: CGFloat, level: CGFloat) { self.place = place; fullWidth = width; self.level = level }
    }
    private struct Drop { let node: SKSpriteNode; var pos: CGPoint; let depth, speed, length: CGFloat; let canLand: Bool }
    private struct Droplet { let node: SKSpriteNode; var pos: CGPoint; var vel: CGVector; var visibleFor: CGFloat }
    private struct Trickle { let node: SKSpriteNode; let key: SurfaceKey; let left: Bool; var fallen: CGFloat; var pause: CGFloat; let speed: CGFloat }

    private var drops: [Drop] = []
    private var droplets: [Droplet] = []
    private var trickles: [Trickle] = []
    private(set) var ledges: [SurfaceKey: Ledge] = [:]
    private var order: [Ledge] = []
    private var windowRects: [CGRect] = []
    /// Little moments that play on the scene's own clock: splashes, ripples, flashes.
    private struct Effect { let node: SKSpriteNode; var age: CGFloat; let fade: [(CGFloat, CGFloat)]; let splash: Bool; let grow: CGFloat }
    private var effects: [Effect] = []
    private let back = SKNode(), water = SKNode(), rain = SKNode()
    private let mist = WinterFog()
    private let visitors = MonsoonVisitors()
    private var lastTime: TimeInterval = 0, clock = 0.0
    private var nextTrickle = 2.0, nextLightning = Double.random(in: 3...6)
    private let rainbow = SKSpriteNode(texture: MonsoonArt.rainbow)

    override init(screenFrame: CGRect, visibleTop: CGFloat) {
        super.init(screenFrame: screenFrame, visibleTop: visibleTop)
        rainbow.anchorPoint = .zero; rainbow.alpha = 0; rainbow.zPosition = 0.4
        addChild(rainbow)                                // not with the weather: it shows while the rain is paused too
        back.zPosition = 0.5
        mist.layer.zPosition = 1
        mist.isCovered = { [unowned self] p in self.insideWindow(p) }
        water.zPosition = 10
        for n in [back, mist.layer, water, visitors.layer, rain] { addChild(n) }
        visitors.ledges = { [unowned self] in self.ledges }
        visitors.splash = { [unowned self] p, strength in self.bigSplash(at: p, strength: strength) }
    }
    required init?(coder aDecoder: NSCoder) { fatalError("not used") }

    private func insideWindow(_ p: CGPoint) -> Bool { windowRects.contains { $0.contains(p) } }

    override func weatherVisibilityChanged() {
        for n in [back, mist.layer, water, visitors.layer, rain] { n.isHidden = !weatherVisible }
    }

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

    override func update(_ currentTime: TimeInterval) {
        guard weatherVisible else { lastTime = 0; return }
        let dt = CGFloat(lastTime == 0 ? 1.0 / 30 : min(0.1, max(0.001, currentTime - lastTime)))
        lastTime = currentTime
        clock += Double(dt)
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
        updatePuddles(dt)
        updateDroplets(dt)
        updateTrickles(dt)
        updateEffects(dt)
        visitors.step(dt: dt, visibleTop: visibleTop)
        if clock >= nextLightning {
            nextLightning = clock + .random(in: rainAmount == .heavy ? 5...12 : rainAmount == .medium ? 10...22 : 20...40)
            if thunderOn { lightning() }
        }
    }

    private func restart(_ d: inout Drop) {
        d.pos = CGPoint(x: .random(in: -100...(size.width + 100)), y: size.height + .random(in: 10...120))
    }

    private func landing(x: CGFloat, from y0: CGFloat, to y1: CGFloat) -> Ledge? {
        order.first { x >= $0.minX && x <= $0.maxX && y0 >= $0.y && y1 < $0.y && !$0.isBlocked(x) }
    }

    private func hit(_ l: Ledge, x: CGFloat, depth: CGFloat) {
        if let p = l.puddle(at: x) {
            p.level = min(1, p.level + 0.02)
            if Double.random(in: 0...1) < 0.35 { ripple(at: CGPoint(x: x, y: l.y + p.node.size.height * 0.6), width: 8 + depth * 10) }
        } else {
            if let p = l.puddles.randomElement() { p.level = min(1, p.level + 0.002) }
        }
        guard effects.count < 90 else { return }
        let s = SKSpriteNode(texture: MonsoonArt.splash[0])
        s.anchorPoint = CGPoint(x: 0.5, y: 0.1); s.zPosition = 6
        let k = 0.55 + depth * 0.45
        s.size = CGSize(width: 24 * k, height: 14.4 * k)
        s.position = CGPoint(x: x, y: l.y)
        play(s, in: water, [(0, 1), (0.14, 1), (0.24, 0.5)], splash: true)
    }

    /// Shows a sprite whose opacity follows `fade` (seconds, opacity), then removes it.
    private func play(_ n: SKSpriteNode, in parent: SKNode, _ fade: [(CGFloat, CGFloat)], splash: Bool = false, grow: CGFloat = 0) {
        n.alpha = fade[0].1
        parent.addChild(n)
        effects.append(Effect(node: n, age: 0, fade: fade, splash: splash, grow: grow))
    }

    private func updateEffects(_ dt: CGFloat) {
        effects = effects.compactMap { e in
            var e = e
            e.age += dt
            guard let next = e.fade.firstIndex(where: { $0.0 > e.age }), next > 0, e.node.parent != nil else { e.node.removeFromParent(); return nil }
            let a = e.fade[next - 1], b = e.fade[next]
            e.node.alpha = a.1 + (b.1 - a.1) * (e.age - a.0) / (b.0 - a.0)
            if e.splash { e.node.texture = MonsoonArt.splash[min(2, Int(e.age / 0.08))] }
            if e.grow > 0 { let k = e.age / e.fade.last!.0; e.node.size = CGSize(width: 4 + e.grow * k, height: 1.4 + e.grow * 0.18 * k) }
            return e
        }
    }

    private func ripple(at p: CGPoint, width: CGFloat) {
        let r = SKSpriteNode(texture: MonsoonArt.ripple)
        r.size = CGSize(width: 4, height: 1.4); r.position = p; r.zPosition = 5
        play(r, in: water, [(0, 0.9), (0.55, 0)], grow: width * 1.6)
    }

    // MARK: - Puddles, trickles and flying drops

    private func updatePuddles(_ dt: CGFloat) {
        for l in order {
            let big: CGFloat = l.key == .dock || l.key == .ground ? 1.35 : 0.85
            for p in l.puddles {
                p.level = max(0, p.level - dt * 0.0015)
                let w = min(l.width * 0.4, p.fullWidth) * (0.3 + 0.7 * p.level)
                p.node.size = CGSize(width: w, height: (2.5 + 7 * p.level) * big)
                let x = min(l.maxX - w / 2 - 3, max(l.minX + w / 2 + 3, l.minX + p.place * l.width))
                p.node.position = CGPoint(x: x, y: l.y - 0.5)
                p.node.alpha = min(1, p.level * 6)
                let hide = p.level < 0.02 || l.isBlocked(x - w / 2) || l.isBlocked(x + w / 2)
                if p.node.isHidden != hide { p.node.isHidden = hide }
            }
        }
    }

    private func fling(from p: CGPoint, _ v: CGVector, size s: CGFloat, visibleFor: CGFloat = 1.2) {
        guard droplets.count < 260 else { return }
        let n = SKSpriteNode(texture: MonsoonArt.bead)
        n.size = CGSize(width: s, height: s * 1.15); n.position = p; n.zPosition = 15
        water.addChild(n)
        droplets.append(Droplet(node: n, pos: p, vel: v, visibleFor: visibleFor))
    }

    private func updateDroplets(_ dt: CGFloat) {
        var i = 0
        while i < droplets.count {
            var d = droplets[i]
            let y0 = d.pos.y
            d.vel.dy -= 750 * dt; d.visibleFor -= dt
            d.pos.x += d.vel.dx * dt; d.pos.y += d.vel.dy * dt
            var gone = d.pos.y < -15
            if d.vel.dy < 0, let l = landing(x: d.pos.x, from: y0, to: d.pos.y) { hit(l, x: d.pos.x, depth: 0.5); gone = true }
            if gone { d.node.removeFromParent(); droplets.swapAt(i, droplets.count - 1); droplets.removeLast(); continue }
            d.node.position = d.pos
            d.node.isHidden = d.visibleFor <= 0 && insideWindow(d.pos)
            droplets[i] = d
            i += 1
        }
    }

    /// Water gathers at a window's top corner, runs down its side in fits and starts, and drips off the bottom.
    private func updateTrickles(_ dt: CGFloat) {
        if clock >= nextTrickle {
            nextTrickle = clock + .random(in: 0.5...1.6) / rainAmount.speed
            let windows = order.filter { if case .window = $0.key { return $0.y - $0.bottom > 60 }; return false }
            if trickles.count < 14, let l = windows.randomElement() {
                let left = Bool.random(), x = left ? l.minX - 2 : l.maxX + 2
                if x > 4, x < size.width - 4, !l.isBlocked(left ? l.minX + 1 : l.maxX - 1) {
                    let n = SKSpriteNode(texture: MonsoonArt.bead), s = CGFloat.random(in: 4...6.5)
                    n.size = CGSize(width: s, height: s * 1.5); n.zPosition = 7; n.alpha = 0
                    n.run(.fadeIn(withDuration: 0.4)); water.addChild(n)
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

    private func shed(_ l: Ledge, velocity v: CGVector) {
        for p in l.puddles where p.level > 0.03 && !p.node.isHidden {
            for _ in 0..<Int(4 + p.level * 14) {
                let at = CGPoint(x: p.node.position.x + .random(in: -0.5...0.5) * p.node.size.width, y: l.y + 3)
                fling(from: at, CGVector(dx: max(-900, min(900, v.dx * 0.6)) + .random(in: -70...70), dy: max(-500, min(700, v.dy * 0.6)) + .random(in: 40...190)), size: .random(in: 3...6.5))
            }
            p.level *= 0.15
        }
    }

    /// "Shake Water Off": every puddle sprays away.
    override func brushAllSnowOff() { order.forEach { shed($0, velocity: .zero) } }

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
        let shader = rainbow.shader ?? MonsoonScene.rainbowShader()
        shader.uniformNamed("u_box")?.vectorFloat4Value = vector_float4(Float(rainbow.position.x), Float(rainbow.position.y), Float(rainbow.size.width), Float(rainbow.size.height))
        for i in 0..<8 {
            let r = i < windowRects.count ? windowRects[i] : CGRect(x: -999, y: -999, width: 0, height: 0)
            shader.uniformNamed("u_w\(i)")?.vectorFloat4Value = vector_float4(Float(r.minX), Float(r.minY), Float(r.maxX), Float(r.maxY))
        }
        if rainbow.shader == nil { rainbow.shader = shader }
    }

    /// Draws the rainbow everywhere except inside the front eight windows.
    private static func rainbowShader() -> SKShader {
        let tests = (0..<8).map { "keep *= 1.0 - step(u_w\($0).x, p.x) * step(p.x, u_w\($0).z) * step(u_w\($0).y, p.y) * step(p.y, u_w\($0).w);" }.joined(separator: "\n")
        let shader = SKShader(source: "void main() {\nvec2 p = u_box.xy + v_tex_coord * u_box.zw;\nfloat keep = 1.0;\n\(tests)\ngl_FragColor = texture2D(u_texture, v_tex_coord) * v_color_mix.a * keep;\n}")
        shader.uniforms = [SKUniform(name: "u_box", vectorFloat4: .zero)] + (0..<8).map { SKUniform(name: "u_w\($0)", vectorFloat4: .zero) }
        return shader
    }

    // MARK: - Windows

    override func windowsDidUpdate(_ windows: [TrackedWindow], events: [WindowEvent], dockRect: CGRect?) {
        for e in events where weatherVisible {
            switch e {
            case .moved(let id, let v):
                if hypot(v.dx, v.dy) > 120, let l = ledges[.window(id)] { shed(l, velocity: v) }
                visitors.shaken(.window(id), velocity: v)
            case .closed(let id): if let l = ledges[.window(id)] { shed(l, velocity: .zero) }
            case .resized, .hidden: break
            }
        }
        let bounds = CGRect(origin: .zero, size: size)
        var live = Set<SurfaceKey>(), inFront: [CGRect] = [], newOrder: [Ledge] = []
        func place(_ key: SurfaceKey, _ minX: CGFloat, _ maxX: CGFloat, _ y: CGFloat, bottom: CGFloat, blocked: [ClosedRange<CGFloat>]) {
            let l = ledges[key] ?? makeLedge(key, width: maxX - minX)
            (l.minX, l.maxX, l.y, l.bottom, l.blocked) = (minX, maxX, y, bottom, blocked)
            ledges[key] = l; live.insert(key); newOrder.append(l)
        }
        if let dock = dockRect.map({ toLocal($0) }), dock.intersects(bounds) {
            place(.dock, max(0, dock.minX), min(size.width, dock.maxX), dock.maxY, bottom: 0, blocked: [])
            inFront.append(dock)
        }
        for w in windows {
            let r = toLocal(w.frame)
            defer { inFront.append(r) }
            let minX = max(0, r.minX), maxX = min(size.width, r.maxX)
            guard r.maxY > 4, r.maxY <= visibleTop + 2, maxX - minX > 40, maxX - minX >= r.width * 0.35 else { continue }
            // Windows touching the menu bar have no room for water on top.
            let y = min(r.maxY, visibleTop - 6)
            place(.window(w.id), minX, maxX, y, bottom: r.minY,
                  blocked: inFront.filter { $0.minX < maxX && $0.maxX > minX && $0.minY < y + 8 && $0.maxY > y - 1 }.map { $0.minX...$0.maxX })
        }
        if !live.contains(.dock) {
            place(.ground, 0, size.width, 0, bottom: 0, blocked: inFront.filter { $0.minY < 30 && $0.maxY > 0 }.map { $0.minX...$0.maxX })
        }
        for (key, l) in ledges where !live.contains(key) { l.puddles.forEach { $0.node.removeFromParent() }; ledges[key] = nil }
        order = newOrder
        windowRects = (windows.map { $0.frame } + ownWindowFrames).map { toLocal($0) }.filter { $0.intersects(bounds) }
        if rainbowOn { updateRainbow() }
    }

    private func makeLedge(_ key: SurfaceKey, width: CGFloat) -> Ledge {
        let l = Ledge(key), n = max(1, min(8, Int(width / 190)))
        for i in 0..<n {
            let p = Puddle(place: (CGFloat(i) + .random(in: 0.25...0.75)) / CGFloat(n), width: .random(in: 70...150), level: .random(in: 0.15...0.4))
            p.node.anchorPoint = CGPoint(x: 0.5, y: 0); p.node.zPosition = 4
            water.addChild(p.node); l.puddles.append(p)
        }
        return l
    }
}
