import AppKit
import SpriteKit

/// Happy New Year: a fireworks show over the desktop, once per Mac each January.
///
/// It plays the first time someone is actually at their Mac in January: when they unlock it,
/// wake it, open Nook (new users who download Nook in January see it on their first day), or
/// are using it at midnight on New Year's Eve. It never plays while the screen is locked or
/// a desktop game is going; it waits and tries again a minute later.
final class NewYearCelebration {
    static let shared = NewYearCelebration()

    /// Plays the show on every screen; set by the overlay controller.
    var show: ((Int) -> Void)?

    private let defaults = UserDefaults.standard
    private let shownKey = "newYearShownFor"
    private var timer: Timer?
    private var screenLocked = false

    /// To try it out before January:  defaults write app.nook.Nook newYearTest -bool YES
    /// (and to see it again:           defaults delete app.nook.Nook newYearShownFor)
    private var testing: Bool { defaults.bool(forKey: "newYearTest") }

    /// True all of January (or while testing).
    var isNewYearSeason: Bool { Calendar.current.component(.month, from: Date()) == 1 || testing }

    /// The year being celebrated: this year in January, next year when testing in December.
    var newYear: Int {
        let cal = Calendar.current, now = Date()
        let year = cal.component(.year, from: now)
        return cal.component(.month, from: now) == 1 ? year : year + 1
    }

    func start() {
        let center = DistributedNotificationCenter.default()
        center.addObserver(forName: .init("com.apple.screenIsLocked"), object: nil, queue: .main) { [weak self] _ in
            self?.screenLocked = true
        }
        center.addObserver(forName: .init("com.apple.screenIsUnlocked"), object: nil, queue: .main) { [weak self] _ in
            self?.screenLocked = false
            self?.check(after: 2)     // give the desktop a moment to appear
        }
        NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.didWakeNotification, object: nil,
                                                          queue: .main) { [weak self] _ in self?.check(after: 3) }
        // Once a minute: catches midnight on New Year's Eve, and retries after a game ends.
        timer = Timer.scheduledTimer(withTimeInterval: 60, repeats: true) { [weak self] _ in self?.check() }
        check(after: 4)               // first launch, including new users in January
    }

    private func check(after delay: TimeInterval = 0) {
        DispatchQueue.main.asyncAfter(deadline: .now() + delay) { [weak self] in
            guard let self, self.isNewYearSeason, !self.screenLocked,
                  self.defaults.integer(forKey: self.shownKey) != self.newYear,
                  Settings.shared.mode == .cozy,                  // not in the middle of a game
                  !SkiRunController.shared.isInRun else { return }
            self.defaults.set(self.newYear, forKey: self.shownKey)
            self.play(trigger: "automatic")
        }
    }

    /// Plays the show now (also from "Replay New Year Fireworks" in the menu).
    func play(trigger: String) {
        show?(newYear)
        Analytics.shared.send("NewYear.fireworks", ["trigger": trigger, "year": "\(newYear)"])
    }
}

extension SeasonScene {
    /// About 15 seconds of fireworks over the whole screen, with "Happy New Year" on the main one.
    /// Clicks still go straight through to the apps underneath.
    func playNewYearFireworks(year: Int, showGreeting: Bool) {
        childNode(withName: "newYear")?.removeFromParent()
        let root = SKNode()
        root.name = "newYear"
        root.zPosition = 9000
        addChild(root)

        // Darken the desktop a little so the colours glow.
        let dim = SKSpriteNode(color: .black, size: size)
        dim.anchorPoint = .zero
        dim.alpha = 0
        dim.zPosition = -1
        root.addChild(dim)
        dim.run(.sequence([.fadeAlpha(to: 0.4, duration: 1.2), .wait(forDuration: 12), .fadeOut(withDuration: 2.5)]))

        let launch = SKAction.run { [weak self, weak root] in
            guard let self, let root else { return }
            self.launchRocket(in: root)
            if Double.random(in: 0...1) < 0.3 {                                   // sometimes a pair or a salvo
                root.run(.sequence([.wait(forDuration: 0.15), .run { [weak self, weak root] in
                    guard let self, let root else { return }
                    self.launchRocket(in: root)
                }]))
            }
        }
        root.run(.sequence([
            .wait(forDuration: 0.6),
            .repeat(.sequence([launch, .wait(forDuration: 0.6, withRange: 0.6)]), count: 22),
            .wait(forDuration: 4),
            .removeFromParent()
        ]))

        if showGreeting { addGreeting(year: year, to: root) }
    }

