import AppKit
import CoreImage
import SwiftUI
import UniformTypeIdentifiers

/// Everything that happens on one visit to the booth.
final class BoothModel: ObservableObject {
    /// outside → walk in → home screen → layout → camera (or your own photos) → pick → decorate → print → keep it. Plus the album.
    enum Stage { case outside, home, layout, shooting, picking, decorating, printing, done, album }

    @Published private(set) var stage: Stage = .outside
    @Published var layout: BoothLayout = .strip4
    @Published var uploading = false
    @Published var filter: BoothFilter = .softGlow { didSet { camera.filter = filter; refreshStrip() } }
    @Published var backdropID: String? { didSet { camera.backdrop = Backdrop.find(backdropID) } }
    @Published var snowOn = false
    @Published private(set) var shots: [BoothShot] = []
    @Published var picked: [UUID] = [] { didSet { refreshStrip() } }
    @Published var frameColor: FrameColor = .cream { didSet { refreshStrip() } }
    @Published var frameStyle: FrameStyle = .plain { didSet { refreshStrip() } }
    @Published var showDate = true { didSet { refreshStrip() } }
    @Published private(set) var countdown: Int?
    @Published private(set) var flash = false
    @Published private(set) var isShooting = false
    @Published private(set) var shotNumber = 0
    @Published private(set) var batchSize = 0
    /// How many photos the Start button takes next (all of them, or one more).
    @Published private(set) var nextBatch = 0
    @Published private(set) var stripImage: CGImage?
    @Published var message: String?
    @Published private(set) var lastSaved: URL?
    @Published private(set) var inAlbum = false
    @Published private(set) var busy = false

    let board = DecorBoard(size: CGSize(width: 100, height: 100))
    let camera = BoothCamera()
    let snow = BoothSnow()
    let album = AlbumStore.shared
    private(set) lazy var world = BoothWorld()
    private var worldMade = false

    private var shootTask: Task<Void, Never>?
    private let ci = CIContext(options: [.cacheIntermediates: false])
    private var masks: [UUID: CIImage] = [:]
    private var nobody: Set<UUID> = []
    private var cache: [String: CGImage] = [:]
    private var printed: CGImage?

    init() { camera.filter = filter }

    // MARK: Moving between screens

    func walkUp() {
        stage = .outside
        worldMade = true
        world.walkIn { [weak self] in self?.arrived() }
    }
    func skipWalk() {
        guard stage == .outside else { return }
        world.skipWalk()
        arrived()
    }
    private func arrived() { if stage == .outside { stage = .home } }

    func goHome() {
        stopEverything()
        forgetPhotos()
        if worldMade { world.backToScreen() } else { worldMade = true; world.skipWalk() }
        stage = .home
    }
    func start(uploading up: Bool) { uploading = up; filter = up ? .natural : .softGlow; stage = .layout }

    func confirmLayout() {
        if !shots.isEmpty {     // only the layout changed: keep the photos
            picked = Array(picked.prefix(layout.count))
            board.clear()
            finishAdding()
            return
        }
        if uploading { choosePhotos() } else { nextBatch = layout.shots; openCamera() }
    }
    private func openCamera() {
        stage = .shooting
        world.setLensGlow(true)
        camera.start()
    }
    func backFromCamera() {
        stopEverything()
        stage = shots.isEmpty ? .layout : .picking
    }
    func takeOneMore() { nextBatch = 1; openCamera() }
    func retakeAll() { forgetPhotos(); nextBatch = layout.shots; openCamera() }
    func changeLayout() { stage = .layout }

    func goDecorate() {
        guard !picked.isEmpty else { return }
        stage = .decorating
        board.size = StripRenderer.size(for: StripRenderer.spec(for: layout))
        refreshStrip()
    }
    func backToPicking() { board.penOn = false; stage = .picking }

    func openAlbum() { stopEverything(); board.penOn = false; stage = .album }
    func closeAlbum() { album.save(); goHome() }

    /// The window closed: camera off, photos you didn't keep are forgotten.
    func leave() {
        stopEverything()
        album.save()
        if worldMade { world.pause() }
        forgetPhotos()
        stage = .outside
    }

    private func stopEverything() {
        shootTask?.cancel(); shootTask = nil
        isShooting = false; countdown = nil; flash = false
        camera.stop()
        if worldMade { world.setLensGlow(false) }
    }

