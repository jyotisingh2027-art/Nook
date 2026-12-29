import AppKit
import AVFoundation

/// Applies wallpapers to every screen, remembers the user's original wallpaper so it can be
/// restored, and keeps Nook's wallpaper in place when you switch Spaces.
/// Setting the desktop picture needs no permission.
final class WallpaperManager {
    static let shared = WallpaperManager()
    static let didChange = Notification.Name("NookWallpaperDidChange")

    private let defaults = UserDefaults.standard
    private var video: VideoWallpaper?

    /// The wallpaper Nook is currently showing, if any.
    var currentID: String? {
        get { defaults.string(forKey: "wallpaperID") }
        set { defaults.set(newValue, forKey: "wallpaperID") }
    }

    private var originals: [String: String] {
        get { defaults.dictionary(forKey: "originalWallpapers") as? [String: String] ?? [:] }
        set { defaults.set(newValue, forKey: "originalWallpapers") }
    }

    /// True once you've asked for your own wallpaper back: other Spaces still showing Nook's
    /// picture are put right as you visit them (macOS only lets an app change the visible one).
    private var isRestored: Bool {
        get { defaults.bool(forKey: "wallpaperRestored") }
        set { defaults.set(newValue, forKey: "wallpaperRestored") }
    }

    /// Whether there is anything of Nook's to take off the desktop.
    var canRestore: Bool {
        currentID != nil || NSScreen.screens.contains { isNooks(NSWorkspace.shared.desktopImageURL(for: $0)) }
    }

    /// Nook's own pictures must never be remembered as "your original".
    private func isNooks(_ url: URL?) -> Bool {
        guard let path = url?.standardizedFileURL.path else { return false }
        return path.hasPrefix(WallpaperLibrary.supportFolder.standardizedFileURL.path + "/") || path.contains("/Nook.app/")
    }

    /// The picture that was there before Nook, or the Mac's standard one if it has since gone.
    private func originalURL(for screen: NSScreen) -> URL {
        let saved = originals
        let usable = ([saved[key(for: screen)]].compactMap { $0 } + saved.values.sorted())
            .map { URL(fileURLWithPath: $0) }
            .first { !isNooks($0) && FileManager.default.fileExists(atPath: $0.path) }
        return (usable ?? URL(fileURLWithPath: "/System/Library/CoreServices/DefaultDesktop.heic")).resolvingSymlinksInPath()
    }

    private func putBackOriginals() {
        for screen in NSScreen.screens where isNooks(NSWorkspace.shared.desktopImageURL(for: screen)) {
            try? NSWorkspace.shared.setDesktopImageURL(originalURL(for: screen), for: screen, options: [:])
        }
    }

    /// A wallpaper being tried out from the picker: shown on the desktop but not applied until
    /// you click Apply. Closing the picker puts back what was there before.
    private(set) var previewID: String?
    private var beforePreview: [String: URL] = [:]

    func preview(_ w: Wallpaper) {
        if previewID == nil {
            beforePreview = desktopPictures()
            video?.stop()          // a moving wallpaper would hide the preview
            video = nil
        }
        previewID = w.id
        guard let url = stillImageURL(for: w) else { return }
        for screen in NSScreen.screens { setDesktop(url, on: screen) }
    }

    /// Ends a try-out without applying it: the previous wallpaper comes back.
    func endPreview() {
        guard previewID != nil else { return }
        previewID = nil
        for screen in NSScreen.screens {
            guard let url = beforePreview[key(for: screen)] else { continue }
            // Nook's own copy may have been tidied away during the try-out; it is put back below.
            if !isNooks(url) { setDesktop(url, on: screen) }
        }
        beforePreview = [:]
        if currentID == nil { putBackOriginals() } else { reapplyIfNeeded(force: true) }
        if let id = currentID, let w = WallpaperLibrary.shared.wallpaper(id: id), w.kind == .video { startVideo(w) }
    }

