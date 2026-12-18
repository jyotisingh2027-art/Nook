import AppKit
import SpriteKit

/// Catch the Gift on one screen: gift boxes drift down with the snow and you click them
/// before they land. Coordinates are local to the screen, like the rest of the scene.
final class GiftLayer: SKNode {

    private struct Gift {
        let id: Int
        let kind: CatchItemKind
        let node: SKNode
        let box: SKSpriteNode
        var pos: CGPoint
        let fallSpeed: CGFloat
        var phase: CGFloat
        let sway: CGFloat
        let halfHeight: CGFloat
        let radius: CGFloat      // generous, so gifts are easy to click
    }

    private var gifts: [Gift] = []
    private var nextGiftID = 0

    // MARK: The frost imp (the villain)

    private enum ImpState { case sneaking, escaping, leaving, shooed }

    private final class Imp {
        let node = SKSpriteNode(texture: FrostImpArt.texture(.walk(0)))
        var pos: CGPoint          // where its feet are
        var walked: CGFloat = 0   // drives the step animation
        var targetID: Int?        // the gift it's going for; it picks a new one if that gift is caught
        let pace: CGFloat         // each yeti moves at a slightly different speed
        var state = ImpState.sneaking
        var waited: CGFloat = 0   // time spent with no gift to chase
        var vel = CGVector.zero
        var carried: Gift?
        var exit = CGPoint.zero   // where it runs off the screen
        var bob: CGFloat = 0      // drives its bounding leaps while it's off the ground
        var puffTimer: CGFloat = 0
        init(pos: CGPoint, pace: CGFloat) {
            self.pos = pos; self.pace = pace
        }
        var bodyCentre: CGPoint { CGPoint(x: pos.x, y: pos.y + 50) }
        /// How high it can reach with its arms up.
        static let reach: CGFloat = 92
    }

    /// Yetis on this screen. More of them hunt at once as your score (and the speed) goes up.
    private var imps: [Imp] = []
    /// Seconds until the next yeti may stomp in.
    private var impClock: CGFloat = 3
    /// The biggest pack announced so far this game, so "another yeti" is said once per step.
    private var announcedPack = 1

    /// How many yetis may hunt at the same time: 1 to start, then one more every 10 points (up to 4).
    private var maxImps: Int { min(4, 1 + GiftStats.shared.score / 10) }
    private static let iceColours: [NSColor] = [
        NSColor(red: 0.75, green: 0.9, blue: 1, alpha: 1), .white, NSColor(red: 0.6, green: 0.75, blue: 1, alpha: 1)
    ]
    private var lastTime: CFTimeInterval = 0

    /// Gifts only fall while Catch the Gift is the chosen mode and the snow isn't paused.
    var isActive = false {
        didSet {
            guard oldValue != isActive else { return }
            lastTime = 0
            if isActive { impClock = 3; announcedPack = 1 } else { clear() }
        }
    }

    /// The Dock on this screen (local coordinates), so missed gifts land on top of it.
    var dockRect: CGRect?

    /// Fewer frames on battery means gifts can fall a little slower too.
    var energySaving = false

    var hasGifts: Bool { !gifts.isEmpty || !imps.isEmpty }

    override init() {
        super.init()
        zPosition = 50
    }

    required init?(coder aDecoder: NSCoder) { fatalError("not used") }

    // MARK: - Dropping

    /// Drops a wave of Christmas things from above the top of the screen: always at least one gift,
    /// plus cookies, candy canes, ornaments, stockings and now and then a golden star.
    /// Waves get bigger as your score climbs.
    func drop(in size: CGSize) {
        guard isActive, size.width > 300 else { return }
        let count = min(6, 2 + GiftStats.shared.score / 8 + Int.random(in: 0...1))
        let slot = (size.width - 120) / CGFloat(count)
        let order = Array(0..<count).shuffled()
        var hasStar = false
        for k in 0..<count {
            var kind = k == 0 ? .gift : CatchItemKind.random()
            if kind == .goldenStar { if hasStar { kind = .cookie }; hasStar = true }
            // Spread across the screen, and staggered so they don't arrive all at once.
            let x = 60 + slot * (CGFloat(order[k]) + CGFloat.random(in: 0.2...0.8))
            let y = size.height + kind.size.height + CGFloat.random(in: 0...220)
            spawn(kind, at: CGPoint(x: x, y: y))
        }
    }

