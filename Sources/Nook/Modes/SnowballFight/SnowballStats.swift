import Foundation

/// Score, lives and running totals for Snowball Fight. Totals are saved on this Mac only.
final class SnowballStats {
    static let shared = SnowballStats()
    /// Posted (with a `GameResult` as the object) when the last life is lost.
    static let gameOver = Notification.Name("NookSnowballGameOver")
    static let maxLives = 5

    /// Points for knocking a snowman over. Each bonk in a row is worth 5 more, up to 30.
    static func bonkPoints(streak: Int) -> Int { min(30, 10 + 5 * max(0, streak - 1)) }
    /// Points for swatting an incoming snowball away.
    static let blockPoints = 5

    /// How one game went, for the Game Over card.
    struct GameResult {
        let score: Int
        let bestGame: Int
        let isNewBest: Bool
        let bestStreak: Int
        let bonked: Int
        let blocked: Int
        let splats: Int
        let seconds: Int
        let allTimeBonked: Int
    }

    private let defaults = UserDefaults.standard

    // MARK: This game (not saved; a new game starts fresh)

    private(set) var inGame = false
    private(set) var score = 0
    private(set) var lives = SnowballStats.maxLives
    /// Snowmen bonked in a row without taking a splat.
    private(set) var streak = 0
    private(set) var gameStreakBest = 0
    private(set) var gameBonked = 0
    private(set) var gameBlocked = 0
    private(set) var gameSplats = 0
    private var gameStart = Date()

    func startGame() {
        inGame = true
        score = 0
        lives = Self.maxLives
        streak = 0
        gameStreakBest = 0
        gameBonked = 0
        gameBlocked = 0
        gameSplats = 0
        gameStart = Date()
    }

    /// Leaving the game early (switching mode) ends it quietly, without a Game Over card.
    func abandonGame() { inGame = false }

    /// Ending the game yourself (Play Game → End Game) shows the same score card.
    func endGame() -> GameResult? {
        guard inGame else { return nil }
        return finish()
    }

    private func finish() -> GameResult {
        inGame = false
        let newBest = score > bestGame
        if newBest { bestGame = score }
        if gameStreakBest > bestStreak { bestStreak = gameStreakBest }
        return GameResult(score: score, bestGame: bestGame, isNewBest: newBest && score > 0,
                          bestStreak: gameStreakBest, bonked: gameBonked, blocked: gameBlocked,
                          splats: gameSplats, seconds: Int(Date().timeIntervalSince(gameStart)),
                          allTimeBonked: bonked)
    }

    // MARK: Saved totals

    /// Highest score in a single game.
    private(set) var bestGame: Int {
        get { defaults.integer(forKey: "snowballBestGame") }
        set { defaults.set(newValue, forKey: "snowballBestGame") }
    }

    /// Longest run of bonks without being hit, in any game.
    private(set) var bestStreak: Int {
        get { defaults.integer(forKey: "snowballBestStreak") }
        set { defaults.set(newValue, forKey: "snowballBestStreak") }
    }

    /// Snowmen you knocked over.
    private(set) var bonked: Int {
        get { defaults.integer(forKey: "snowmenBonked") }
        set { defaults.set(newValue, forKey: "snowmenBonked") }
    }

    /// Incoming snowballs you clicked away before they hit.
    private(set) var blocked: Int {
        get { defaults.integer(forKey: "snowballsBlocked") }
        set { defaults.set(newValue, forKey: "snowballsBlocked") }
    }

    /// Snowballs that splatted on your screen.
    private(set) var splatted: Int {
        get { defaults.integer(forKey: "snowballsTaken") }
        set { defaults.set(newValue, forKey: "snowballsTaken") }
    }

    // MARK: Recording

    /// Records a bonk and returns the points it earned.
    @discardableResult
    func recordBonk() -> Int {
        bonked += 1
        streak += 1
        let points = Self.bonkPoints(streak: streak)
        if inGame {
            score += points
            gameBonked += 1
            gameStreakBest = max(gameStreakBest, streak)
        }
        return points
    }

    /// Records a block and returns the points it earned.
    @discardableResult
    func recordBlock() -> Int {
        blocked += 1
        if inGame {
            score += Self.blockPoints
            gameBlocked += 1
        }
        return Self.blockPoints
    }

    /// A snowball hit the screen: the streak ends and it costs a life.
    func recordSplat() {
        splatted += 1
        streak = 0
        guard inGame else { return }
        gameSplats += 1
        lives = max(0, lives - 1)
        guard lives == 0 else { return }
        let result = finish()
        // Announce it after the current frame finishes, so nothing is cleared mid-update.
        DispatchQueue.main.async {
            NotificationCenter.default.post(name: SnowballStats.gameOver, object: result)
        }
    }
}
