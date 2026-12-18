import AppKit
import SpriteKit
import SwiftUI

/// "How to play" cards for each game. A game shows its card by itself the very first time
/// you play it; after that it opens only from the ⓘ button at the top of the game.
enum GameIntro: String {
    case catchGift, snowballFight, skiRun

    struct Section {
        let title: String
        let lines: [String]
    }

    var title: String {
        switch self {
        case .catchGift: return "Catch the Gift"
        case .snowballFight: return "Snowball Fight"
        case .skiRun: return "Ski Run"
        }
    }

    var symbol: String {
        switch self {
        case .catchGift: return "gift.fill"
        case .snowballFight: return "snowflake"
        case .skiRun: return "figure.skiing.downhill"
        }
    }

    var intro: String {
        switch self {
        case .catchGift:
            return "Gifts and treats are tumbling down with the snow. Catch them before they land, and before the yetis snatch them!"
        case .snowballFight:
            return "Cheeky snowmen pop up on your windows and the Dock and lob snowballs at your screen. Fight back!"
        case .skiRun:
            return "Race down a snowy mountain while it snows. Dodge the trees, fly off jumps, and stay ahead of the yeti."
        }
    }

    var sections: [Section] {
        switch self {
        case .catchGift:
            return [
                Section(title: "How to play", lines: [
                    "Click a falling gift or treat to catch it.",
                    "Yetis burst in from the edges to steal gifts. Click a yeti to chase it off (it drops anything it's carrying).",
                    "Your clicks still go to your apps unless you're right over a gift or a yeti."
                ]),
                Section(title: "Scoring", lines: [
                    "Gifts, cookies, candy canes and ornaments: 1 point. Stockings: 2. The rare golden star: 5.",
                    "You have 3 lives. A gift that lands or gets stolen costs a life. Treats don't.",
                    "It speeds up as you score, and more yetis join the hunt."
                ])
            ]
        case .snowballFight:
            return [
                Section(title: "How to play", lines: [
                    "Click a snowman to throw a snowball at it.",
                    "Hold ⌥ Option and click to throw anywhere.",
                    "Click an incoming snowball to swat it away before it splats."
                ]),
                Section(title: "Scoring", lines: [
                    "Bonk a snowman: 10 points, plus 5 for each bonk in a row (up to 30). Block a snowball: 5.",
                    "You have 5 lives. Each snowball that splats on your screen costs one.",
                    "Snowmen come quicker and throw faster as your score climbs."
                ])
            ]
        case .skiRun:
            return [
                Section(title: "How to play", lines: [
                    "Steer with the mouse, or ← → (or A and D).",
                    "Hold ↓ to tuck and go faster, ↑ to slow down. Space or a click to hop.",
                    "Esc pauses. While paused, press E to end the run."
                ]),
                Section(title: "Scoring", lines: [
                    "A point for every metre. Jumps +50, gates +25 (more for gates in a row), gifts +30.",
                    "You have 3 lives. Hitting a tree or a rock costs one.",
                    "From 1,500 m a yeti chases you. Tuck to outrun it (+100), or it costs a life."
                ])
            ]
        }
    }

    // MARK: Seen it before?

    private var seenKey: String { "introSeen.\(rawValue)" }

    /// True only the first time: shows the card, remembers it's been seen.
    @discardableResult
    func showIfFirstTime(onClose: @escaping () -> Void = {}) -> Bool {
        guard !UserDefaults.standard.bool(forKey: seenKey) else { return false }
        UserDefaults.standard.set(true, forKey: seenKey)
        GameIntroController.shared.show(self, firstTime: true, onClose: onClose)
        return true
    }

    func show(onClose: @escaping () -> Void = {}) {
        GameIntroController.shared.show(self, firstTime: false, onClose: onClose)
    }

    /// For the games on the desktop: pauses the game while the card is open.
    func showPausingDesktopGame() {
        let wasPaused = Settings.shared.gamePaused
        Settings.shared.gamePaused = true
        show { Settings.shared.gamePaused = wasPaused }
    }
}

/// The floating card window.
final class GameIntroController: NSObject, NSWindowDelegate {
    static let shared = GameIntroController()
    private var panel: NSPanel?
    private var onClose: (() -> Void)?