    private func addGreeting(year: Int, to root: SKNode) {
        let group = SKNode()
        group.position = CGPoint(x: size.width / 2, y: size.height * 0.56)
        group.alpha = 0
        group.setScale(0.85)
        root.addChild(group)

        let big = min(120, size.width * 0.075)
        func label(_ text: String, _ fontSize: CGFloat, _ colour: NSColor, y: CGFloat) {
            for (offset, c) in [(CGPoint(x: 0, y: -4), NSColor.black.withAlphaComponent(0.45)), (.zero, colour)] {
                let l = SKLabelNode(fontNamed: "AvenirNext-Heavy")
                l.text = text
                l.fontSize = fontSize
                l.fontColor = c
                l.verticalAlignmentMode = .center
                l.position = CGPoint(x: offset.x, y: y + offset.y)
                group.addChild(l)
            }
        }
        label("Happy New Year", big, .white, y: big * 0.55)
        label("\(year)", big * 1.25, NSColor(red: 1, green: 0.82, blue: 0.3, alpha: 1), y: -big * 0.75)

        let pop = SKAction.group([.fadeIn(withDuration: 0.8), .scale(to: 1, duration: 0.8)])
        pop.timingMode = .easeOut
        group.run(.sequence([.wait(forDuration: 2.2), pop, .wait(forDuration: 8.5),
                             .group([.fadeOut(withDuration: 1.8), .scale(to: 1.06, duration: 1.8)])]))
    }

    private static let fireworkColours: [NSColor] = [
        NSColor(red: 1.00, green: 0.22, blue: 0.20, alpha: 1),   // red
        NSColor(red: 1.00, green: 0.62, blue: 0.15, alpha: 1),   // orange
        NSColor(red: 1.00, green: 0.85, blue: 0.40, alpha: 1),   // gold
        NSColor(red: 0.30, green: 1.00, blue: 0.35, alpha: 1),   // green
        NSColor(red: 0.25, green: 0.65, blue: 1.00, alpha: 1),   // blue
        NSColor(red: 0.80, green: 0.35, blue: 1.00, alpha: 1),   // violet
        NSColor(red: 1.00, green: 0.35, blue: 0.75, alpha: 1),   // pink
        NSColor(red: 0.95, green: 0.97, blue: 1.00, alpha: 1)    // silver-white
    ]
    private static let gold = NSColor(red: 1.0, green: 0.72, blue: 0.32, alpha: 1)

    private enum Shell: CaseIterable { case peony, willow, glitter, ring, twoTone }

    /// A soft, glowing dot.
    private func glowDot(_ colour: NSColor, size d: CGFloat) -> SKSpriteNode {
        let s = SKSpriteNode(texture: SnowTextures.shared.dot)
        s.color = colour
        s.colorBlendFactor = 1
        s.blendMode = .add
        s.size = CGSize(width: d, height: d)
        return s
    }

    /// The fading streak a spark leaves behind it.
    private func trail(_ colour: NSColor, length: CGFloat, size d: CGFloat, in root: SKNode) -> SKEmitterNode {
        let e = SKEmitterNode()
        e.particleTexture = SnowTextures.shared.dot
        e.particleBirthRate = 70
        e.particleLifetime = length
        e.particleLifetimeRange = length * 0.3
        e.particleSize = CGSize(width: d, height: d)
        e.particleScale = 1
        e.particleScaleSpeed = -1 / length
        e.particleAlpha = 0.75
        e.particleAlphaSpeed = -0.75 / length
        e.particleColor = colour
        e.particleColorBlendFactor = 1
        e.particleBlendMode = .add
        e.particleSpeed = 6
        e.particleSpeedRange = 6
        e.emissionAngleRange = .pi * 2
        e.yAcceleration = -18
        e.targetNode = root           // the streak stays in the sky as the spark moves on
        return e
    }

    private func launchRocket(in root: SKNode) {
        let w = size.width, h = size.height
        let start = CGPoint(x: w * CGFloat.random(in: 0.1...0.9), y: -10)
        let top = CGPoint(x: start.x + CGFloat.random(in: -80...80), y: h * CGFloat.random(in: 0.52...0.86))
        let shell = Shell.allCases.randomElement()!

        // The rising shell: a dim spark with a crackly orange tail, slowing as it climbs.
        let rocket = glowDot(NSColor(red: 1, green: 0.8, blue: 0.5, alpha: 1), size: 5)
        rocket.position = start
        let tail = trail(NSColor(red: 1, green: 0.55, blue: 0.2, alpha: 1), length: 0.5, size: 3.5, in: root)
        tail.particleBirthRate = 120
        tail.particleSpeed = 20
        tail.emissionAngle = -.pi / 2
        tail.emissionAngleRange = 0.5
        rocket.addChild(tail)
        root.addChild(rocket)

        let rise = TimeInterval.random(in: 1.2...1.7)
        let wobble = CGFloat.random(in: -10...10)
        rocket.run(.sequence([
            .customAction(withDuration: rise) { node, t in
                let f = t / CGFloat(rise)
                let ease = 1 - pow(1 - f, 2.2)              // fast at first, slowing near the top
                node.position = CGPoint(x: start.x + (top.x - start.x) * ease + sin(f * 9) * wobble * (1 - f),
                                        y: start.y + (top.y - start.y) * ease)
            },
            .run { [weak self, weak root] in
                guard let self, let root else { return }
                self.explode(shell, at: top, in: root)
            },
            .run { tail.particleBirthRate = 0 },
            .fadeOut(withDuration: 0.05),
            .wait(forDuration: 0.6),
            .removeFromParent()
        ]))
    }