    @discardableResult
    private func spawn(_ kind: CatchItemKind, at start: CGPoint) -> Int {
        let size = kind.size
        let node = SKNode()

        // A warm pulsing glow behind it.
        let glow = SKSpriteNode(texture: SnowTextures.shared.dot)
        let g = max(size.width, size.height) * 2
        glow.size = CGSize(width: g, height: g)
        glow.color = kind.glow
        glow.colorBlendFactor = 1
        glow.alpha = 0.55
        glow.run(.repeatForever(.sequence([.fadeAlpha(to: 0.85, duration: 0.5), .fadeAlpha(to: 0.5, duration: 0.5)])))
        node.addChild(glow)

        let sprite = SKSpriteNode(texture: CatchItemArt.texture(kind, variant: Int.random(in: 0..<10)))
        sprite.size = size
        node.addChild(sprite)

        // Sparkles twinkling around it.
        let n = kind == .goldenStar ? 5 : 3
        for i in 0..<n {
            let sp = SKSpriteNode(texture: CatchItemArt.sparkle)
            let d = CGFloat.random(in: 10...16)
            sp.size = CGSize(width: d, height: d)
            let a = CGFloat(i) / CGFloat(n) * 2 * .pi + CGFloat.random(in: -0.5...0.5)
            sp.position = CGPoint(x: cos(a) * size.width * 0.62, y: sin(a) * size.height * 0.62)
            sp.setScale(0)
            sp.zPosition = 1
            sp.run(.sequence([
                .wait(forDuration: Double.random(in: 0...0.8)),
                .repeatForever(.sequence([
                    .group([.scale(to: 1, duration: 0.25), .rotate(byAngle: 0.8, duration: 0.25)]),
                    .scale(to: 0, duration: 0.3),
                    .wait(forDuration: Double.random(in: 0.2...0.7))
                ]))
            ]))
            node.addChild(sp)
        }

        node.position = start
        addChild(node)

        // The more points you have this game, the faster things fall.
        let boost = CGFloat(min(GiftStats.shared.score, 60)) * 2.2
        nextGiftID += 1
        gifts.append(Gift(id: nextGiftID, kind: kind, node: node, box: sprite, pos: start,
                          fallSpeed: (CGFloat.random(in: 60...85) + boost) * (energySaving ? 0.9 : 1) * (kind == .goldenStar ? 1.25 : 1),
                          phase: CGFloat.random(in: 0...(2 * .pi)),
                          sway: CGFloat.random(in: 14...34),
                          halfHeight: size.height / 2,
                          radius: max(size.width, size.height) * 0.6 + 8))
        return nextGiftID
    }

    // MARK: - Every frame

    /// While the game is paused everything holds still and can't be clicked.
    var isFrozen = false {
        didSet {
            guard oldValue != isFrozen else { return }
            isPaused = isFrozen       // stops the glow and other little animations too
            lastTime = 0
            if isFrozen && hudVisible && GiftStats.shared.inGame, let s = scene {
                floatText("Paused", at: CGPoint(x: s.size.width / 2, y: s.size.height * 0.6), size: 26, hold: 0.8)
            }
        }
    }

    func step(_ now: CFTimeInterval) {
        refreshHUD()
        if isFrozen { return }
        guard isActive, !gifts.isEmpty || !imps.isEmpty else { lastTime = 0; return }
        let dt = CGFloat(lastTime == 0 ? 1.0 / 30.0 : min(0.1, max(0.001, now - lastTime)))
        lastTime = now

        var i = 0
        while i < gifts.count {
            var g = gifts[i]
            g.phase += dt * 1.6
            g.pos.y -= g.fallSpeed * dt
            g.pos.x += cos(g.phase) * g.sway * dt
            g.node.position = g.pos
            g.box.zRotation = sin(g.phase) * 0.16

            if g.pos.y - g.halfHeight <= floorY(at: g.pos.x) {
                // Any yeti after this gift looks for another one.
                for imp in imps where imp.targetID == g.id { imp.targetID = nil }
                land(g)
                gifts.remove(at: i)
                continue
            }
            gifts[i] = g
            i += 1
        }
        stepImps(dt)
    }

    // MARK: - The yetis