    private func forgetPhotos() {
        shots = []; picked = []; masks = [:]; nobody = []; cache = [:]
        board.clear()
        message = nil; lastSaved = nil; printed = nil; inAlbum = false
    }

    // MARK: Taking photos

    func startCountdown() {
        guard !isShooting, camera.state == .running, nextBatch > 0 else { return }
        let count = nextBatch
        isShooting = true
        batchSize = count
        shootTask = Task { @MainActor [weak self] in
            for i in 0..<count {
                self?.shotNumber = i + 1
                for c in stride(from: 3, through: 1, by: -1) {
                    self?.countdown = c
                    try? await Task.sleep(nanoseconds: 900_000_000)
                    if Task.isCancelled { return }
                }
                guard let self else { return }
                self.countdown = nil
                if let raw = self.camera.snapshot() {
                    self.shots.append(BoothShot(raw: raw, backdrop: self.backdropID, time: Date().timeIntervalSince(Cutout.clock), snow: self.snowOn))
                }
                self.flash = true
                try? await Task.sleep(nanoseconds: 160_000_000)
                self.flash = false
                try? await Task.sleep(nanoseconds: 650_000_000)
                if Task.isCancelled { return }
            }
            guard let self else { return }
            self.stopEverything()
            self.nextBatch = 0
            self.finishAdding()
        }
    }

