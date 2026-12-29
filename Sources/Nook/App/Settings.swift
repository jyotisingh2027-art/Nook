import Foundation

enum SnowAmount: String, CaseIterable {
    case light, medium, heavy

    var title: String {
        switch self {
        case .light: return "Light"
        case .medium: return "Medium"
        case .heavy: return "Heavy"
        }
    }

    /// Multiplier applied to the base number of flakes.
    /// (Medium is what Heavy used to be; Light what Medium used to be; Heavy is a real blizzard.)
    var density: Double {
        switch self {
        case .light: return 3.0
        case .medium: return 5.0
        case .heavy: return 10.0
        }
    }

    /// Multiplier applied to how fast flakes fall.
    var speed: Double {
        switch self {
        case .light: return 2.0
        case .medium: return 2.8
        case .heavy: return 4.2
        }
    }

    /// How quickly snow piles up on windows and the Dock.
    var buildUp: Double {
        switch self {
        case .light: return 1.0
        case .medium: return 1.4
        case .heavy: return 2.0
        }
    }
}

/// How hard it rains in the monsoon.
enum RainAmount: String, CaseIterable {
    case light, medium, heavy

    var title: String {
        switch self {
        case .light: return "Drizzle"
        case .medium: return "Rain"
        case .heavy: return "Downpour"
        }
    }
    /// Drops per million points of screen.
    var density: Double {
        switch self {
        case .light: return 120
        case .medium: return 330
        case .heavy: return 700
        }
    }
    var speed: Double {
        switch self {
        case .light: return 0.8
        case .medium: return 1.1
        case .heavy: return 1.45
        }
    }
}

enum FogAmount: String, CaseIterable {
    case off, low, medium, high

    var title: String {
        switch self {
        case .off: return "Off"
        case .low: return "Low"
        case .medium: return "Medium"
        case .high: return "High"
        }
    }

    /// How thick the fog is, from 0 (none) to 1.
    var level: Double {
        switch self {
        case .off: return 0
        case .low: return 0.33
        case .medium: return 0.66
        case .high: return 1
        }
    }
}

/// The seasons.
enum SeasonChoice: String, CaseIterable {
    case winter, spring, summer, monsoon, autumn

    var title: String { rawValue.capitalized }

    var symbol: String {
        switch self {
        case .winter: return "snowflake"
        case .spring: return "camera.macro"
        case .summer: return "sun.max.fill"
        case .monsoon: return "cloud.rain.fill"
        case .autumn: return "leaf.fill"
        }
    }

    /// What's going on outside, for "Pause …" and "Resume …".
    var weather: String {
        switch self {
        case .monsoon: return "Rain"
        case .spring, .summer, .autumn: return title
        case .winter: return "Snow"
        }
    }
    /// What settles on windows and the Dock.
    var settles: String { self == .summer ? "Sand" : self == .spring ? "Flowers" : self == .autumn ? "Leaves" : weather }

    func make() -> Season {
        switch self {
        case .monsoon: return MonsoonSeason()
        case .summer: return SummerSeason()
        case .spring: return SpringSeason()
        case .autumn: return AutumnSeason()
        case .winter: return WinterSeason()
        }
    }
}

/// Only one mode runs at a time.
enum AppMode: String, CaseIterable {
    case cozy, catchGift, snowballFight, focus

    var title: String {
        switch self {
        case .cozy: return "Cozy"
        case .catchGift: return "Catch the Gift"
        case .snowballFight: return "Snowball Fight"
        case .focus: return "Focus"
        }
    }

    /// Games live under "Play Game" in the menu; the rest under "Mode".
    var isGame: Bool { self == .catchGift || self == .snowballFight }

    /// Modes become available as they are built.
    var isAvailable: Bool { self != .focus }
}

/// User preferences, stored locally on this Mac only.
final class Settings {
    static let shared = Settings()
    static let didChange = Notification.Name("NookSettingsDidChange")

    private let defaults = UserDefaults.standard

    /// The season on the desktop right now.
    var season: SeasonChoice {
        get { SeasonChoice(rawValue: defaults.string(forKey: "season") ?? "") ?? .winter }
        set { defaults.set(newValue.rawValue, forKey: "season"); changed() }
    }

    var rainAmount: RainAmount {
        get { RainAmount(rawValue: defaults.string(forKey: "rainAmount") ?? "") ?? .medium }
        set { defaults.set(newValue.rawValue, forKey: "rainAmount"); changed() }
    }

    var mistAmount: FogAmount {
        get { FogAmount(rawValue: defaults.string(forKey: "mistAmount") ?? "") ?? .off }
        set { defaults.set(newValue.rawValue, forKey: "mistAmount"); changed() }
    }

    var lightningOn: Bool {
        get { !defaults.bool(forKey: "lightningOff") }
        set { defaults.set(!newValue, forKey: "lightningOff"); changed() }
    }

    /// The rainbow stays until it's switched off, with or without rain.
    var rainbowOn: Bool {
        get { defaults.bool(forKey: "rainbowOn") }
        set { defaults.set(newValue, forKey: "rainbowOn"); changed() }
    }

    /// Frogs, ducks, paper boats and the others who come out in the rain.
    var rainVisitorsOn: Bool {
        get { !defaults.bool(forKey: "rainVisitorsOff") }
        set { defaults.set(!newValue, forKey: "rainVisitorsOff"); changed() }
    }

