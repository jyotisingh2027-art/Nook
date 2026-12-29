import SpriteKit

/// Spring visitors: a hen with her chicks, a hedgehog who curls up and rolls, a skipping lamb, a snail,
/// and a child with a watering can who makes the flowers grow.
final class SpringVisitors: LedgeVisitors {
    private enum Who: Int { case hen, hedgehog, lamb, snail, child }

    init() {
        super.init([Kind(size: SpringArt.henSize, minWidth: 280, headroom: 78), Kind(size: SpringArt.hedgehogSize, minWidth: 240, headroom: 62),
                    Kind(size: SpringArt.lambSize, minWidth: 240, headroom: 100), Kind(size: SpringArt.snailSize, minWidth: 160, headroom: 62),
                    Kind(size: SpringArt.childSize, minWidth: 280, headroom: 120)], isOn: { Settings.shared.springVisitorsOn })
    }

    /// How far in front of the child the water lands.
    private let reach: CGFloat = 40
    override func prepare(_ v: Visitor, on l: LedgeScene.Ledge) {
        v.look = Int.random(in: 0..<SpringArt.outfits.count)
        // The child heads for the flowers that most need water.
        if v.kind == Who.child.rawValue, let p = l.patches.filter({ !$0.node.isHidden }).min(by: { $0.level < $1.level }) {
            let x = p.node.position.x
            v.stopAt = min(l.width * 0.85, max(30, (v.dir > 0 ? x - l.minX : l.maxX - x) - reach))
        }
    }

    override func followers(of v: Visitor) -> [Visitor] {
        guard v.kind == Who.hen.rawValue else { return [] }
        return (1...3).map { i in
            let t = Visitor(v.kind, v.key, v.dir)
            t.delay = (24 + CGFloat(i) * 28) / 32; t.anim = CGFloat(i) * 0.13; t.stopAt = v.stopAt - 24 - CGFloat(i) * 28
            return t
        }
    }

    private let girth: CGFloat = 40 * 1.35 * .pi
    override func texture(_ v: Visitor) -> SKTexture {
        func frame(_ time: CGFloat, _ n: Int) -> Int { Int(v.anim / time) % n }
        switch Who(rawValue: v.kind)! {
        case .hen:
            if v.young { return SpringArt.chickWalk[v.rest > 0 ? 1 : frame(0.09, 4)] }
            return v.rest > 0 ? (frame(0.3, 2) == 0 ? SpringArt.henPeck : SpringArt.henWalk[1]) : SpringArt.henWalk[frame(0.15, 4)]
        case .hedgehog: return v.rest > 0 ? SpringArt.hedgehogBall[Int(v.u / girth * 8) % 8] : SpringArt.hedgehogWalk[frame(0.12, 4)]
        case .lamb: return v.hop > 0 ? SpringArt.lambWalk[0] : SpringArt.lambWalk[frame(0.13, 4)]
        case .snail: return SpringArt.snail[frame(0.6, 2)]
        case .child: return v.rest > 0 ? SpringArt.child(step: 0, pour: 1 + frame(0.12, 2), v.look) : SpringArt.child(step: [1, 0, -1, 0][frame(0.15, 4)], pour: 0, v.look)
        }
    }

    override func act(_ v: Visitor, _ dt: CGFloat, _ l: LedgeScene.Ledge) -> (lift: CGFloat, lean: CGFloat) {
        /// Walks, stops once for a while, then carries on. True while stopped.
        func stroll(_ speed: CGFloat, stop: CGFloat) -> Bool {
            if v.rest > 0 { v.rest -= dt; return true }
            v.u += speed * dt
            if !v.didStop, v.u >= v.stopAt { v.didStop = true; v.rest = stop }
            return false
        }
        switch Who(rawValue: v.kind)! {
        case .hen: return stroll(32, stop: 3) ? (v.young ? abs(sin(v.anim * 9)) * 3 : 0, 0) : (abs(sin(v.anim * (v.young ? 16 : 10))) * 1.2, 0)
        case .hedgehog:
            if stroll(36, stop: 2.2) { v.u += 85 * dt }       // rolls along instead of standing still
            return (0, 0)
        case .lamb:
            v.u += (v.hop > 0 ? 95 : 44) * dt
            if v.hop > 0 { v.hop -= dt } else { v.rest -= dt; if v.rest <= 0 { v.rest = .random(in: 0.7...2); v.hop = 0.5 } }
            let k = max(0, v.hop) / 0.5
            return (sin(k * .pi) * 24, v.dir * sin((k - 0.5) * .pi) * (v.hop > 0 ? 0.2 : 0))
        case .snail: v.u += 17 * dt; return (0, 0)
        case .child:
            if stroll(40, stop: 4), let p = l.patch(at: v.x(on: l) + v.dir * reach) { p.level = min(1, p.level + dt * 0.25) }
            return (0, 0)
        }
    }
}
