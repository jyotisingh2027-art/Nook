import AppKit
import SpriteKit

/// What Monsoon and Summer share (and the next seasons can too): the ledges on windows and the Dock, patches
/// that slowly build up on them (puddles, sand), bits that fly off when windows move, short effects, and
/// pictures that stay behind open windows.
class LedgeScene: SeasonScene {

    /// Somewhere things can land and visitors can walk.
    final class Ledge {
        let key: SurfaceKey
        var minX: CGFloat = 0, maxX: CGFloat = 0, y: CGFloat = 0
        var bottom: CGFloat = 0                          // the window's lower edge
        var blocked: [ClosedRange<CGFloat>] = []         // parts behind a window in front
        var patches: [Patch] = []
        init(_ key: SurfaceKey) { self.key = key }
        var width: CGFloat { maxX - minX }
        var isWindow: Bool { if case .window = key { return true }; return false }
        func isBlocked(_ x: CGFloat) -> Bool { blocked.contains { $0.contains(x) } }
        func patch(at x: CGFloat) -> Patch? { patches.first { abs($0.node.position.x - x) < $0.node.size.width * 0.45 && !$0.node.isHidden } }
    }
    /// A puddle or a little mound of sand.
    final class Patch {
        let node: SKSpriteNode, place: CGFloat, fullWidth: CGFloat      // place: 0…1 along the ledge
        var level: CGFloat
        init(texture: SKTexture, place: CGFloat, width: CGFloat, level: CGFloat) { node = SKSpriteNode(texture: texture); self.place = place; fullWidth = width; self.level = level }
    }
    private struct Bit { let node: SKSpriteNode; var pos: CGPoint; var vel: CGVector; var visibleFor: CGFloat }
    /// Little moments that play on the scene's own clock: splashes, ripples, flashes, popping bubbles.
    private struct Effect { let node: SKSpriteNode; var age: CGFloat; let fade: [(CGFloat, CGFloat)]; let frames: [SKTexture]; let grow: CGFloat }

    private(set) var ledges: [SurfaceKey: Ledge] = [:]
    private(set) var order: [Ledge] = []
    private(set) var windowRects: [CGRect] = []
    private(set) var dockLocal: CGRect?
    private var bits: [Bit] = []
    private(set) var effects = 0
    private var playing: [Effect] = []
    private var lastTime: TimeInterval = 0
    private(set) var clock = 0.0
    /// Where the pointer is on this screen and how fast it's moving (reading it needs no permission).
    private(set) var pointer: CGPoint?
    private(set) var pointerVelocity = CGVector.zero
    /// For previews: pretends the pointer is here.
    var pretendPointer: CGPoint?
    /// A see-through picture, for seasons that draw what has built up themselves.
    static let clear = VisitorArt.texture(2, 2) { _ in }
    /// Patches, flying bits and small effects live here.
    let settled = SKNode()
    /// Hidden while the weather is paused.
    var weatherNodes: [SKNode] = []

    // What each season supplies.
    var patchTexture: SKTexture { fatalError("supplied by the season") }
    var bitTexture: SKTexture { fatalError("supplied by the season") }
    /// Width of ledge for each patch, and how tall a patch gets.
    var patchSpacing: CGFloat { 190 }
    var patchWidth: ClosedRange<CGFloat> { 70...150 }
    var patchHeight: (low: CGFloat, high: CGFloat) { (2.5, 9.5) }
    /// How fast flying bits fall; light things like leaves float a little and turn.
    var bitGravity: CGFloat { 750 }
    /// Runs every frame, even while the weather is paused.
    func alwaysStep(_ dt: CGFloat) {}
    func weatherStep(_ dt: CGFloat) {}
    func bitLanded(_ l: Ledge, x: CGFloat) {}
    func shaken(_ key: SurfaceKey, velocity: CGVector) {}
    func windowsMoved() {}
    func decorate(_ p: Patch, on l: Ledge) {}
    /// Everything on this ledge is being flung off.
    func shedding(_ l: Ledge, velocity: CGVector) {}

