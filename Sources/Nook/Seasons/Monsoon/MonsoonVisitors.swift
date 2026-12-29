import SpriteKit

/// Rainy-day visitors along the Dock and the tops of windows: hopping frogs, a duck with her ducklings,
/// a child with an umbrella who can't resist a puddle, paper boats, and a dancing peacock.
final class MonsoonVisitors {
    let layer = SKNode()
    var ledges: () -> [SurfaceKey: MonsoonScene.Ledge] = { [:] }
    var splash: (CGPoint, CGFloat) -> Void = { _, _ in }

    enum Kind: CaseIterable { case frog, ducks, child, boat, peacock }

    private final class Visitor {
        let kind: Kind, key: SurfaceKey, dir: CGFloat, node = SKSpriteNode()
        var u: CGFloat = 0                               // how far along it has come
        var delay: CGFloat = 0, anim: CGFloat = 0, rest: CGFloat = 0, hop: CGFloat = 0
        var young = false, outfit = 0, didStop = false, leaving = false
        var stopAt: CGFloat = 0, jumps = 0
        var falling: CGVector?
        init(_ kind: Kind, _ key: SurfaceKey, _ dir: CGFloat) { self.kind = kind; self.key = key; self.dir = dir }
    }
    private var visitors: [Visitor] = []
    private var clock = 0.0, nextAt = Double.random(in: 3...6), lastKind: Kind?
    private var enabled = true, checkAt = 0.0, turn = -1
    private let demo = ProcessInfo.processInfo.environment["NOOK_VISITOR_DEMO"] != nil
    private let scale: CGFloat = 1.35

