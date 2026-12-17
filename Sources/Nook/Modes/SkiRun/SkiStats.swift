import Foundation

/// Best results for Ski Run, saved on this Mac only.
final class SkiStats {
    static let shared = SkiStats()
    private let defaults = UserDefaults.standard

    private(set) var bestScore: Int {
        get { defaults.integer(forKey: "skiBestScore") }
        set { defaults.set(newValue, forKey: "skiBestScore") }
    }

    /// Longest run in metres.
    private(set) var bestDistance: Int {
        get { defaults.integer(forKey: "skiBestDistance") }
        set { defaults.set(newValue, forKey: "skiBestDistance") }
    }

    private(set) var runs: Int {
        get { defaults.integer(forKey: "skiRuns") }
        set { defaults.set(newValue, forKey: "skiRuns") }
    }

    /// Saves a finished run. Returns true if it's a new best score.
    func record(score: Int, metres: Int) -> Bool {
        runs += 1
        if metres > bestDistance { bestDistance = metres }
        guard score > bestScore else { return false }
        bestScore = score
        return score > 0
    }
}