    func insideWindow(_ p: CGPoint) -> Bool { windowRects.contains { $0.contains(p) } }

    override func weatherVisibilityChanged() { weatherNodes.forEach { $0.isHidden = !weatherVisible } }

    override func update(_ currentTime: TimeInterval) {
        let dt = CGFloat(lastTime == 0 ? 1.0 / 30 : min(0.1, max(0.001, currentTime - lastTime)))
        lastTime = currentTime
        alwaysStep(dt)
        guard weatherVisible else { return }
        clock += Double(dt)
        trackPointer(dt)
        weatherStep(dt)
        updatePatches()
        updateBits(dt)
        updateEffects(dt)
    }

    private func trackPointer(_ dt: CGFloat) {
        var at = pretendPointer
        if at == nil, view?.window != nil { let m = NSEvent.mouseLocation; at = CGPoint(x: m.x - screenFrame.minX, y: m.y - screenFrame.minY) }
        guard let p = at, p.x >= 0, p.y >= 0, p.x <= size.width, p.y <= size.height else { pointer = nil; pointerVelocity = .zero; return }
        if let old = pointer {
            let v = CGVector(dx: max(-1600, min(1600, (p.x - old.x) / dt)), dy: max(-1600, min(1600, (p.y - old.y) / dt)))
            pointerVelocity = CGVector(dx: pointerVelocity.dx * 0.4 + v.dx * 0.6, dy: pointerVelocity.dy * 0.4 + v.dy * 0.6)
        }
        pointer = p
    }

    func landing(x: CGFloat, from y0: CGFloat, to y1: CGFloat) -> Ledge? {
        order.first { x >= $0.minX && x <= $0.maxX && y0 >= $0.y && y1 < $0.y && !$0.isBlocked(x) }
    }

    // MARK: - Patches and flying bits

    private func updatePatches() {
        for l in order {
            let big: CGFloat = l.isWindow ? 0.85 : 1.35
            for p in l.patches {
                let w = min(l.width * 0.4, p.fullWidth) * (0.3 + 0.7 * p.level)
                p.node.size = CGSize(width: w, height: (patchHeight.low + (patchHeight.high - patchHeight.low) * p.level) * big)
                let x = min(l.maxX - w / 2 - 3, max(l.minX + w / 2 + 3, l.minX + p.place * l.width))
                p.node.position = CGPoint(x: x, y: l.y - 0.5)
                p.node.alpha = min(1, p.level * 6)
                let hide = p.level < 0.02 || l.isBlocked(x - w / 2) || l.isBlocked(x + w / 2)
                if p.node.isHidden != hide { p.node.isHidden = hide }
                decorate(p, on: l)
            }
        }
    }

    func fling(from p: CGPoint, _ v: CGVector, size s: CGFloat, visibleFor: CGFloat = 1.2) {
        guard bits.count < 260 else { return }
        let n = SKSpriteNode(texture: bitTexture)
        n.size = CGSize(width: s, height: s * 1.15); n.position = p; n.zPosition = 15
        if bitGravity < 500 { n.zRotation = .random(in: 0...6.28) }
        settled.addChild(n)
        bits.append(Bit(node: n, pos: p, vel: v, visibleFor: visibleFor))
    }

    private func updateBits(_ dt: CGFloat) {
        var i = 0
        while i < bits.count {
            var d = bits[i]
            let y0 = d.pos.y
            d.vel.dy -= bitGravity * dt; d.visibleFor -= dt
            d.pos.x += d.vel.dx * dt; d.pos.y += d.vel.dy * dt
            var gone = d.pos.y < -15
            if d.vel.dy < 0, let l = landing(x: d.pos.x, from: y0, to: d.pos.y) { bitLanded(l, x: d.pos.x); gone = true }
            if gone { d.node.removeFromParent(); bits.swapAt(i, bits.count - 1); bits.removeLast(); continue }
            d.node.position = d.pos
            d.node.isHidden = d.visibleFor <= 0 && insideWindow(d.pos)
            bits[i] = d
            i += 1
        }
    }