    // Autumn
    var leaves: FogAmount {
        get { FogAmount(rawValue: defaults.string(forKey: "leaves") ?? "") ?? .medium }
        set { defaults.set(newValue.rawValue, forKey: "leaves"); changed() }
    }
    var autumnMist: FogAmount {
        get { FogAmount(rawValue: defaults.string(forKey: "autumnMist") ?? "") ?? .off }
        set { defaults.set(newValue.rawValue, forKey: "autumnMist"); changed() }
    }
    var gustsOn: Bool {
        get { !defaults.bool(forKey: "gustsOff") }
        set { defaults.set(!newValue, forKey: "gustsOff"); changed() }
    }
    var mapleOn: Bool {
        get { !defaults.bool(forKey: "mapleOff") }
        set { defaults.set(!newValue, forKey: "mapleOff"); changed() }
    }
    /// The harvest moon and geese stay until they're switched off, even while autumn is paused.
    var moonOn: Bool {
        get { defaults.bool(forKey: "moonOn") }
        set { defaults.set(newValue, forKey: "moonOn"); changed() }
    }
    /// The squirrel, foxes, owl, mouse and the child who jumps in the leaves.
    var autumnVisitorsOn: Bool {
        get { !defaults.bool(forKey: "autumnVisitorsOff") }
        set { defaults.set(!newValue, forKey: "autumnVisitorsOff"); changed() }
    }

    // Spring
    var petals: FogAmount {
        get { FogAmount(rawValue: defaults.string(forKey: "petals") ?? "") ?? .medium }
        set { defaults.set(newValue.rawValue, forKey: "petals"); changed() }
    }
    var butterflies: FogAmount {
        get { FogAmount(rawValue: defaults.string(forKey: "butterflies") ?? "") ?? .medium }
        set { defaults.set(newValue.rawValue, forKey: "butterflies"); changed() }
    }
    var branchesOn: Bool {
        get { !defaults.bool(forKey: "branchesOff") }
        set { defaults.set(!newValue, forKey: "branchesOff"); changed() }
    }
    /// The hot-air balloons stay until they're switched off, even while spring is paused.
    var balloonsOn: Bool {
        get { defaults.bool(forKey: "balloonsOn") }
        set { defaults.set(newValue, forKey: "balloonsOn"); changed() }
    }
    /// The hen and chicks, lamb, hedgehog, snail and the child who waters the flowers.
    var springVisitorsOn: Bool {
        get { !defaults.bool(forKey: "springVisitorsOff") }
        set { defaults.set(!newValue, forKey: "springVisitorsOff"); changed() }
    }

    // Summer
    var sunshine: FogAmount {
        get { FogAmount(rawValue: defaults.string(forKey: "sunshine") ?? "") ?? .medium }
        set { defaults.set(newValue.rawValue, forKey: "sunshine"); changed() }
    }
    var bubbles: FogAmount {
        get { FogAmount(rawValue: defaults.string(forKey: "bubbles") ?? "") ?? .medium }
        set { defaults.set(newValue.rawValue, forKey: "bubbles"); changed() }
    }
    var wavesOn: Bool {
        get { !defaults.bool(forKey: "wavesOff") }
        set { defaults.set(!newValue, forKey: "wavesOff"); changed() }
    }
    /// The sunset and fireflies stay until they're switched off, even while summer is paused.
    var sunsetOn: Bool {
        get { defaults.bool(forKey: "sunsetOn") }
        set { defaults.set(newValue, forKey: "sunsetOn"); changed() }
    }
    /// Crabs, turtles, flamingos and the others on the beach.
    var beachVisitorsOn: Bool {
        get { !defaults.bool(forKey: "beachVisitorsOff") }
        set { defaults.set(!newValue, forKey: "beachVisitorsOff"); changed() }
    }
    /// Something in this season's sky stays on while the weather is paused: the rainbow, sunset, balloons or moon.
    var skyStaysOn: Bool { (season == .monsoon && rainbowOn) || (season == .summer && sunsetOn) || (season == .spring && balloonsOn) || (season == .autumn && moonOn) }

    var snowAmount: SnowAmount {
        get { SnowAmount(rawValue: defaults.string(forKey: "snowAmount") ?? "") ?? .medium }
        set { defaults.set(newValue.rawValue, forKey: "snowAmount"); changed() }
    }

    var fogAmount: FogAmount {
        get { FogAmount(rawValue: defaults.string(forKey: "fogAmount") ?? "") ?? .off }
        set { defaults.set(newValue.rawValue, forKey: "fogAmount"); changed() }
    }

    var mode: AppMode {
        get { AppMode(rawValue: defaults.string(forKey: "mode") ?? "") ?? .cozy }
        set { gamePaused = false; defaults.set(newValue.rawValue, forKey: "mode"); changed() }
    }

    var isPaused: Bool {
        get { defaults.bool(forKey: "paused") }
        set { defaults.set(newValue, forKey: "paused"); changed() }
    }

    /// Reindeer, bunnies and the snow shoveller who wander by.
    var visitorsOn: Bool {
        get { !defaults.bool(forKey: "visitorsOff") }
        set { defaults.set(!newValue, forKey: "visitorsOff"); changed() }
    }

    /// The current game is paused (not saved: a game never stays paused after Nook restarts).
    var gamePaused = false {
        didSet { if oldValue != gamePaused { changed() } }
    }

    private func changed() {
        NotificationCenter.default.post(name: Settings.didChange, object: self)
    }
}
