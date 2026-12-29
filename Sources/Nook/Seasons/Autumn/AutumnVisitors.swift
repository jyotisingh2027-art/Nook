import SpriteKit

/// Autumn visitors: a squirrel with an acorn, a fox and her cub, an owl, a mouse under a leaf umbrella,
/// and a child who jumps in the leaves.
final class AutumnVisitors: LedgeVisitors {
    private enum Who: Int { case squirrel, fox, owl, mouse, child }
    /// Leaves flying up where somebody lands: place and strength.
    var scatter: (CGPoint, CGFloat) -> Void = { _, _ in }

    /// How deep the leaves are at a place.
    var depth: (LedgeScene.Ledge, CGFloat) -> CGFloat = { _, _ in 0 }
    /// Everyone walks on top of the leaves, sinking in a little.
    override func footing(_ v: Visitor, on l: LedgeScene.Ledge) -> CGFloat { depth(l, v.x(on: l)) * 0.5 }

    init() {
        super.init([Kind(size: AutumnArt.squirrelSize, minWidth: 220, headroom: 84), Kind(size: AutumnArt.foxSize, minWidth: 280, headroom: 104),
                    Kind(size: AutumnArt.owlSize, minWidth: 180, headroom: 96), Kind(size: AutumnArt.mouseSize, minWidth: 200, headroom: 94),
                    Kind(size: AutumnArt.childSize, minWidth: 260, headroom: 144)], person: Who.child.rawValue, isOn: { Settings.shared.autumnVisitorsOn })
    }

    override func prepare(_ v: Visitor, on l: LedgeScene.Ledge) {
        v.look = Int.random(in: 0..<AutumnArt.outfits.count)
        if v.kind == Who.child.rawValue, let x = middlePatch(v, on: l) { v.stopAt = x }
        // The fox heads for the biggest pile.
        if v.kind == Who.fox.rawValue, let p = l.patches.filter({ !$0.node.isHidden }).max(by: { $0.level < $1.level }) {
            let x = p.node.position.x
            v.stopAt = min(l.width * 0.85, max(l.width * 0.15, v.dir > 0 ? x - l.minX : l.maxX - x))
        }
    }

    override func followers(of v: Visitor) -> [Visitor] {
        guard v.kind == Who.fox.rawValue else { return [] }
        let cub = Visitor(v.kind, v.key, v.dir)
        cub.delay = 72 / 50; cub.stopAt = v.stopAt; cub.anim = 0.1
        return [cub]
    }

    override func texture(_ v: Visitor) -> SKTexture {
        func frame(_ time: CGFloat, _ n: Int) -> Int { Int(v.anim / time) % n }
        switch Who(rawValue: v.kind)! {
        case .squirrel: return v.rest > 0 ? AutumnArt.squirrelEat[frame(0.22, 2)] : AutumnArt.squirrelRun[frame(0.09, 4)]
        case .fox: return v.hop > 0 ? AutumnArt.foxWalk[0] : AutumnArt.foxWalk[frame(v.young ? 0.09 : 0.13, 4)]
        case .owl: return v.hop > 0 ? AutumnArt.owlHop : v.count > 0 ? AutumnArt.owlLooks[frame(0.55, 6)] : AutumnArt.owlStand
        case .mouse: return AutumnArt.mouseWalk[frame(0.12, 4)]
        case .child:
            if v.rest > 0 { return AutumnArt.child(v.hop > 0 ? .jump : .pass, v.look) }
            return AutumnArt.child([.stepA, .pass, .stepB, .pass][frame(0.15, 4)], v.look)
        }
    }

    override func act(_ v: Visitor, _ dt: CGFloat, _ l: LedgeScene.Ledge) -> (lift: CGFloat, lean: CGFloat) {
        func spot() -> CGPoint { CGPoint(x: v.x(on: l), y: l.y + v.ground) }
        switch Who(rawValue: v.kind)! {
        case .squirrel:                                   // dashes, stops to nibble, dashes on
            if v.rest > 0 { v.rest -= dt; return (0, 0) }
            v.u += 105 * dt; v.stopAt -= 105 * dt
            if v.stopAt <= 0, v.count < 3 { v.count += 1; v.stopAt = .random(in: 120...260); v.rest = .random(in: 2...3.6) }
            return (abs(sin(v.anim * 17)) * 5, 0)
        case .fox:                                        // trots along and pounces once
            if v.hop > 0 {
                v.hop -= dt; v.u += 90 * dt
                let k = max(0, v.hop) / 0.6
                if v.hop <= 0 { scatter(spot(), v.young ? 0.4 : 0.8) }
                return (sin(k * .pi) * (v.young ? 22 : 34), v.dir * (k - 0.5) * 0.9)
            }
            v.u += 50 * dt
            if !v.didStop, v.u >= v.stopAt - 45 { v.didStop = true; v.hop = 0.6 }
            return (abs(sin(v.anim * 12)) * 1.4, 0)
        case .owl:                                        // a hop or two, then a good look round
            if v.hop > 0 { v.hop -= dt; v.u += 60 * dt; return (sin(max(0, v.hop) / 0.45 * .pi) * 15, 0) }
            v.rest -= dt
            if v.rest <= 0 { v.count = (v.count + 1) % 3 ; v.hop = 0.45; v.rest = v.count > 0 ? .random(in: 1.4...3.2) : 0.35 }
            return (0, 0)
        case .mouse:
            v.u += 30 * dt
            return (abs(sin(v.anim * 13)) * 1.3, sin(v.anim * 2) * 0.03)
        case .child:
            if v.rest > 0 {
                v.rest -= dt; v.hop -= dt
                var lift: CGFloat = 0
                if v.hop > 0 { lift = sin(v.hop / 0.5 * .pi) * 28 } else if v.hop + dt > 0 { scatter(spot(), 1) }
                if v.hop < -0.25, v.count < 5 { v.count += 1; v.hop = 0.5 }
                return (lift, 0)
            }
            v.u += 42 * dt
            if !v.didStop, v.u >= v.stopAt { v.didStop = true; v.rest = 4.4; v.hop = -0.1 }
            return (0, 0)
        }
    }
}