    func step(dt: CGFloat, visibleTop: CGFloat) {
        clock += Double(dt)
        if clock >= checkAt { checkAt = clock + 1; enabled = Settings.shared.rainVisitorsOn }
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

    private func spawn(_ all: [SurfaceKey: MonsoonScene.Ledge], _ visibleTop: CGFloat) -> Bool {
        let needs: [Kind: (CGFloat, CGFloat)] = [.frog: (160, 60), .ducks: (260, 75), .child: (260, 135), .boat: (260, 60), .peacock: (420, 160)]
        // Testing goes through them in turn; otherwise it's a surprise.
        turn += 1
        let kinds = demo ? (0..<5).map { Kind.allCases[($0 + turn) % 5] } : Kind.allCases.shuffled()
        for kind in kinds where kind != lastKind {
            let (width, room) = needs[kind]!
            let fits = all.values.filter { l in
                guard l.width >= width, !visitors.contains(where: { $0.key == l.key }) else { return false }
                if case .window = l.key { return l.blocked.isEmpty && l.y + room < visibleTop }
                return true
            }
            guard let l = fits.first(where: { $0.key == .dock && Bool.random() }) ?? fits.randomElement() else { continue }
            add(kind, l)
            lastKind = kind
            return true
        }
        return false
    }

    private func add(_ kind: Kind, _ l: MonsoonScene.Ledge) {
        let dir: CGFloat = Bool.random() ? 1 : -1
        let v = Visitor(kind, l.key, dir)
        v.outfit = Int.random(in: 0..<MonsoonArt.raincoats.count)
        // The child heads for a puddle; the peacock dances somewhere near the middle.
        v.stopAt = l.width * .random(in: 0.35...0.65)
        if kind == .child, let p = l.puddles.max(by: { $0.level < $1.level }), !p.node.isHidden {
            let x = p.node.position.x
            v.stopAt = min(l.width * 0.85, max(l.width * 0.15, dir > 0 ? x - l.minX : l.maxX - x))
        }
        show(v)
        guard kind == .ducks else { return }
        for i in 1...3 {
            let d = Visitor(.ducks, l.key, dir)
            d.young = true; d.delay = (28 + CGFloat(i) * 27) / 34; d.anim = CGFloat(i) * 0.1
            show(d)
        }
    }

    private func show(_ v: Visitor) {
        let s: CGSize
        switch v.kind {
        case .frog: s = MonsoonArt.frogSize
        case .ducks: s = CGSize(width: MonsoonArt.duckSize.width * (v.young ? 0.52 : 1), height: MonsoonArt.duckSize.height * (v.young ? 0.52 : 1))
        case .child: s = MonsoonArt.childSize
        case .boat: s = MonsoonArt.boatSize
        case .peacock: s = MonsoonArt.peacockSize
        }
        v.node.texture = texture(v)
        v.node.size = CGSize(width: s.width * scale, height: s.height * scale)
        v.node.anchorPoint = CGPoint(x: 0.5, y: 0.01)
        v.node.xScale = v.dir; v.node.zPosition = v.young ? 17.5 : 18; v.node.alpha = 0
        layer.addChild(v.node); visitors.append(v)
    }

    private func texture(_ v: Visitor) -> SKTexture {
        switch v.kind {
        case .frog: return v.hop > 0 ? MonsoonArt.frogLeap : (sin(v.anim * 7) > 0.35 ? MonsoonArt.frogCroak : MonsoonArt.frogSit)
        case .ducks: return (v.young ? MonsoonArt.ducklingWalk : MonsoonArt.duckWalk)[Int(v.anim / (v.young ? 0.1 : 0.15)) % 4]
        case .child:
            if v.rest > 0 { return MonsoonArt.child(v.hop > 0 ? .jump : .pass, v.outfit) }
            return MonsoonArt.child([.stepA, .pass, .stepB, .pass][Int(v.anim / 0.15) % 4], v.outfit)
        case .boat: return MonsoonArt.boat
        case .peacock:
            guard v.rest > 0 else { return MonsoonArt.peacockWalk[Int(v.anim / 0.2) % 4] }
            let edge = min(v.rest, 7 - v.rest)           // opens at the start, folds at the end
            return edge < 0.2 ? MonsoonArt.peacockOpening[0] : edge < 0.4 ? MonsoonArt.peacockOpening[1] : MonsoonArt.peacockOpening[2]
        }
    }

    /// Returns false once the visitor has gone.
    private func move(_ v: Visitor, _ dt: CGFloat, _ ledge: MonsoonScene.Ledge?) -> Bool {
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
        var lift: CGFloat = 0
        v.node.zRotation = 0
        func spot() -> CGPoint { CGPoint(x: v.dir > 0 ? l.minX + v.u : l.maxX - v.u, y: l.y) }

        switch v.kind {
        case .frog:
            if v.hop > 0 {
                v.hop -= dt; v.u += 130 * dt
                lift = sin(max(0, v.hop) / 0.42 * .pi) * 26
                if v.hop <= 0 { v.rest = .random(in: 0.5...2.2); splash(spot(), l.puddle(at: spot().x) != nil ? 0.45 : 0.1) }
            } else { v.rest -= dt; if v.rest <= 0 { v.hop = 0.42 } }
        case .ducks:
            v.u += 34 * dt
            lift = abs(sin(v.anim * (v.young ? 15 : 10))) * 1.2
        case .child:
            if v.rest > 0 {                              // splash! three jumps in the puddle
                v.rest -= dt; v.hop -= dt
                if v.hop > 0 { lift = sin(v.hop / 0.45 * .pi) * 20 }
                else if v.hop <= 0, v.hop + dt > 0 { splash(spot(), 1) }
                if v.hop < -0.3, v.jumps < 3 { v.jumps += 1; v.hop = 0.45 }
            } else {
                v.u += 42 * dt
                if !v.didStop, v.u >= v.stopAt { v.didStop = true; v.rest = 2.9; v.hop = -0.1 }
            }
        case .boat:
            v.u += (30 + 8 * sin(v.anim * 0.9)) * dt
            lift = 1 + sin(v.anim * 2.2) * 1.6
            v.node.zRotation = sin(v.anim * 1.7) * 0.06
        case .peacock:
            if v.rest > 0 { v.rest -= dt; v.node.zRotation = sin(v.anim * 3) * 0.035 }      // a gentle sway
            else { v.u += 30 * dt; if !v.didStop, v.u >= v.stopAt { v.didStop = true; v.rest = 7 } }
        }

        v.node.texture = texture(v)
        v.node.position = CGPoint(x: spot().x, y: l.y + lift - 1)
        let left = l.width - v.u, a = min(1, v.u / 24 + (v.kind == .frog ? v.anim / 0.6 : 0), max(0, left / 28))
        v.node.alpha = v.leaving ? v.node.alpha - dt * 1.5 : a
        return left > 2 && !(v.leaving && v.node.alpha <= 0.01)
    }
}