    private func setDesktop(_ url: URL, on screen: NSScreen) {
        let options: [NSWorkspace.DesktopImageOptionKey: Any] = [
            .imageScaling: NSImageScaling.scaleProportionallyUpOrDown.rawValue,
            .allowClipping: true
        ]
        try? NSWorkspace.shared.setDesktopImageURL(url, for: screen, options: options)
    }

    /// Wallpapers that have been applied at least once, most recent first.
    var recentIDs: [String] {
        get { (defaults.stringArray(forKey: "recentWallpapers") ?? []).filter { WallpaperLibrary.shared.wallpaper(id: $0) != nil } }
        set { defaults.set(Array(newValue.prefix(30)), forKey: "recentWallpapers") }
    }

    func start() {
        let ws = NSWorkspace.shared.notificationCenter
        ws.addObserver(forName: NSWorkspace.activeSpaceDidChangeNotification, object: nil, queue: .main) { [weak self] _ in
            self?.reapplyIfNeeded()
        }
        NotificationCenter.default.addObserver(forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main) { [weak self] _ in
            DispatchQueue.main.asyncAfter(deadline: .now() + 1) { self?.reapplyIfNeeded() }
        }
        // Restore the moving wallpaper after a restart.
        if let id = currentID, let w = WallpaperLibrary.shared.wallpaper(id: id) {
            if w.kind == .video { startVideo(w) }
        }
        reapplyIfNeeded()
    }

    func apply(_ w: Wallpaper) {
        // Applying the one being tried out: it stays, and "before" is what to restore later.
        if previewID != nil {
            previewID = nil
            if currentID == nil { rememberOriginals(beforePreview) }
            beforePreview = [:]
        } else if currentID == nil {
            rememberOriginals(desktopPictures())
        }
        isRestored = false
        video?.stop()
        video = nil
        currentID = w.id
        // Built-in wallpapers are named; your own photos are only counted, never named.
        Analytics.shared.send("Wallpaper.applied", ["wallpaper": w.isCustom ? "own" : w.id, "kind": w.kind.rawValue])
        Analytics.shared.reachedAha(via: "wallpaper")
        recentIDs = [w.id] + recentIDs.filter { $0 != w.id }
        if w.kind == .video { startVideo(w) }
        reapplyIfNeeded(force: true)
        NotificationCenter.default.post(name: WallpaperManager.didChange, object: self)
    }

    func restoreOriginal() {
        previewID = nil
        beforePreview = [:]
        video?.stop()
        video = nil
        currentID = nil
        isRestored = true
        putBackOriginals()
        NotificationCenter.default.post(name: WallpaperManager.didChange, object: self)
    }

    /// Dev check on the real desktop (`Nook --test-wallpaper`): tries, applies and restores, then
    /// leaves the original in place. Needs at least two built-in pictures.
    func selfTest() {
        func wait() { RunLoop.main.run(until: Date().addingTimeInterval(1.5)) }
        func now() -> String { NSScreen.screens.map { NSWorkspace.shared.desktopImageURL(for: $0)?.lastPathComponent ?? "?" }.joined(separator: ", ") }
        func report(_ step: String, nooks: Bool) {
            wait()
            let ok = NSScreen.screens.allSatisfy { isNooks(NSWorkspace.shared.desktopImageURL(for: $0)) == nooks }
            print(ok ? "ok  " : "FAIL", step, "->", now(), "| saved:", originals.values.sorted(), "| can restore:", canRestore)
        }
        let pics = WallpaperLibrary.shared.all.filter { $0.kind == .image && !$0.isCustom }
        let recent = recentIDs
        print("start:", now(), "| can restore:", canRestore)
        restoreOriginal(); report("restore", nooks: false)
        apply(pics[0]); report("apply", nooks: true)
        apply(pics[1]); report("apply another", nooks: true)
        preview(pics[0]); wait(); endPreview(); report("try one, close without applying", nooks: true)
        print(currentID == pics[1].id && now().contains(pics[1].id) ? "ok  " : "FAIL", "the applied one came back")
        restoreOriginal(); report("restore", nooks: false)
        preview(pics[0]); report("try", nooks: true)
        endPreview(); report("close without applying", nooks: false)
        preview(pics[0]); wait(); apply(pics[0]); report("try, then apply", nooks: true)
        restoreOriginal(); report("restore again", nooks: false)
        recentIDs = recent
    }