    private func shed(_ l: Ledge, velocity v: CGVector) {
        shedding(l, velocity: v)
        for p in l.patches where p.level > 0.03 && !p.node.isHidden {
            for _ in 0..<Int(4 + p.level * 14) {
                let at = CGPoint(x: p.node.position.x + .random(in: -0.5...0.5) * p.node.size.width, y: l.y + 3)
                fling(from: at, CGVector(dx: max(-900, min(900, v.dx * 0.6)) + .random(in: -70...70), dy: max(-500, min(700, v.dy * 0.6)) + .random(in: 40...190)), size: .random(in: 3...6.5))
            }
            p.level *= 0.15
        }
    }

    /// "Shake … Off": everything that has settled flies away.
    override func brushAllSnowOff() { order.forEach { shed($0, velocity: .zero) } }

    // MARK: - Effects

    /// Shows a sprite whose opacity follows `fade` (seconds, opacity), then removes it.
    func play(_ n: SKSpriteNode, in parent: SKNode, _ fade: [(CGFloat, CGFloat)], frames: [SKTexture] = [], grow: CGFloat = 0) {
        n.alpha = fade[0].1
        parent.addChild(n)
        playing.append(Effect(node: n, age: 0, fade: fade, frames: frames, grow: grow))
        effects = playing.count
    }

    private func updateEffects(_ dt: CGFloat) {
        playing = playing.compactMap { e in
            var e = e
            e.age += dt
            guard let next = e.fade.firstIndex(where: { $0.0 > e.age }), next > 0, e.node.parent != nil else { e.node.removeFromParent(); return nil }
            let a = e.fade[next - 1], b = e.fade[next]
            e.node.alpha = a.1 + (b.1 - a.1) * (e.age - a.0) / (b.0 - a.0)
            if !e.frames.isEmpty { e.node.texture = e.frames[min(e.frames.count - 1, Int(e.age / 0.08))] }
            if e.grow > 0 { let k = e.age / e.fade.last!.0; e.node.size = CGSize(width: 4 + e.grow * k, height: 1.4 + e.grow * 0.18 * k) }
            return e
        }
        effects = playing.count
    }

    // MARK: - Behind the windows

    private static let maskCount = 9
    /// Draws an unrotated sprite everywhere except inside the front windows (and `also`, such as the Dock).
    func keepBehindWindows(_ n: SKSpriteNode, also: CGRect? = nil) {
        let shader = n.shader ?? LedgeScene.maskShader()
        let f = CGRect(x: n.position.x - n.anchorPoint.x * n.size.width, y: n.position.y - n.anchorPoint.y * n.size.height, width: n.size.width, height: n.size.height)
        shader.uniformNamed("u_box")?.vectorFloat4Value = vector_float4(Float(f.minX), Float(f.minY), Float(f.width), Float(f.height))
        var holes = windowRects
        if let also { holes.insert(also, at: 0) }
        shader.uniformNamed("u_round")?.floatValue = also.map { Float(min($0.height, $0.width) * 0.27) } ?? 0      // the Dock has round corners
        for i in 0..<LedgeScene.maskCount {
            let r = i < holes.count ? holes[i] : CGRect(x: -9999, y: -9999, width: 0, height: 0)
            shader.uniformNamed("u_w\(i)")?.vectorFloat4Value = vector_float4(Float(r.minX), Float(r.minY), Float(r.maxX), Float(r.maxY))
        }
        if n.shader == nil { n.shader = shader }
    }
    private static func maskShader() -> SKShader {
        let dock = "vec2 h = (u_w0.zw - u_w0.xy) * 0.5;\nvec2 q = abs(p - u_w0.xy - h) - h + u_round;\nkeep *= smoothstep(-0.5, 0.5, length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0) - u_round);\n"
        let tests = dock + (1..<maskCount).map { "keep *= 1.0 - step(u_w\($0).x, p.x) * step(p.x, u_w\($0).z) * step(u_w\($0).y, p.y) * step(p.y, u_w\($0).w);" }.joined(separator: "\n")
        let shader = SKShader(source: "void main() {\nvec2 p = u_box.xy + v_tex_coord * u_box.zw;\nfloat keep = 1.0;\n\(tests)\ngl_FragColor = texture2D(u_texture, v_tex_coord) * v_color_mix.a * keep;\n}")
        shader.uniforms = [SKUniform(name: "u_box", vectorFloat4: .zero), SKUniform(name: "u_round", float: 0)] + (0..<maskCount).map { SKUniform(name: "u_w\($0)", vectorFloat4: .zero) }
        return shader
    }

