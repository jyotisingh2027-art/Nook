import AppKit
import SpriteKit

struct SpringSeason: Season {
    let id = "spring"
    let displayName = "Spring"
    func makeScene(screenFrame: CGRect, visibleTop: CGFloat) -> SeasonScene { SpringScene(screenFrame: screenFrame, visibleTop: visibleTop) }
}

/// Spring on one screen: petals drifting down, grass and flowers that grow on windows and the Dock, butterflies
/// that settle on them, blossoming branches in the top corners, visitors, and hot-air balloons whenever you like.
/// Everything stays behind your open windows.
final class SpringScene: LedgeScene {
    private struct Petal { let node: SKSpriteNode; var pos: CGPoint; let size, speed, phase, spin: CGFloat }
    private final class Butterfly {
        let node: SKSpriteNode, size: CGFloat, phase = CGFloat.random(in: 0...6.28), speed = CGFloat.random(in: 60...95)
        var pos = CGPoint.zero, goal = CGPoint.zero, vel = CGVector.zero, rest: CGFloat = 0, turn: CGFloat = 0
        weak var flower: Flower?
        init(_ t: SKTexture) { node = SKSpriteNode(texture: t); size = .random(in: 0.55...0.85) }
    }
    private final class Flower: SKSpriteNode {
        var full = CGSize.zero, spot: CGFloat = 0, late: CGFloat = 0, grown: CGFloat = 0
    }
    private struct Balloon { let node: SKSpriteNode; var x: CGFloat; let height, speed, phase: CGFloat }

    private let air = SKNode(), wings = SKNode(), sky = SKNode(), boughs = SpringArt.branches.map { SKSpriteNode(texture: $0) }
    private let visitors = SpringVisitors()
    private var petals: [Petal] = [], butterflies: [Butterfly] = [], balloons: [Balloon] = []
    private var skyClock: CGFloat = 0, balloonsShown: CGFloat = 0, boughsShown: CGFloat = 0

    override var patchTexture: SKTexture { SpringArt.grass }
    override var bitTexture: SKTexture { SpringArt.petals[0] }
    override var patchSpacing: CGFloat { 150 }
    override var patchWidth: ClosedRange<CGFloat> { 90...170 }
    override var patchHeight: (low: CGFloat, high: CGFloat) { (6, 17) }
    override func shaken(_ key: SurfaceKey, velocity: CGVector) { visitors.shaken(key, velocity: velocity) }
    override func bitLanded(_ l: Ledge, x: CGFloat) { settle(on: l, x: x, size: 9) }

    override init(screenFrame: CGRect, visibleTop: CGFloat) {
        super.init(screenFrame: screenFrame, visibleTop: visibleTop)
        sky.zPosition = 0.1; air.zPosition = 5; settled.zPosition = 10; wings.zPosition = 19
        for (i, b) in boughs.enumerated() { b.zPosition = 0.5 + 0.1 * CGFloat(i); b.alpha = 0 }
        addChild(sky)                                    // not with the weather: balloons fly while spring is paused too
        weatherNodes = boughs + [air, settled, visitors.layer, wings]
        weatherNodes.forEach(addChild)
        visitors.ledges = { [unowned self] in self.ledges }
    }
    required init?(coder aDecoder: NSCoder) { fatalError("not used") }

    override func weatherStep(_ dt: CGFloat) {
        movePetals(dt)
        moveBoughs(dt)
        for l in order { for p in l.patches { p.level = min(1, p.level + dt * 0.012) } }        // everything grows
        visitors.step(dt: dt, visibleTop: visibleTop)
        moveButterflies(dt)
    }

    // MARK: - Petals

    private func movePetals(_ dt: CGFloat) {
        let want = Int(size.width * size.height / 1_000_000 * CGFloat(petalLevel) * (energySaving ? 35 : 75))
        while petals.count < want {
            let n = SKSpriteNode(texture: SpringArt.petals.randomElement()!), s = CGFloat.random(in: 9...17)
            n.size = CGSize(width: s, height: s * 0.88); air.addChild(n)
            petals.append(Petal(node: n, pos: CGPoint(x: .random(in: 0...size.width), y: .random(in: 0...size.height)), size: s, speed: 24 + s * 2.4, phase: .random(in: 0...6.28), spin: .random(in: -1.4...1.4)))
        }
        while petals.count > want { petals.removeLast().node.removeFromParent() }
        let t = CGFloat(clock), breeze = 16 + sin(t * 0.13) * 14
        for i in petals.indices {
            var p = petals[i]
            let y0 = p.pos.y, swing = sin(t * 1.5 + p.phase)
            p.pos.y -= p.speed * (0.75 + 0.35 * abs(swing)) * dt
            p.pos.x += (breeze + swing * 34) * dt
            let l = landing(x: p.pos.x, from: y0, to: p.pos.y)
            if let l { settle(on: l, x: p.pos.x, size: p.size) }
            if l != nil || p.pos.y < -20 { p.pos = CGPoint(x: .random(in: -120...size.width), y: size.height + .random(in: 5...60)) }
            if p.pos.x > size.width + 30 { p.pos.x = -25 }
            p.node.position = p.pos
            p.node.zRotation = p.phase + t * p.spin
            p.node.yScale = 0.35 + 0.65 * abs(cos(t * 1.9 + p.phase))              // tumbling
            let hide = insideWindow(p.pos)
            if p.node.isHidden != hide { p.node.isHidden = hide }
            petals[i] = p
        }
    }