    private func stepImps(_ dt: CGFloat) {
        spawnImpIfDue(dt)
        for imp in imps { stepImp(imp, dt) }

        let w = scene?.size.width ?? 2000, h = scene?.size.height ?? 1200
        imps.removeAll { imp in
            let off = imp.pos.x < -110 || imp.pos.x > w + 110 || imp.pos.y > h + 150 || imp.pos.y < -260
            let gone = (imp.state != .sneaking && off) || imp.node.alpha <= 0.01
            if gone {
                imp.node.removeFromParent()
                imp.carried?.node.removeFromParent()
            }
            return gone
        }
    }

    /// Yetis come on their own timer while gifts are falling. The faster the game, the sooner
    /// the next one comes and the more can hunt at once.
    private func spawnImpIfDue(_ dt: CGFloat) {
        impClock -= dt
        guard impClock <= 0 else { return }
        let hunting = imps.filter { $0.state == .sneaking }.count
        guard hunting < maxImps, let w = scene?.size.width, let target = pickTarget(near: nil) else {
            impClock = 0.5          // try again shortly
            return
        }
        // It can burst in from anywhere: either side at any height, down from the top, or along the bottom.
        let h = scene?.size.height ?? 900
        let top = (scene as? SeasonScene)?.visibleTop ?? h
        let start: CGPoint
        switch Int.random(in: 0..<10) {
        case 0..<3: start = CGPoint(x: -70, y: CGFloat.random(in: (h * 0.15)...(top * 0.8)))
        case 3..<6: start = CGPoint(x: w + 70, y: CGFloat.random(in: (h * 0.15)...(top * 0.8)))
        case 6..<8: start = CGPoint(x: CGFloat.random(in: (w * 0.1)...(w * 0.9)), y: h + 60)
        default:
            let x: CGFloat = target.pos.x < w / 2 ? -70 : w + 70
            start = CGPoint(x: x, y: floorY(at: x))
        }
        let score = CGFloat(GiftStats.shared.score)
        let i = Imp(pos: start, pace: CGFloat.random(in: 0.9...1.15))
        i.targetID = target.id
        i.node.size = CGSize(width: FrostImpArt.size.width * 1.25, height: FrostImpArt.size.height * 1.25)
        i.node.anchorPoint = CGPoint(x: 0.5, y: 0.02)
        i.node.zPosition = 1
        i.node.position = i.pos
        addChild(i.node)
        imps.append(i)

        impClock = CGFloat.random(in: 0.8...1.25) * max(2.5, 7 - score * 0.15)
        if maxImps > announcedPack {
            announcedPack = maxImps
            floatText(maxImps == 2 ? "Uh oh, another yeti joins the hunt!" : "\(maxImps) yetis on the prowl!",
                      at: CGPoint(x: w / 2, y: (scene?.size.height ?? 900) * 0.5), size: 24, hold: 1.2)
        }
    }

    /// The gift a yeti should go for: the lowest one nobody else is after, and nearby if it's already walking.
    private func pickTarget(near x: CGFloat?) -> Gift? {
        let taken = Set(imps.compactMap { $0.state == .sneaking ? $0.targetID : nil })
        let open = gifts.filter { $0.kind.costsLife && $0.pos.y > floorY(at: $0.pos.x) + 40 }
        let free = open.filter { !taken.contains($0.id) }
        let pool = free.isEmpty ? open : free
        return pool.min { cost($0, x) < cost($1, x) }
    }

    private func cost(_ g: Gift, _ x: CGFloat?) -> CGFloat {
        g.pos.y + (x.map { abs(g.pos.x - $0) * 0.6 } ?? 0)
    }

    /// The nearest way off the screen from here.
    private func nearestExit(from p: CGPoint) -> CGPoint {
        let w = scene?.size.width ?? 2000, h = scene?.size.height ?? 1200
        let options = [CGPoint(x: -140, y: p.y), CGPoint(x: w + 140, y: p.y), CGPoint(x: p.x, y: h + 180)]
        return options.min { hypot($0.x - p.x, $0.y - p.y) < hypot($1.x - p.x, $1.y - p.y) }!
    }

    /// Moves a yeti towards a point, bounding through the air when it's off the ground.
    /// Returns how far is left to go.
    @discardableResult
    private func move(_ imp: Imp, towards target: CGPoint, speed: CGFloat, dt: CGFloat, carrying: Bool = false) -> CGFloat {
        let dx = target.x - imp.pos.x, dy = target.y - imp.pos.y
        let dist = hypot(dx, dy)
        let step = min(dist, speed * dt)
        if dist > 0.5 {
            imp.pos.x += dx / dist * step
            imp.pos.y += dy / dist * step
        }
        imp.walked += step
        let k = Int(imp.walked / 11) % 4
        imp.node.texture = FrostImpArt.texture(carrying ? .carry(k) : .walk(k))
        return dist - step
    }

