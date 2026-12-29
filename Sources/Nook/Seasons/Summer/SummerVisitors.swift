import SpriteKit

/// Beach visitors: a waving crab, a turtle with her babies, a flamingo who rests on one leg,
/// a child enjoying an ice cream, and a runaway beach ball.
final class SummerVisitors: LedgeVisitors {
    private enum Who: Int { case crab, turtle, flamingo, child, ball }

    init() {
        super.init([Kind(size: SummerArt.crabSize, minWidth: 170, headroom: 62), Kind(size: SummerArt.turtleSize, minWidth: 280, headroom: 60),
                    Kind(size: SummerArt.flamingoSize, minWidth: 260, headroom: 138), Kind(size: SummerArt.childSize, minWidth: 260, headroom: 120),
                    Kind(size: SummerArt.ballSize, minWidth: 240, headroom: 100)], person: Who.child.rawValue, isOn: { Settings.shared.beachVisitorsOn })
    }

    override func prepare(_ v: Visitor, on l: LedgeScene.Ledge) {
        v.look = Int.random(in: 0..<SummerArt.beachwear.count)
        if v.kind == Who.child.rawValue { v.stopAt = l.width * .random(in: 0.42...0.58) }
    }

    /// Everyone walks over the dunes.
    override func footing(_ v: Visitor, on l: LedgeScene.Ledge) -> CGFloat {
        let x = v.x(on: l)
        return l.patches.filter { !$0.node.isHidden }.map { p in
            let k = (x - p.node.position.x) / (p.node.size.width / 2)
            return max(0, 1 - k * k) * p.node.size.height * 0.5
        }.max() ?? 0
    }

    override func followers(of v: Visitor) -> [Visitor] {
        guard v.kind == Who.turtle.rawValue else { return [] }
        return (1...2).map { i in
            let t = Visitor(v.kind, v.key, v.dir)
            t.delay = (30 + CGFloat(i) * 38) / 20; t.anim = CGFloat(i) * 0.2
            return t
        }
    }

    override func texture(_ v: Visitor) -> SKTexture {
        func frame(_ time: CGFloat, _ n: Int) -> Int { Int(v.anim / time) % n }
        switch Who(rawValue: v.kind)! {
        case .crab: return v.rest > 0 ? SummerArt.crabWave[frame(0.28, 2)] : SummerArt.crabWalk[frame(0.1, 2)]
        case .turtle: return SummerArt.turtleWalk[frame(v.young ? 0.17 : 0.26, 4)]
        case .flamingo: return v.rest > 0 ? SummerArt.flamingoRest : SummerArt.flamingoWalk[frame(0.2, 4)]
        case .child: return v.rest > 0 ? SummerArt.child(step: 0, licking: frame(0.45, 2) == 0, v.look) : SummerArt.child(step: [1, 0, -1, 0][frame(0.15, 4)], licking: false, v.look)
        case .ball: return SummerArt.ball[Int(v.u / (36 * 1.35 * .pi) * 8) % 8]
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
        case .crab: return stroll(62, stop: 2.6) ? (0, sin(v.anim * 11) * 0.05) : (abs(sin(v.anim * 16)) * 1.6, 0)
        case .turtle: v.u += 20 * dt; return (0, sin(v.anim * 3) * 0.015)
        case .flamingo: return stroll(34, stop: 6) ? (0, sin(v.anim * 1.4) * 0.02) : (0, 0)
        case .child: _ = stroll(40, stop: 4); return (0, 0)
        case .ball:                                       // each bounce is a little lower, then it rolls away
            v.u += 88 * dt
            return (abs(sin(v.anim * 3.4)) * 40 * max(0, 1 - v.u / l.width * 1.3), 0)
        }
    }
}