    /// A petal lies where it lands for a while, and feeds the flowers there a little.
    private func settle(on l: Ledge, x: CGFloat, size s: CGFloat) {
        if let p = l.patch(at: x) { p.level = min(1, p.level + 0.01) }
        guard effects < 80 else { return }
        let n = SKSpriteNode(texture: SpringArt.petals.randomElement()!)
        n.size = CGSize(width: s, height: s * 0.5); n.position = CGPoint(x: x, y: l.y + s * 0.2); n.zPosition = 6; n.zRotation = .random(in: -0.3...0.3)
        play(n, in: settled, [(0, 1), (5, 1), (7, 0)])
    }

    // MARK: - Branches

    private func moveBoughs(_ dt: CGFloat) {
        boughsShown += ((branchesOn ? 1 : 0) - boughsShown) * min(1, dt * 1.6)
        let on = boughsShown > 0.01, t = CGFloat(clock)
        for (i, b) in boughs.enumerated() {
            if b.isHidden == on { b.isHidden = !on }
            guard on else { continue }
            let k: CGFloat = i == 0 ? 1 : 0.78, s = SpringArt.branchSize, w = s.width * k, h = s.height * k
            b.size = CGSize(width: w, height: h); b.anchorPoint = CGPoint(x: 0, y: 1); b.alpha = boughsShown
            // It reaches a little past the corner, so swaying never shows its cut end.
            b.position = CGPoint(x: (i == 0 ? -8 : size.width - w + 8) + sin(t * 0.8 + CGFloat(i)) * 3.5, y: visibleTop + 8 + sin(t * 1.1 + CGFloat(i) * 2) * 2.5)
            keepBehindWindows(b)
        }
    }

    // MARK: - Flowers

    override func decorate(_ p: Patch, on l: Ledge) {
        let headroom = l.isWindow ? visibleTop - l.y : 200
        if p.node.children.isEmpty {
            for (i, spot) in [CGFloat(-0.27), 0.02, 0.28].enumerated() {
                let b = SpringArt.blooms.randomElement()!, f = Flower(texture: b.texture)
                let k = CGFloat.random(in: 0.85...1.15)
                f.full = CGSize(width: b.size.width * k, height: b.size.height * k); f.spot = spot + .random(in: -0.05...0.05); f.late = [0.28, 0.14, 0.4][i]
                f.anchorPoint = CGPoint(x: 0.5, y: 0); f.zPosition = -0.5 - 0.1 * CGFloat(i); f.size = .zero
                p.node.addChild(f)
            }
        }
        for case let f as Flower in p.node.children {
            let goal = headroom < 50 ? 0 : max(0, min(1, (p.level - f.late) / 0.45))
            f.grown += (goal - f.grown) * 0.05
            f.size = CGSize(width: f.full.width * f.grown, height: f.full.height * f.grown)
            f.position = CGPoint(x: f.spot * p.node.size.width, y: p.node.size.height * 0.2)
            f.zRotation = sin(CGFloat(clock) * 1.3 + p.node.position.x * 0.02 + f.spot) * 0.07
        }
    }

    // MARK: - Butterflies

    private func openSpot() -> CGPoint? {
        (0..<8).lazy.map { [self] _ in CGPoint(x: .random(in: 20...(size.width - 20)), y: .random(in: 0.1...0.85) * size.height) }.first { [self] in !insideWindow($0) }
    }
    private func top(of f: Flower) -> CGPoint? {
        guard let patch = f.parent, patch.parent != nil, !patch.isHidden, f.grown > 0.8 else { return nil }
        return CGPoint(x: patch.position.x + f.position.x - sin(f.zRotation) * f.size.height, y: patch.position.y + f.position.y + f.size.height - 3)
    }

    /// Chooses somewhere to fly: often a flower nobody is sitting on, otherwise a stretch of open desktop.
    private func choose(_ b: Butterfly) {
        b.flower = nil
        if Double.random(in: 0...1) < 0.6 {
            let taken = butterflies.compactMap(\.flower)
            let free = order.flatMap(\.patches).flatMap { $0.node.children.compactMap { $0 as? Flower } }.filter { f in top(of: f) != nil && !taken.contains { $0 === f } }
            b.flower = free.randomElement()
        }
        b.goal = b.flower.flatMap(top) ?? openSpot() ?? CGPoint(x: .random(in: 0...size.width), y: size.height * 0.5)
    }