    private func stepImp(_ imp: Imp, _ dt: CGFloat) {
        let top = ((scene as? SeasonScene)?.visibleTop ?? (scene?.size.height ?? 900)) - 110
        let baseSpeed = min(230, 150 + CGFloat(GiftStats.shared.score) * 1.6) * imp.pace * (energySaving ? 0.9 : 1)

        switch imp.state {
        case .sneaking:
            var target = imp.targetID.flatMap { id in gifts.first { $0.id == id } }
            if target == nil {
                target = pickTarget(near: imp.pos.x)
                imp.targetID = target?.id
            }
            guard let g = target else {
                // Nothing to chase right now: it waits a moment for the next wave, then gives up.
                imp.node.texture = FrostImpArt.texture(.reach)
                imp.waited += dt
                if imp.waited > 3.5 {
                    imp.state = .leaving
                    imp.exit = nearestExit(from: imp.pos)
                    floatText("Hmph!", at: CGPoint(x: imp.pos.x, y: imp.pos.y + 120), size: 18)
                }
                break
            }
            imp.waited = 0
            // Get under the gift with arms up, a little below it so it drops into its hands.
            var spot = CGPoint(x: g.pos.x, y: g.pos.y - g.halfHeight - Imp.reach + 6 - g.fallSpeed * 0.35)
            spot.y = min(max(spot.y, floorY(at: spot.x)), top)
            let left = move(imp, towards: spot, speed: baseSpeed, dt: dt)
            if left < 20 { imp.node.texture = FrostImpArt.texture(.reach) }
            // Hands up and the gift right there: it's gone.
            let hands = CGPoint(x: imp.pos.x, y: imp.pos.y + Imp.reach - 8)
            if hypot(g.pos.x - hands.x, (g.pos.y - g.halfHeight) - hands.y) < 40 {
                steal(g, by: imp)
                imp.exit = nearestExit(from: imp.pos)
            }
        case .escaping:
            move(imp, towards: imp.exit, speed: 230, dt: dt, carrying: true)
            if var c = imp.carried {
                c.pos = CGPoint(x: imp.pos.x, y: imp.pos.y + Imp.reach + c.halfHeight - 12)
                c.node.position = c.pos
                c.box.zRotation = 0
                imp.carried = c
            }
        case .leaving:
            move(imp, towards: imp.exit, speed: 170, dt: dt)
        case .shooed:
            imp.vel.dy -= 500 * dt
            imp.pos.x += imp.vel.dx * dt
            imp.pos.y += imp.vel.dy * dt
            imp.node.zRotation += (imp.vel.dx < 0 ? 4 : -4) * dt
            imp.node.alpha = max(0, imp.node.alpha - dt * 0.8)
        }

        // Off the ground it bounds along in little leaps, kicking up puffs of snow.
        let airborne = imp.state != .shooed && imp.pos.y > floorY(at: imp.pos.x) + 6
        var shown = imp.pos
        if airborne {
            imp.bob += dt * 9
            shown.y += abs(sin(imp.bob)) * 14
            imp.puffTimer -= dt
            if imp.puffTimer <= 0 {
                imp.puffTimer = 0.18
                ModeEffects.burst(in: self, at: CGPoint(x: imp.pos.x, y: imp.pos.y + 4), count: 4,
                                  colours: ModeEffects.snowColours, sizes: 3...6, distance: 8...22)
            }
        }
        imp.node.position = shown
    }

    /// The yeti got there first: it grabs the gift and makes off with it.
    private func steal(_ g: Gift, by imp: Imp) {
        gifts.removeAll { $0.id == g.id }
        for other in imps where other !== imp && other.targetID == g.id { other.targetID = nil }
        imp.carried = g
        imp.state = .escaping
        GiftStats.shared.recordStolen()
        lifeLostText(at: CGPoint(x: imp.pos.x, y: imp.pos.y + 170))
        floatText("ROAR! Stolen!", at: CGPoint(x: imp.pos.x, y: imp.pos.y + 140), size: 20)
    }