    // MARK: - Internals

    private func key(for screen: NSScreen) -> String {
        let n = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber
        return n.map { "\($0)" } ?? screen.localizedName
    }

    private func desktopPictures() -> [String: URL] {
        var found: [String: URL] = [:]
        for screen in NSScreen.screens {
            if let url = NSWorkspace.shared.desktopImageURL(for: screen) { found[key(for: screen)] = url }
        }
        return found
    }

    /// Notes your own pictures, keeping what was saved earlier for screens already showing Nook's.
    private func rememberOriginals(_ pictures: [String: URL]) {
        for (screen, url) in pictures where !isNooks(url) { originals[screen] = url.path }
    }

    /// The still image to use as the desktop picture (for videos, a frame from the video).
    private func stillImageURL(for w: Wallpaper) -> URL? {
        if w.kind == .image { return appliedCopy(of: w) }
        let folder = WallpaperLibrary.supportFolder.appendingPathComponent("Video Stills", isDirectory: true)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let still = folder.appendingPathComponent(w.id.replacingOccurrences(of: "/", with: "_") + ".jpg")
        if FileManager.default.fileExists(atPath: still.path) { return still }
        let gen = AVAssetImageGenerator(asset: AVURLAsset(url: w.url))
        gen.appliesPreferredTrackTransform = true
        guard let cg = try? gen.copyCGImage(at: CMTime(seconds: 0.5, preferredTimescale: 600), actualTime: nil),
              let data = NSBitmapImageRep(cgImage: cg).representation(using: .jpeg, properties: [.compressionFactor: 0.9]) else { return nil }
        try? data.write(to: still)
        return still
    }

    /// macOS remembers desktop pictures by file location, so an updated image at the same place can
    /// keep showing the old version. Nook applies a copy whose name changes whenever the image changes.
    private func appliedCopy(of w: Wallpaper) -> URL {
        let folder = WallpaperLibrary.supportFolder.appendingPathComponent("Applied", isDirectory: true)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let attrs = try? FileManager.default.attributesOfItem(atPath: w.url.path)
        let size = (attrs?[.size] as? NSNumber)?.intValue ?? 0
        let stamp = Int((attrs?[.modificationDate] as? Date)?.timeIntervalSince1970 ?? 0)
        let safeID = w.id.replacingOccurrences(of: "/", with: "_")
        let dest = folder.appendingPathComponent("\(safeID)-\(size)-\(stamp).\(w.url.pathExtension)")
        if !FileManager.default.fileExists(atPath: dest.path) {
            // Remove older copies of anything except the new one.
            for old in (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? [] {
                try? FileManager.default.removeItem(at: old)
            }
            guard (try? FileManager.default.copyItem(at: w.url, to: dest)) != nil else { return w.url }
        }
        return dest
    }

    private func reapplyIfNeeded(force: Bool = false) {
        if previewID == nil, currentID == nil {
            if isRestored { putBackOriginals() }
            return
        }
        guard let id = previewID ?? currentID, let w = WallpaperLibrary.shared.wallpaper(id: id), let url = stillImageURL(for: w) else { return }
        let options: [NSWorkspace.DesktopImageOptionKey: Any] = [
            .imageScaling: NSImageScaling.scaleProportionallyUpOrDown.rawValue,
            .allowClipping: true
        ]
        for screen in NSScreen.screens {
            if !force, NSWorkspace.shared.desktopImageURL(for: screen)?.standardizedFileURL == url.standardizedFileURL { continue }
            try? NSWorkspace.shared.setDesktopImageURL(url, for: screen, options: options)
        }
    }

    private func startVideo(_ w: Wallpaper) {
        video?.stop()
        video = VideoWallpaper(url: w.url)
    }
}
