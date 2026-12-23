import AppKit
import CryptoKit

/// Anonymous usage counts, sent to TelemetryDeck so we can see how Nook is adopted:
/// how many Macs open it, whether people come back, and which features they use.
///
/// What is sent: the name of what happened (for example "Game.started"), a few details about
/// it (which game, which built-in wallpaper), the Nook and macOS versions, and a random ID made
/// on this Mac the first time Nook runs (hashed before it leaves the Mac). Never names, emails,
/// file names, photos, screen contents or anything typed.
///
/// People can switch it off any time with "Share Anonymous Usage Stats" in the menu.
final class Analytics {
    static let shared = Analytics()

    private let appID = "06ECDFA6-A79E-4CA9-95AF-D58E851EF83B"
    private let endpoint = URL(string: "https://nom.telemetrydeck.com/v2/namespace/com.jyotistudio/")!

    private let defaults = UserDefaults.standard
    private let sessionID = UUID().uuidString
    private var queue: [[String: Any]] = []
    private var flushTimer: Timer?
    private var heartbeat: Timer?

    var isEnabled: Bool {
        get { !defaults.bool(forKey: "analyticsOff") }
        set {
            if !newValue { send("Analytics.turnedOff"); flush() }   // the last thing it sends
            defaults.set(!newValue, forKey: "analyticsOff")
            if newValue { send("Analytics.turnedOn") }
        }
    }

    /// A random ID for this Mac, made once. It says nothing about who you are.
    private lazy var clientUser: String = {
        let key = "analyticsInstallID"
        let id = defaults.string(forKey: key) ?? {
            let new = UUID().uuidString
            defaults.set(new, forKey: key)
            return new
        }()
        return SHA256.hash(data: Data(id.utf8)).map { String(format: "%02x", $0) }.joined()
    }()

    /// The developer's own use isn't counted as a real user. Signals are marked as test when Nook
    /// runs from a build folder (not Applications), or on a Mac set up as a test Mac with:
    ///     defaults write app.nook.Nook analyticsTestMode -bool YES
    private lazy var isTestMode: Bool = {
        defaults.bool(forKey: "analyticsTestMode") || !Bundle.main.bundlePath.hasPrefix("/Applications")
    }()

    // MARK: - Lifecycle

    func start() {
        let firstLaunch = !defaults.bool(forKey: "analyticsLaunchedBefore")
        defaults.set(true, forKey: "analyticsLaunchedBefore")
        if firstLaunch { send("Nook.firstLaunch") }          // activation
        send("Nook.launched", ["isFirstLaunch": firstLaunch ? "true" : "false"])
        flush()

        // Send in small batches once a minute, so Nook isn't busy on the network.
        flushTimer = Timer.scheduledTimer(withTimeInterval: 60, repeats: true) { [weak self] _ in self?.flush() }
        // Every 30 minutes Nook is open counts as "still running", for time-in-use and daily actives.
        heartbeat = Timer.scheduledTimer(withTimeInterval: 30 * 60, repeats: true) { [weak self] _ in
            self?.send("Nook.stillRunning")
        }
    }

    func stop() {
        send("Nook.quit")
        flush(waitUpTo: 1.5)
    }

    // MARK: - Events

    /// Records something that happened. Detail values are short labels, never personal data.
    func send(_ type: String, _ details: [String: String] = [:]) {
        guard isEnabled else { return }
        var payload = details
        let info = Bundle.main.infoDictionary
        let os = ProcessInfo.processInfo.operatingSystemVersion
        payload["TelemetryDeck.AppInfo.version"] = info?["CFBundleShortVersionString"] as? String ?? "?"
        payload["TelemetryDeck.AppInfo.buildNumber"] = info?["CFBundleVersion"] as? String ?? "?"
        payload["TelemetryDeck.Device.platform"] = "macOS"
        payload["TelemetryDeck.Device.operatingSystem"] = "macOS"
        payload["TelemetryDeck.Device.systemVersion"] = "\(os.majorVersion).\(os.minorVersion).\(os.patchVersion)"
        payload["TelemetryDeck.Device.systemMajorVersion"] = "\(os.majorVersion)"
        payload["TelemetryDeck.Device.architecture"] = Analytics.architecture
        payload["TelemetryDeck.UserPreference.language"] = Locale.current.language.languageCode?.identifier ?? "?"

        let signal: [String: Any] = [
            "appID": appID,
            "clientUser": clientUser,
            "sessionID": sessionID,
            "type": type,
            "isTestMode": isTestMode,   // test signals are kept out of the real numbers
            "payload": payload,
        ]
        let enqueue = { self.queue.append(signal) }
        if Thread.isMainThread { enqueue() } else { DispatchQueue.main.async(execute: enqueue) }
    }

    /// The first time someone does one of the things Nook is for (picks a wallpaper, adds a
    /// decoration or plays a game), counted once per Mac: the "aha" moment.
    func reachedAha(via what: String) {
        guard !defaults.bool(forKey: "analyticsAhaSent") else { return }
        defaults.set(true, forKey: "analyticsAhaSent")
        send("Nook.ahaMoment", ["via": what])
    }

    // MARK: - Sending

    private func flush(waitUpTo seconds: TimeInterval = 0) {
        guard !queue.isEmpty else { return }
        let batch = queue
        queue.removeAll()
        guard let body = try? JSONSerialization.data(withJSONObject: batch) else { return }
        var request = URLRequest(url: endpoint)
        request.httpMethod = "POST"
        request.setValue("application/json; charset=utf-8", forHTTPHeaderField: "Content-Type")
        request.httpBody = body
        request.timeoutInterval = 15

        let done = DispatchSemaphore(value: 0)
        URLSession.shared.dataTask(with: request) { [weak self] _, response, error in
            let ok = (response as? HTTPURLResponse).map { (200..<300).contains($0.statusCode) } ?? false
            if !ok, error != nil {
                // Offline: keep them for the next try (up to a few hundred, so it never grows big).
                DispatchQueue.main.async {
                    guard let self else { return }
                    self.queue = Array((batch + self.queue).suffix(300))
                }
            }
            done.signal()
        }.resume()
        if seconds > 0 { _ = done.wait(timeout: .now() + seconds) }
    }

    private static var architecture: String {
        var info = utsname()
        uname(&info)
        return withUnsafePointer(to: &info.machine) {
            $0.withMemoryRebound(to: CChar.self, capacity: 1) { String(cString: $0) }
        }
    }
}