    /// Clicking the imp scares it off. If it was carrying a gift, the gift drops back down.
    private func shoo(_ imp: Imp) {
        imp.state = .shooed
        imp.node.texture = FrostImpArt.texture(.shooed)
        let w = scene?.size.width ?? 2000
        imp.vel = CGVector(dx: (imp.pos.x < w / 2 ? -1 : 1) * 180, dy: 260)
        ModeEffects.burst(in: self, at: imp.bodyCentre, count: 16, colours: Self.iceColours, sizes: 4...9, distance: 30...80)
        GiftStats.shared.recordImpShooed()
        if var c = imp.carried {
            imp.carried = nil
            c.pos = CGPoint(x: c.pos.x, y: c.pos.y)
            gifts.append(c)
            floatText("Shoo, yeti! Gift rescued!", at: CGPoint(x: imp.pos.x, y: imp.pos.y + 130), size: 20)
        } else {
            floatText("Shoo, yeti!", at: CGPoint(x: imp.pos.x, y: imp.pos.y + 120), size: 20)
        }
    }

    private func impHit(_ p: CGPoint) -> Imp? {
        imps.first { $0.state != .shooed && hypot(p.x - $0.bodyCentre.x, p.y - $0.bodyCentre.y) < 50 }
    }

    private func floorY(at x: CGFloat) -> CGFloat {
        if let d = dockRect, x >= d.minX, x <= d.maxX { return d.maxY }
        return 2
    }

    /// A missed item settles where it fell, then fades away. Only a missed gift costs a life.
    private func land(_ g: Gift) {
        g.box.run(.rotate(toAngle: 0, duration: 0.2))
        g.node.run(.sequence([.wait(forDuration: g.kind.costsLife ? 1.4 : 0.6), .fadeOut(withDuration: 0.6), .removeFromParent()]))
        guard g.kind.costsLife else { return }
        GiftStats.shared.recordMiss()
        lifeLostText(at: CGPoint(x: g.pos.x, y: g.pos.y + 40))
    }

    // MARK: - Catching

    func hitTest(_ p: CGPoint) -> Bool {
        if infoHit(p) { return true }
        guard !isFrozen else { return false }
        return impHit(p) != nil || gifts.contains { hypot(p.x - $0.pos.x, p.y - $0.pos.y) < $0.radius }
    }

    /// Catches the gift under the point, if there is one.
    func catchGift(at p: CGPoint) -> Bool {
        if infoHit(p) {
            GameIntro.catchGift.showPausingDesktopGame()
            return true
        }
        guard !isFrozen else { return false }
        if isActive, let imp = impHit(p) {
            shoo(imp)
            return true
        }
        guard isActive, let i = gifts.firstIndex(where: { hypot(p.x - $0.pos.x, p.y - $0.pos.y) < $0.radius }) else {
            return false
        }
        let g = gifts.remove(at: i)
        // You beat the yeti to it: it grumbles and looks for another gift.
        for imp in imps where imp.targetID == g.id && imp.state == .sneaking {
            imp.targetID = nil
            floatText("Grr!", at: CGPoint(x: imp.pos.x, y: imp.pos.y + 120), size: 18)
        }
        g.node.removeAllActions()
        g.node.run(.sequence([.group([.scale(to: 1.5, duration: 0.22), .fadeOut(withDuration: 0.22)]), .removeFromParent()]))

        let revealed = GiftStats.shared.recordCatch(points: g.kind.points)
        let streak = GiftStats.shared.streak
        burst(at: g.pos, big: revealed != nil || g.kind == .goldenStar)
        let gain = "+\(g.kind.points)"
        floatText(streak >= 3 ? "\(gain)  ·  \(streak) in a row" : gain, at: CGPoint(x: g.pos.x, y: g.pos.y + 34), size: g.kind.points > 1 ? 26 : 20)
        if let kind = revealed {
            floatText("Surprise unlocked: \(kind.title)!", at: CGPoint(x: g.pos.x, y: g.pos.y + 66), size: 24, hold: 2.2)
        }
        return true
    }

    // MARK: - Lives and score on screen

    /// Shown on one screen only (the one with the menu bar) while a game is on.
    var hudVisible = false
    private let hud = SKNode()
    private var hearts: [SKSpriteNode] = []
    private var scoreLabels: [SKLabelNode] = []
    private var shownLives = -1, shownScore = -1
    private var infoButton: SKNode?

