import AppKit
import SpriteKit

/// Hearts for lives and the score, shown just under the menu bar while a game is on.
final class GameHUD: SKNode {
    private var hearts: [SKSpriteNode] = []
    private var labels: [SKLabelNode] = []
    private var shownLives = -1
    private var shownScore = -1
    /// The ⓘ button to the right of the hearts, for the How to play card.
    private let infoButton = GameInfoButton.make()

    init(maxLives: Int) {
        super.init()
        zPosition = 5
        for i in 0..<maxLives {
            let h = SKSpriteNode(texture: HeartArt.full)
            h.size = CGSize(width: 26, height: 24)
            h.position = CGPoint(x: (CGFloat(i) - CGFloat(maxLives - 1) / 2) * 32, y: 0)
            addChild(h)
            hearts.append(h)
        }
        let layers: [(CGPoint, NSColor, CGFloat)] = [(CGPoint(x: 1.2, y: -1.2), .black, 0.45), (CGPoint.zero, .white, 1)]
        for (offset, colour, alpha) in layers {
            let l = SKLabelNode(text: "")
            l.fontName = "AvenirNext-Bold"
            l.fontSize = 17
            l.fontColor = colour
            l.alpha = alpha
            l.verticalAlignmentMode = .center
            l.position = CGPoint(x: offset.x, y: -30 + offset.y)
            addChild(l)
            labels.append(l)
        }
        infoButton.position = CGPoint(x: CGFloat(maxLives) / 2 * 32 + 30, y: 0)
        addChild(infoButton)
    }

    /// True if a point (in the HUD's parent's coordinates) is on the ⓘ button.
    func infoHit(_ p: CGPoint) -> Bool {
        guard !isHidden, parent?.isHidden != true else { return false }
        let c = CGPoint(x: position.x + infoButton.position.x, y: position.y + infoButton.position.y)
        return hypot(p.x - c.x, p.y - c.y) < GameInfoButton.radius + 6
    }

    required init?(coder aDecoder: NSCoder) { fatalError("not used") }

    func update(lives: Int, score: Int) {
        if lives != shownLives {
            let lost = shownLives > lives && shownLives >= 0
            shownLives = lives
            for (i, h) in hearts.enumerated() { h.texture = i < lives ? HeartArt.full : HeartArt.empty }
            if lost, lives >= 0, lives < hearts.count {
                hearts[lives].run(.sequence([.scale(to: 1.5, duration: 0.12), .scale(to: 1, duration: 0.25)]))
            }
        }
        if score != shownScore {
            let gained = score > shownScore && shownScore >= 0
            shownScore = score
            labels.forEach { $0.text = "Score \(score)" }
            if gained, let top = labels.last {
                top.removeAction(forKey: "pop")
                top.run(.sequence([.scale(to: 1.25, duration: 0.08), .scale(to: 1, duration: 0.15)]), withKey: "pop")
            }
        }
    }
}
