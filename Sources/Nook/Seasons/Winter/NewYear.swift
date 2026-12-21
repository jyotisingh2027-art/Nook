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
            if Double.random(in: 0...1) < 0.25 { self.launchRocket(in: root) }   // sometimes two at once
        }
        root.run(.sequence([
            .wait(forDuration: 0.6),
            .repeat(.sequence([launch, .wait(forDuration: 0.45, withRange: 0.5)]), count: 30),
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
        NSColor(red: 1.00, green: 0.30, blue: 0.30, alpha: 1), NSColor(red: 1.00, green: 0.82, blue: 0.30, alpha: 1),
        NSColor(red: 0.35, green: 0.85, blue: 1.00, alpha: 1), NSColor(red: 0.55, green: 1.00, blue: 0.55, alpha: 1),
        NSColor(red: 1.00, green: 0.50, blue: 0.90, alpha: 1), NSColor(red: 0.75, green: 0.60, blue: 1.00, alpha: 1),
        .white
    ]

    private func spark(_ colour: NSColor, size d: CGFloat) -> SKSpriteNode {
        let s = SKSpriteNode(texture: SnowTextures.shared.dot)
        s.color = colour
        s.colorBlendFactor = 1
        s.blendMode = .add
        s.size = CGSize(width: d, height: d)
        return s
    }

    private func launchRocket(in root: SKNode) {
        let w = size.width, h = size.height
        let start = CGPoint(x: w * CGFloat.random(in: 0.12...0.88), y: -10)
        let top = CGPoint(x: start.x + CGFloat.random(in: -60...60), y: h * CGFloat.random(in: 0.5...0.85))
        let colour = SeasonScene.fireworkColours.randomElement()!
        let second = SeasonScene.fireworkColours.randomElement()!

        let rocket = spark(NSColor(red: 1, green: 0.9, blue: 0.7, alpha: 1), size: 6)
        rocket.position = start
        root.addChild(rocket)

        // A fading trail behind the rocket as it climbs.
        let trail = SKAction.run { [weak self, weak root, weak rocket] in
            guard let self, let root, let rocket else { return }
            let t = self.spark(NSColor(red: 1, green: 0.75, blue: 0.4, alpha: 1), size: 4)
            t.position = rocket.position
            root.addChild(t)
            t.run(.sequence([.group([.fadeOut(withDuration: 0.5), .scale(to: 0.3, duration: 0.5)]), .removeFromParent()]))
        }
        let rise = SKAction.move(to: top, duration: TimeInterval.random(in: 1.0...1.4))
        rise.timingMode = .easeOut
        rocket.run(.group([.repeat(.sequence([trail, .wait(forDuration: 0.03)]), count: 45), rise]))
        rocket.run(.sequence([.wait(forDuration: rise.duration), .run { [weak self, weak root] in
            guard let self, let root else { return }
            self.burst(at: top, colour: colour, second: second, in: root)
        }, .removeFromParent()]))
    }

    private func burst(at p: CGPoint, colour: NSColor, second: NSColor, in root: SKNode) {
        let flash = spark(.white, size: 90)
        flash.position = p
        flash.alpha = 0.9
        root.addChild(flash)
        flash.run(.sequence([.group([.fadeOut(withDuration: 0.35), .scale(to: 1.6, duration: 0.35)]), .removeFromParent()]))

        let count = Int.random(in: 55...80)
        let reach = CGFloat.random(in: 140...240) * min(1.4, max(0.8, size.width / 1500))
        for i in 0..<count {
            let angle = CGFloat(i) / CGFloat(count) * .pi * 2 + CGFloat.random(in: -0.05...0.05)
            let inner = i % 3 == 0                       // an inner ring in a second colour
            let dist = reach * (inner ? 0.55 : CGFloat.random(in: 0.85...1.05))
            let s = spark(inner ? second : colour, size: CGFloat.random(in: 4...7))
            s.position = p
            root.addChild(s)
            let out = SKAction.moveBy(x: cos(angle) * dist, y: sin(angle) * dist, duration: 1.1)
            out.timingMode = .easeOut
            let droop = SKAction.moveBy(x: 0, y: -70, duration: 1.3)
            droop.timingMode = .easeIn
            let twinkle = SKAction.sequence([.wait(forDuration: 0.7),
                                             .repeat(.sequence([.fadeAlpha(to: 0.4, duration: 0.08),
                                                                .fadeAlpha(to: 1, duration: 0.08)]), count: 3),
                                             .group([.fadeOut(withDuration: 0.9), .scale(to: 0.3, duration: 0.9)])])
            s.run(.sequence([.group([.sequence([out, droop]), twinkle]), .removeFromParent()]))
        }
    }
}