    /// Your own photos from the Mac.
    func choosePhotos() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.image]
        panel.allowsMultipleSelection = true
        panel.message = "Choose up to \(max(1, 12 - shots.count)) photos"
        panel.prompt = "Use these"
        guard panel.runModal() == .OK else { return }
        addPhotos(panel.urls)
    }
    func addPhotos(_ urls: [URL]) {
        let images = urls.prefix(max(0, 12 - shots.count)).compactMap(Cutout.open)
        guard !images.isEmpty else { message = "Nook couldn't open that picture. Try a JPG, PNG or HEIC."; return }
        shots += images.map { BoothShot(raw: $0) }
        message = nil
        Analytics.shared.send("PhotoBooth.uploaded")
        finishAdding()
    }

    private func finishAdding() {
        // Pick the first ones for you; click to change.
        for s in shots where !picked.contains(s.id) && picked.count < layout.count { picked.append(s.id) }
        stage = .picking
        prepareMasks()
    }

    /// Cuts people out carefully, in the background, for photos that have a backdrop.
    private func prepareMasks() {
        let todo = shots.filter { $0.backdrop != nil && masks[$0.id] == nil && !nobody.contains($0.id) }
        guard !todo.isEmpty else { busy = false; cache = [:]; refreshStrip(); objectWillChange.send(); return }
        busy = true
        DispatchQueue.global(qos: .userInitiated).async {
            let made = todo.map { ($0.id, Cutout.fineMask(of: $0.raw)) }
            DispatchQueue.main.async { [weak self] in
                guard let self else { return }
                for (id, m) in made { if let m { self.masks[id] = m } else { self.nobody.insert(id) } }
                self.busy = false
                self.cache = [:]
                if made.contains(where: { $0.1 == nil }) { self.message = "Nook couldn't find a person in one of the photos, so it kept its own background." }
                self.refreshStrip()
                self.objectWillChange.send()
            }
        }
    }

    /// Changes the wall behind every photo, even after they're taken.
    func setBackdrop(_ id: String?) {
        backdropID = id
        guard !shots.isEmpty else { return }
        for i in shots.indices { shots[i].backdrop = id }
        message = nil
        prepareMasks()
    }

    // MARK: Drawing the photos

    /// A finished photo: person, backdrop, filter and snow, at a moment in time.
    func finished(_ s: BoothShot, plus dt: Double = 0) -> CGImage {
        var img = CIImage(cgImage: s.raw)
        let box = img.extent
        if let wall = Backdrop.find(s.backdrop), let mask = masks[s.id] {
            img = Cutout.blend(img, mask, wall.frame(at: s.time + dt))
        }
        let out = ci.createCGImage(filter.apply(img), from: box) ?? s.raw
        return s.snow ? snow.bake(into: out, at: s.time + dt) : out
    }
    func filtered(_ s: BoothShot) -> CGImage {
        let key = "\(s.id)-\(filter.rawValue)-\(s.backdrop ?? "")"
        if let c = cache[key] { return c }
        let img = finished(s)
        cache[key] = img
        return img
    }

    /// The picked photos. If there are fewer than the layout needs, they repeat to fill it.
    private var strip: [BoothShot] {
        let p = picked.compactMap { id in shots.first { $0.id == id } }
        return p.isEmpty ? [] : (0..<layout.count).map { p[$0 % p.count] }
    }

    func togglePick(_ id: UUID) {
        if let i = picked.firstIndex(of: id) { picked.remove(at: i) }
        else if picked.count < layout.count { picked.append(id) }
        else { picked[picked.count - 1] = id }      // full: swap out the last one
    }
    func removeShot(_ id: UUID) {
        shots.removeAll { $0.id == id }
        picked.removeAll { $0 == id }
    }

    func refreshStrip() {
        guard stage == .decorating else { return }
        stripImage = render(decor: nil)
    }
    private func render(decor: DecorBoard?) -> CGImage? {
        StripRenderer.render(layout: layout, photos: strip.map { filtered($0) }, style: frameStyle, frame: frameColor, date: showDate ? Date() : nil, decor: decor)
    }

    /// Delete key: removes the selected sticker or text.
    func removeSelected() -> Bool {
        switch stage {
        case .decorating: return board.removeSelected()
        case .album: return album.active?.removeSelected() ?? false
        default: return false
        }
    }

    // MARK: Printing and keeping

    func printStrip() {
        guard !busy, let image = render(decor: board) else { return }
        board.selected = nil; board.penOn = false
        printed = image; inAlbum = false; message = nil; lastSaved = nil
        stage = .printing
        world.printStrip(image) { [weak self] in if self?.stage == .printing { self?.stage = .done } }
    }
    func backToDecorating() { world.backToScreen(); stage = .decorating; refreshStrip() }

    func downloadPhoto() {
        guard let printed else { return }
        saved(BoothSaver.nextURL(ext: "png"), kind: "photo") { BoothSaver.writePNG(printed, to: $0) }
    }

    /// The photos one after another; backdrops and snow keep moving.
    func downloadGIF() {
        let moving = strip.contains { ($0.backdrop != nil && masks[$0.id] != nil) || $0.snow }
        let list = strip, style = frameStyle, color = frameColor, date = showDate ? Date() : nil
        busy = true; message = "Making your moving picture…"
        DispatchQueue.global(qos: .userInitiated).async { [self] in
            let frames = list.flatMap { s in
                (0..<(moving ? 8 : 1)).compactMap { k in StripRenderer.gifFrame(photo: finished(s, plus: Double(k) * 0.12), style: style, frame: color, date: date) }
            }
            let url = BoothSaver.nextURL(ext: "gif")
            let ok = !frames.isEmpty && BoothSaver.writeGIF(frames, delay: moving ? 0.12 : 0.6, to: url)
            DispatchQueue.main.async { self.busy = false; self.saved(url, kind: "gif") { _ in ok } }
        }
    }

    private func saved(_ url: URL, kind: String, _ write: (URL) -> Bool) {
        if write(url) {
            lastSaved = url
            message = "Saved in your Downloads folder."
            Analytics.shared.send("PhotoBooth.saved", ["kind": kind, "layout": layout.rawValue, "filter": filter.rawValue, "backdrop": backdropID ?? "none"])
        } else {
            message = "Couldn't save to Downloads. Allow Nook under System Settings → Privacy & Security → Files and Folders."
        }
    }

    func addToAlbum() {
        guard let printed, !inAlbum else { return }
        guard album.addPage(with: printed) else { message = "Couldn't save the page. Is your Mac's disk full?"; return }
        inAlbum = true
        Analytics.shared.send("Album.pageAdded")
        openAlbum()
    }

    func showInFinder() { if let lastSaved { NSWorkspace.shared.activateFileViewerSelecting([lastSaved]) } }

    /// Developer previews only.
    func preview(_ s: Stage, photos: [CGImage] = []) {
        if !photos.isEmpty { shots = photos.map { BoothShot(raw: $0, time: 2) }; picked = shots.prefix(layout.count).map(\.id) }
        stage = s
        if s == .decorating { goDecorate() }
    }
}