    /// True if the point is on the ⓘ button beside the hearts.
    private func infoHit(_ p: CGPoint) -> Bool {
        guard let b = infoButton, !hud.isHidden, hud.parent != nil else { return false }
        return hypot(p.x - (hud.position.x + b.position.x), p.y - (hud.position.y + b.position.y)) < GameInfoButton.radius + 6
    }

    private func buildHUD() {
        guard hearts.isEmpty else { return }
        hud.zPosition = 5
        addChild(hud)
        for i in 0..<GiftStats.maxLives {
            let h = SKSpriteNode(texture: HeartArt.full)
            h.size = CGSize(width: 26, height: 24)
            h.position = CGPoint(x: CGFloat(i - 1) * 32, y: 0)
            hud.addChild(h)
            hearts.append(h)
        }
        for (offset, colour, alpha) in [(CGPoint(x: 1.2, y: -1.2), NSColor.black, 0.45), (.zero, NSColor.white, 1.0)] as [(CGPoint, NSColor, CGFloat)] {
            let l = SKLabelNode(text: "")
            l.fontName = "AvenirNext-Bold"
            l.fontSize = 17
            l.fontColor = colour
            l.alpha = alpha
            l.verticalAlignmentMode = .center
            l.position = CGPoint(x: offset.x, y: -30 + offset.y)
            hud.addChild(l)
            scoreLabels.append(l)
        }
        let info = GameInfoButton.make()
        info.position = CGPoint(x: CGFloat(GiftStats.maxLives) / 2 * 32 + 30, y: 0)
        hud.addChild(info)
        infoButton = info
    }

    private func refreshHUD() {
        let stats = GiftStats.shared
        let show = hudVisible && isActive && stats.inGame
        if !show {
            if !hud.isHidden { hud.isHidden = true }
            return
        }
        buildHUD()
        hud.isHidden = false
        if let s = scene as? SeasonScene {
            hud.position = CGPoint(x: s.size.width / 2, y: s.visibleTop - 34)
        }
        if stats.lives != shownLives {
            let lost = shownLives > stats.lives && shownLives >= 0
            shownLives = stats.lives
            for (i, h) in hearts.enumerated() {
                h.texture = i < stats.lives ? HeartArt.full : HeartArt.empty
            }
            if lost, stats.lives < hearts.count {
                let h = hearts[stats.lives]
                h.run(.sequence([.scale(to: 1.5, duration: 0.12), .scale(to: 1, duration: 0.25)]))
            }
        }
        if stats.score != shownScore {
            shownScore = stats.score
            scoreLabels.forEach { $0.text = "Score \(stats.score)" }
        }
    }

    private func lifeLostText(at p: CGPoint) {
        guard GiftStats.shared.inGame || GiftStats.shared.lives == 0 else { return }
        let left = GiftStats.shared.lives
        let text = left == 0 ? "No lives left!" : (left == 1 ? "−1 life  ·  last one!" : "−1 life  ·  \(left) left")
        floatText(text, at: p, size: 18, hold: 0.8)
    }

    /// A little "Ready? 3 lives. Go!" when a game starts.
    func announceStart() {
        impClock = 3
        announcedPack = 1
        guard let s = scene as? SeasonScene else { return }
        floatText("Catch the Gift!  Don't let the gifts drop.  3 lives!", at: CGPoint(x: s.size.width / 2, y: s.size.height * 0.6), size: 26, hold: 1.4)
    }

    // MARK: - Effects

    private func burst(at p: CGPoint, big: Bool) {
        ModeEffects.burst(in: self, at: p, count: big ? 40 : 18, sizes: 5...(big ? 13 : 10), distance: 40...(big ? 170 : 100))
    }

    private func floatText(_ text: String, at p: CGPoint, size: CGFloat, hold: TimeInterval = 0.5) {
        ModeEffects.floatText(in: self, text, at: p, size: size, hold: hold, screenWidth: scene?.size.width ?? 2000)
    }

    private func clear() {
        for g in gifts {
            g.node.removeAllActions()
            g.node.run(.sequence([.fadeOut(withDuration: 0.3), .removeFromParent()]))
        }
        gifts.removeAll()
        for imp in imps {
            imp.carried?.node.removeFromParent()
            imp.node.run(.sequence([.fadeOut(withDuration: 0.3), .removeFromParent()]))
        }
        imps.removeAll()
    }
}