    private func moveButterflies(_ dt: CGFloat) {
        let want = Int((CGFloat(butterflyLevel) * 11 * min(2, max(1, size.width / 1500))).rounded())
        while butterflies.count < want {
            let b = Butterfly(SpringArt.butterflies[butterflies.count % SpringArt.butterflies.count])
            b.pos = openSpot() ?? CGPoint(x: -20, y: size.height * 0.5); b.node.alpha = 0; b.node.zPosition = 0.01 * CGFloat(butterflies.count)
            wings.addChild(b.node); butterflies.append(b); choose(b)
        }
        while butterflies.count > want { butterflies.removeLast().node.removeFromParent() }
        let t = CGFloat(clock)
        for b in butterflies {
            var fold: CGFloat
            if b.rest > 0 {                               // sitting on a flower, slowly opening and closing its wings
                b.rest -= dt
                fold = 0.55 + 0.45 * cos(t * 2.4 + b.phase)
                if let at = b.flower.flatMap(top) { b.pos = at } else { b.rest = 0 }
                if b.rest <= 0 { b.rest = 0; b.flower = nil; b.goal = openSpot() ?? CGPoint(x: b.pos.x, y: b.pos.y + 160) }
            } else {
                if let f = b.flower { if let at = top(of: f) { b.goal = at } else { choose(b) } }
                let dx = b.goal.x - b.pos.x, dy = b.goal.y - b.pos.y, d = max(1, hypot(dx, dy)), near = min(1, d / 70)
                let wantV = CGVector(dx: dx / d * b.speed * max(0.35, near), dy: dy / d * b.speed * max(0.35, near)), ease = min(1, dt * 2.6)
                b.vel.dx += (wantV.dx - b.vel.dx) * ease; b.vel.dy += (wantV.dy - b.vel.dy) * ease
                b.pos.x += (b.vel.dx + sin(t * 2.7 + b.phase) * 26 * near) * dt
                b.pos.y += (b.vel.dy + sin(t * 5.3 + b.phase) * 34 * near) * dt
                fold = 0.2 + 0.8 * abs(sin(t * 11 + b.phase))
                if d < 5 { if b.flower != nil { b.rest = .random(in: 3...7) } else { choose(b) } }
            }
            let lean = b.rest > 0 ? 0 : max(-0.7, min(0.7, -b.vel.dx / 90))
            b.turn += (lean - b.turn) * min(1, dt * 4)
            b.node.position = b.pos; b.node.zRotation = b.turn
            b.node.size = CGSize(width: SpringArt.butterflySize.width * b.size * fold, height: SpringArt.butterflySize.height * b.size)
            // Fades out of sight behind windows rather than blinking.
            b.node.alpha += ((insideWindow(CGPoint(x: b.pos.x, y: b.pos.y - 3)) ? 0 : 1) - b.node.alpha) * min(1, dt * 9)
        }
    }

    // MARK: - Hot-air balloons

    /// The balloons carry on even while the rest of spring is paused.
    override func alwaysStep(_ dt: CGFloat) {
        balloonsShown += ((balloonsOn ? 1 : 0) - balloonsShown) * min(1, dt * 1.3)
        let hide = balloonsShown < 0.01
        if sky.isHidden != hide { sky.isHidden = hide }
        guard !hide else { return }
        skyClock += dt
        if balloons.isEmpty {
            let n = max(4, min(8, Int(size.width / 290)))
            for i in 0..<n {
                let s = SKSpriteNode(texture: SpringArt.balloons[i % SpringArt.balloons.count]), k = [1.25, 0.7, 0.95, 0.6, 1.1][i % 5]
                s.size = CGSize(width: SpringArt.balloonSize.width * k, height: SpringArt.balloonSize.height * k); s.zPosition = 0.04 * k
                sky.addChild(s)
                balloons.append(Balloon(node: s, x: (CGFloat(i) + 0.5) / CGFloat(n) * size.width, height: [0.66, 0.8, 0.46, 0.6, 0.76][i % 5], speed: 5 + 7 * k, phase: CGFloat(i) * 1.9))
            }
        }
        for i in balloons.indices {
            var b = balloons[i]
            b.x += b.speed * dt
            if b.x > size.width + 80 { b.x = -80 }
            b.node.position = CGPoint(x: b.x, y: b.height * visibleTop + sin(skyClock * 0.35 + b.phase) * 14)
            b.node.alpha = balloonsShown
            keepBehindWindows(b.node, also: dockLocal)
            balloons[i] = b
        }
    }
}
