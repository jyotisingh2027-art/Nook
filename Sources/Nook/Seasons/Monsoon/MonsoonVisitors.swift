import SpriteKit

/// Rainy-day visitors: hopping frogs, a duck with her ducklings, a child with an umbrella who can't
/// resist a puddle, paper boats, and a dancing peacock.
final class MonsoonVisitors: LedgeVisitors {
    private enum Who: Int { case frog, ducks, child, boat, peacock }
    var splash: (CGPoint, CGFloat) -> Void = { _, _ in }

    /// How deep the water is at a place.
    var water: (LedgeScene.Ledge, CGFloat) -> CGFloat = { _, _ in 0 }
    /// Boats and ducks float, frogs keep their heads up, and the others wade.
    override func footing(_ v: Visitor, on l: LedgeScene.Ledge) -> CGFloat {
        let deep = water(l, v.x(on: l))
        switch Who(rawValue: v.kind)! {
        case .boat: return max(0, deep - 6)
        case .ducks: return max(0, deep - (v.young ? 5 : 11))
        case .frog: return deep * 0.65
        case .child, .peacock: return 0
        }
    }

    init() {
        super.init([Kind(size: MonsoonArt.frogSize, minWidth: 160, headroom: 60), Kind(size: MonsoonArt.duckSize, minWidth: 260, headroom: 75),
                    Kind(size: MonsoonArt.childSize, minWidth: 260, headroom: 135), Kind(size: MonsoonArt.boatSize, minWidth: 260, headroom: 60),
                    Kind(size: MonsoonArt.peacockSize, minWidth: 420, headroom: 160)], person: Who.child.rawValue, isOn: { Settings.shared.rainVisitorsOn })
    }

    override func prepare(_ v: Visitor, on l: LedgeScene.Ledge) {
        v.look = Int.random(in: 0..<MonsoonArt.raincoats.count)
        if v.kind == Who.child.rawValue, let x = middlePatch(v, on: l) { v.stopAt = x }
    }

    override func followers(of v: Visitor) -> [Visitor] {
        guard v.kind == Who.ducks.rawValue else { return [] }
        return (1...3).map { i in
            let d = Visitor(v.kind, v.key, v.dir)
            d.young = true
            d.delay = (28 + CGFloat(i) * 27) / 34; d.anim = CGFloat(i) * 0.1
            return d
        }
    }

    override func texture(_ v: Visitor) -> SKTexture {
        switch Who(rawValue: v.kind)! {
        case .frog: return v.hop > 0 ? MonsoonArt.frogLeap : (sin(v.anim * 7) > 0.35 ? MonsoonArt.frogCroak : MonsoonArt.frogSit)
        case .ducks: return (v.young ? MonsoonArt.ducklingWalk : MonsoonArt.duckWalk)[Int(v.anim / (v.young ? 0.1 : 0.15)) % 4]
        case .child:
            if v.rest > 0 { return MonsoonArt.child(v.hop > 0 ? .jump : .pass, v.look) }
            return MonsoonArt.child([.stepA, .pass, .stepB, .pass][Int(v.anim / 0.15) % 4], v.look)
        case .boat: return MonsoonArt.boat
        case .peacock:
            guard v.rest > 0 else { return MonsoonArt.peacockWalk[Int(v.anim / 0.2) % 4] }
            let edge = min(v.rest, 7 - v.rest)           // opens at the start, folds at the end
            return edge < 0.2 ? MonsoonArt.peacockOpening[0] : edge < 0.4 ? MonsoonArt.peacockOpening[1] : MonsoonArt.peacockOpening[2]
        }
    }

    override func act(_ v: Visitor, _ dt: CGFloat, _ l: LedgeScene.Ledge) -> (lift: CGFloat, lean: CGFloat) {
        func spot() -> CGPoint { CGPoint(x: v.x(on: l), y: l.y + water(l, v.x(on: l))) }
        switch Who(rawValue: v.kind)! {
        case .frog:
            guard v.hop > 0 else { v.rest -= dt; if v.rest <= 0 { v.hop = 0.42 }; return (0, 0) }
            v.hop -= dt; v.u += 130 * dt
            if v.hop <= 0 { v.rest = .random(in: 0.5...2.2); splash(spot(), l.patch(at: spot().x) != nil ? 0.45 : 0.1) }
            return (sin(max(0, v.hop) / 0.42 * .pi) * 26, 0)
        case .ducks:
            v.u += 34 * dt
            return (abs(sin(v.anim * (v.young ? 15 : 10))) * 1.2, 0)
        case .child:
            if v.rest > 0 {                              // splash! five jumps in the water
                v.rest -= dt; v.hop -= dt
                var lift: CGFloat = 0
                if v.hop > 0 { lift = sin(v.hop / 0.45 * .pi) * 20 } else if v.hop + dt > 0 { splash(spot(), 1) }
                if v.hop < -0.3, v.count < 5 { v.count += 1; v.hop = 0.45 }
                return (lift, 0)
            }
            v.u += 42 * dt
            if !v.didStop, v.u >= v.stopAt { v.didStop = true; v.rest = 4.4; v.hop = -0.1 }
            return (0, 0)
        case .boat:
            v.u += (30 + 8 * sin(v.anim * 0.9)) * dt
            return (1 + sin(v.anim * 2.2) * 1.6, sin(v.anim * 1.7) * 0.06)
        case .peacock:
            if v.rest > 0 { v.rest -= dt; return (0, sin(v.anim * 3) * 0.035) }              // a gentle sway
            v.u += 30 * dt
            if !v.didStop, v.u >= v.stopAt { v.didStop = true; v.rest = 7 }
            return (0, 0)
        }
    }
}