    private func explode(_ shell: Shell, at p: CGPoint, in root: SKNode) {
        let colours = SeasonScene.fireworkColours
        let main = shell == .willow ? SeasonScene.gold : colours.randomElement()!
        let other = colours.filter { $0 != main }.randomElement()!
        let scale = min(1.35, max(0.8, size.width / 1500))

        // The bang lights up the whole sky for a moment, then a bright core flash.
        let sky = SKSpriteNode(color: main, size: size)
        sky.anchorPoint = .zero
        sky.blendMode = .add
        sky.alpha = 0.10
        sky.zPosition = -0.5
        root.addChild(sky)
        sky.run(.sequence([.fadeOut(withDuration: 0.5), .removeFromParent()]))
        let core = glowDot(.white, size: 130 * scale)
        core.position = p
        root.addChild(core)
        core.run(.sequence([.group([.fadeOut(withDuration: 0.25), .scale(to: 1.5, duration: 0.25)]), .removeFromParent()]))

        let count: Int, speed: ClosedRange<CGFloat>, life: ClosedRange<TimeInterval>, drag: CGFloat, trailLength: CGFloat
        switch shell {
        case .peony, .twoTone: count = 90; speed = 260...340; life = 1.5...2.1; drag = 1.6; trailLength = 0.45
        case .willow:          count = 60; speed = 220...300; life = 2.8...3.6; drag = 2.2; trailLength = 1.1
        case .glitter:         count = 70; speed = 240...320; life = 1.8...2.4; drag = 1.8; trailLength = 0.5
        case .ring:            count = 48; speed = 300...320; life = 1.5...1.9; drag = 1.5; trailLength = 0.3
        }
        let tilt = CGFloat.random(in: 0.35...0.8)          // how flat a ring looks
        let spin = CGFloat.random(in: 0...(.pi))

        for i in 0..<count {
            // Direction: spread through a sphere seen from the side (so the middle fills in),
            // or round a tilted ring.
            let dx: CGFloat, dy: CGFloat
            if shell == .ring {
                let a = CGFloat(i) / CGFloat(count) * .pi * 2
                let x = cos(a), y = sin(a) * tilt
                dx = x * cos(spin) - y * sin(spin); dy = x * sin(spin) + y * cos(spin)
            } else {
                let z = CGFloat.random(in: -1...1), a = CGFloat.random(in: 0...(.pi * 2))
                let r = sqrt(1 - z * z)
                dx = r * cos(a); dy = r * sin(a)
            }
            let v = CGFloat.random(in: speed) * scale
            let vx = dx * v, vy = dy * v
            let colour = shell == .twoTone && i % 2 == 0 ? other : main
            let lifetime = TimeInterval.random(in: life)

            let s = glowDot(.white, size: CGFloat.random(in: 5...7))
            s.position = p
            let streak = trail(colour, length: trailLength, size: 4.5, in: root)
            s.addChild(streak)
            root.addChild(s)

            // Real motion: air slows the spark down while gravity pulls it into a droop.
            let g: CGFloat = shell == .willow ? 70 : 95
            let k = drag
            s.run(.sequence([
                .customAction(withDuration: lifetime) { node, elapsed in
                    let t = elapsed
                    let decay = (1 - exp(-k * t)) / k
                    node.position = CGPoint(x: p.x + vx * decay,
                                            y: p.y + (vy + g / k) * decay - g / k * t)
                    let f = t / CGFloat(lifetime)
                    guard let sprite = node as? SKSpriteNode else { return }
                    // White-hot at first, then its own colour, then it burns out.
                    sprite.color = f < 0.12 ? .white : colour
                    var alpha = f < 0.7 ? 1 : max(0, 1 - (f - 0.7) / 0.3)
                    if shell == .glitter, f > 0.45 { alpha *= CGFloat.random(in: 0...1) > 0.5 ? 1 : 0.15 }   // crackle
                    sprite.alpha = alpha
                    streak.particleAlpha = 0.75 * alpha
                    if f > 0.85 { streak.particleBirthRate = 0 }
                },
                .wait(forDuration: TimeInterval(trailLength) * 1.3),   // let the streak fade out
                .removeFromParent()
            ]))
        }
    }
}