    // MARK: - Windows

    override func windowsDidUpdate(_ windows: [TrackedWindow], events: [WindowEvent], dockRect: CGRect?) {
        for e in events where weatherVisible {
            switch e {
            case .moved(let id, let v):
                if hypot(v.dx, v.dy) > 120, let l = ledges[.window(id)] { shed(l, velocity: v) }
                shaken(.window(id), velocity: v)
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
        dockLocal = dockRect.map { toLocal($0) }.flatMap { $0.intersects(bounds) ? $0 : nil }
        if let dock = dockLocal {
            place(.dock, max(0, dock.minX), min(size.width, dock.maxX), dock.maxY, bottom: 0, blocked: [])
            inFront.append(dock)
        }
        for w in windows {
            let r = toLocal(w.frame)
            defer { inFront.append(r) }
            let minX = max(0, r.minX), maxX = min(size.width, r.maxX)
            guard r.maxY > 4, r.maxY <= visibleTop + 2, maxX - minX > 40, maxX - minX >= r.width * 0.35 else { continue }
            // Windows touching the menu bar have no room for anything on top.
            let y = min(r.maxY, visibleTop - 6)
            place(.window(w.id), minX, maxX, y, bottom: r.minY,
                  blocked: inFront.filter { $0.minX < maxX && $0.maxX > minX && $0.minY < y + 8 && $0.maxY > y - 1 }.map { $0.minX...$0.maxX })
        }
        if !live.contains(.dock) {
            place(.ground, 0, size.width, 0, bottom: 0, blocked: inFront.filter { $0.minY < 30 && $0.maxY > 0 }.map { $0.minX...$0.maxX })
        }
        for (key, l) in ledges where !live.contains(key) { l.patches.forEach { $0.node.removeFromParent() }; ledges[key] = nil }
        order = newOrder
        windowRects = (windows.map { $0.frame } + ownWindowFrames).map { toLocal($0) }.filter { $0.intersects(bounds) }
        windowsMoved()
    }

    private func makeLedge(_ key: SurfaceKey, width: CGFloat) -> Ledge {
        let l = Ledge(key), n = max(1, min(14, Int(width / patchSpacing)))
        for i in 0..<n {
            let p = Patch(texture: patchTexture, place: (CGFloat(i) + .random(in: 0.25...0.75)) / CGFloat(n), width: .random(in: patchWidth), level: .random(in: 0.35...0.6))
            p.node.anchorPoint = CGPoint(x: 0.5, y: 0); p.node.zPosition = 4
            settled.addChild(p.node); l.patches.append(p)
        }
        return l
    }
}

/// Branches reaching in from the two top corners, swaying gently behind the windows.
final class Boughs {
    let layer = SKNode()
    private let nodes: [SKSpriteNode]
    private var shown: CGFloat = 0

    init(_ textures: [SKTexture]) {
        nodes = textures.map { SKSpriteNode(texture: $0) }
        for (i, b) in nodes.enumerated() { b.zPosition = 0.01 * CGFloat(i); b.anchorPoint = CGPoint(x: 0, y: 1); layer.addChild(b) }
    }

    func step(_ dt: CGFloat, on: Bool, in scene: LedgeScene, clock t: CGFloat, sway: CGFloat = 1) {
        shown += ((on ? 1 : 0) - shown) * min(1, dt * 1.6)
        for (i, b) in nodes.enumerated() {
            let hide = shown < 0.01
            if b.isHidden != hide { b.isHidden = hide }
            guard !hide else { continue }
            let k: CGFloat = i == 0 ? 1 : 0.78, w = SpringArt.branchSize.width * k
            b.size = CGSize(width: w, height: SpringArt.branchSize.height * k); b.alpha = shown
            // It reaches a little past the corner, so swaying never shows its cut end.
            b.position = CGPoint(x: (i == 0 ? -8 : scene.size.width - w + 8) + sin(t * 0.8 + CGFloat(i)) * 3.5, y: scene.visibleTop + 8 + sin(t * 1.1 + CGFloat(i) * 2) * 2.5 * min(2.4, sway))
            scene.keepBehindWindows(b)
        }
    }
}

/// Visitors who walk along the ledges, one group at a time on each. A season supplies who they are and what they do.
class LedgeVisitors {
    struct Kind { let size: CGSize, minWidth: CGFloat, headroom: CGFloat }
    final class Visitor {
        let kind: Int, key: SurfaceKey, dir: CGFloat, node = SKSpriteNode()
        var u: CGFloat = 0                               // how far along it has come
        var delay: CGFloat = 0, anim: CGFloat = 0, rest: CGFloat = 0, hop: CGFloat = 0, stopAt: CGFloat = 0, ground: CGFloat = 0
        var young = false, didStop = false, leaving = false
        var look = 0, count = 0
        var falling: CGVector?
        init(_ kind: Int, _ key: SurfaceKey, _ dir: CGFloat) { self.kind = kind; self.key = key; self.dir = dir }
        func x(on l: LedgeScene.Ledge) -> CGFloat { dir > 0 ? l.minX + u : l.maxX - u }
    }
    let layer = SKNode()
    let kinds: [Kind]
    private let isOn: () -> Bool
    /// The season's person: always the first to come, and back every other visit, stopping near the middle of the Dock.
    private let person: Int
    private var sincePerson = 99
    var ledges: () -> [SurfaceKey: LedgeScene.Ledge] = { [:] }
    private var visitors: [Visitor] = []
    private var clock = 0.0, nextAt = Double.random(in: 3...6), lastKind = -1, turn = -1
    private var enabled = true, checkAt = 0.0
    /// For testing: `NOOK_VISITOR_DEMO=1` brings them quickly, each kind in turn.
    private let demo = ProcessInfo.processInfo.environment["NOOK_VISITOR_DEMO"] != nil
    private let scale: CGFloat = 1.35

    init(_ kinds: [Kind], person: Int, isOn: @escaping () -> Bool) { self.kinds = kinds; self.person = person; self.isOn = isOn }

    // What each season supplies.
    func prepare(_ v: Visitor, on l: LedgeScene.Ledge) {}
    func followers(of v: Visitor) -> [Visitor] { [] }
    func texture(_ v: Visitor) -> SKTexture { fatalError("supplied by the season") }
    /// Moves a visitor along; returns how high off the ledge it is and how far it leans.
    func act(_ v: Visitor, _ dt: CGFloat, _ l: LedgeScene.Ledge) -> (lift: CGFloat, lean: CGFloat) { (0, 0) }
    /// How high somebody stands on what has built up there (deep leaves, water that floats them).
    func footing(_ v: Visitor, on l: LedgeScene.Ledge) -> CGFloat { 0 }
    /// For the person: the patch nearest the middle of the ledge, as a distance along it.
    func middlePatch(_ v: Visitor, on l: LedgeScene.Ledge) -> CGFloat? {
        let mid = (l.minX + l.maxX) / 2
        guard let p = l.patches.filter({ !$0.node.isHidden }).min(by: { abs($0.node.position.x - mid) < abs($1.node.position.x - mid) }) else { return nil }
        let x = max(l.minX + l.width * 0.35, min(l.minX + l.width * 0.65, p.node.position.x))
        return v.dir > 0 ? x - l.minX : l.maxX - x
    }

    func step(dt: CGFloat, visibleTop: CGFloat) {
        clock += Double(dt)
        if clock >= checkAt { checkAt = clock + 1; enabled = isOn() }
        let all = ledges()
        if enabled, clock >= nextAt {
            let groups = visitors.filter { !$0.young }.count
            nextAt = clock + (groups < 2 && spawn(all, visibleTop) ? (demo ? 5 : .random(in: 10...24)) : 3)
        }
        visitors.removeAll { v in
            if !enabled { v.leaving = true }
            if move(v, dt, all[v.key]) { return false }
            v.node.removeFromParent()
            return true
        }
    }

    /// A window dragged quickly flings off whoever is on it.
    func shaken(_ key: SurfaceKey, velocity: CGVector) {
        guard hypot(velocity.dx, velocity.dy) > 500 else { return }
        for v in visitors where v.key == key && v.falling == nil { v.falling = CGVector(dx: max(-500, min(500, velocity.dx * 0.4)), dy: 160) }
    }

    private func spawn(_ all: [SurfaceKey: LedgeScene.Ledge], _ visibleTop: CGFloat) -> Bool {
        turn += 1
        let list = demo ? kinds.indices.map { ($0 + turn) % kinds.count } : Array(kinds.indices).shuffled()
        let due = sincePerson >= 2
        for k in (due ? [person] + list : list) where k != lastKind && (due || k != person || demo) {
            let need = kinds[k]
            let fits = all.values.filter { l in
                guard l.width >= need.minWidth, !visitors.contains(where: { $0.key == l.key }) else { return false }
                return !l.isWindow || (l.blocked.isEmpty && l.y + need.headroom < visibleTop)
            }
            guard let l = fits.first(where: { !$0.isWindow && (k == person || Bool.random()) }) ?? fits.randomElement() else { continue }
            let v = Visitor(k, l.key, Bool.random() ? 1 : -1)
            v.stopAt = l.width * .random(in: 0.35...0.65)
            prepare(v, on: l)
            show(v)
            followers(of: v).forEach { $0.young = true; show($0) }
            lastKind = k; sincePerson = k == person ? 1 : sincePerson + 1
            return true
        }
        return false
    }

    private func show(_ v: Visitor) {
        let s = kinds[v.kind].size, k = scale * (v.young ? 0.52 : 1)
        v.node.texture = texture(v)
        v.node.size = CGSize(width: s.width * k, height: s.height * k)
        v.node.anchorPoint = CGPoint(x: 0.5, y: 0.01)
        v.node.xScale = v.dir; v.node.zPosition = v.young ? 17.5 : 18; v.node.alpha = 0
        layer.addChild(v.node); visitors.append(v)
    }

    /// Returns false once the visitor has gone.
    private func move(_ v: Visitor, _ dt: CGFloat, _ ledge: LedgeScene.Ledge?) -> Bool {
        if ledge == nil, v.falling == nil { v.falling = CGVector(dx: v.dir * 40, dy: 90) }
        if var f = v.falling {
            f.dy -= 650 * dt; v.falling = f
            v.node.position.x += f.dx * dt; v.node.position.y += f.dy * dt
            v.node.zRotation -= v.dir * 3 * dt; v.node.alpha -= dt * 0.7
            return v.node.position.y > -90 && v.node.alpha > 0.02
        }
        guard let l = ledge else { return false }
        if v.delay > 0 { v.delay -= dt; return !v.leaving }
        v.anim += dt
        let pose = act(v, dt, l)
        v.node.zRotation = pose.lean
        v.node.texture = texture(v)
        v.ground += (footing(v, on: l) - v.ground) * (v.ground == 0 ? 1 : min(1, dt * 7))
        v.node.position = CGPoint(x: v.x(on: l), y: l.y + v.ground + pose.lift - 1)
        let left = l.width - v.u
        v.node.alpha = v.leaving ? v.node.alpha - dt * 1.5 : min(1, v.u / 24 + v.anim / 1.2, max(0, left / 28))
        return left > 2 && !(v.leaving && v.node.alpha <= 0.01)
    }
}