    func show(_ game: GameIntro, firstTime: Bool, onClose: @escaping () -> Void) {
        finish()
        self.onClose = onClose
        let host = NSHostingController(rootView: GameIntroView(game: game, firstTime: firstTime) { [weak self] in
            self?.panel?.close()
        })
        let p = NSPanel(contentViewController: host)
        p.title = game.title
        p.styleMask = [.titled, .closable, .fullSizeContentView]
        p.titlebarAppearsTransparent = true
        p.titleVisibility = .hidden
        p.isMovableByWindowBackground = true
        p.isFloatingPanel = true
        p.hidesOnDeactivate = false
        p.level = .floating
        p.isReleasedWhenClosed = false
        p.delegate = self
        p.setContentSize(NSSize(width: 430, height: 560))
        p.center()
        panel = p
        NSApp.activate(ignoringOtherApps: true)
        p.makeKeyAndOrderFront(nil)
    }

    func windowWillClose(_ notification: Notification) { finish() }

    private func finish() {
        let done = onClose
        onClose = nil
        done?()
    }
}

struct GameIntroView: View {
    let game: GameIntro
    let firstTime: Bool
    let onDone: () -> Void

    private let plum = Color(red: 0.17, green: 0.08, blue: 0.16)
    private let plumLight = Color(red: 0.27, green: 0.14, blue: 0.26)
    private let cream = Color(red: 0.98, green: 0.93, blue: 0.85)
    private let lilac = Color(red: 0.78, green: 0.67, blue: 0.85)

    var body: some View {
        VStack(spacing: 14) {
            Image(systemName: game.symbol)
                .font(.system(size: 34, weight: .semibold))
                .foregroundColor(cream)
                .padding(.top, 30)
            Text(firstTime ? "Welcome to \(game.title)!" : game.title)
                .font(.system(size: 26, weight: .heavy, design: .rounded))
                .foregroundColor(cream)
                .multilineTextAlignment(.center)
            Text(game.intro)
                .font(.system(size: 14, weight: .medium, design: .rounded))
                .foregroundColor(lilac)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, 26)

            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    ForEach(game.sections.indices, id: \.self) { i in
                        let section = game.sections[i]
                        VStack(alignment: .leading, spacing: 7) {
                            Text(section.title.uppercased())
                                .font(.system(size: 11, weight: .bold, design: .rounded))
                                .foregroundColor(lilac)
                            ForEach(section.lines.indices, id: \.self) { j in
                                HStack(alignment: .top, spacing: 8) {
                                    Text("•").foregroundColor(lilac)
                                    Text(section.lines[j])
                                        .foregroundColor(cream)
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                                .font(.system(size: 13, weight: .medium, design: .rounded))
                            }
                        }
                        .padding(14)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(RoundedRectangle(cornerRadius: 14).fill(plumLight))
                    }
                    if firstTime {
                        Text("You can see this again any time with the ⓘ button at the top of the game.")
                            .font(.system(size: 12, weight: .medium, design: .rounded))
                            .foregroundColor(lilac)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .padding(.horizontal, 22)
            }

            Button(action: onDone) {
                Text(firstTime ? "Let's play!" : "Got it")
                    .font(.system(size: 15, weight: .bold, design: .rounded))
                    .frame(maxWidth: .infinity).padding(.vertical, 11)
                    .foregroundColor(plum)
                    .background(RoundedRectangle(cornerRadius: 12).fill(cream))
                    .contentShape(RoundedRectangle(cornerRadius: 12))
            }
            .buttonStyle(.plain)
            .keyboardShortcut(.defaultAction)
            .padding(.horizontal, 22)
            .padding(.bottom, 22)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(plum)
    }
}

/// The small ⓘ button shown next to a game's score. Click it for the How to play card.
enum GameInfoButton {
    static let radius: CGFloat = 13

    static func make() -> SKNode {
        let node = SKNode()
        let circle = SKShapeNode(circleOfRadius: radius)
        circle.fillColor = NSColor(white: 0, alpha: 0.35)
        circle.strokeColor = NSColor(white: 1, alpha: 0.9)
        circle.lineWidth = 1.8
        node.addChild(circle)
        let i = SKLabelNode(text: "i")
        i.fontName = "Georgia-BoldItalic"
        i.fontSize = 17
        i.fontColor = .white
        i.verticalAlignmentMode = .center
        i.horizontalAlignmentMode = .center
        i.position = CGPoint(x: 0, y: -1)
        node.addChild(i)
        return node
    }
}
