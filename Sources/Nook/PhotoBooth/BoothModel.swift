import AppKit
import CoreImage
import SwiftUI

// MARK: - Choices

enum BoothLayout: String, CaseIterable, Identifiable {
    case single, strip3, strip4, square4, grid6
    var id: String { rawValue }

    var count: Int {
        switch self {
        case .single: return 1
        case .strip3: return 3
        case .strip4, .square4: return 4
        case .grid6: return 6
        }
    }
    var columns: Int { (self == .square4 || self == .grid6) ? 2 : 1 }
    var rows: Int { count / columns }

    var title: String {
        switch self {
        case .single: return "1 photo"
        case .strip3: return "3 in a strip"
        case .strip4: return "4 in a strip"
        case .square4: return "4 in a square"
        case .grid6: return "6 in a grid"
        }
    }

    /// How many shots the booth takes: a few spares, so you can pick your favourites.
    var shots: Int {
        switch self {
        case .single: return 4
        case .strip3: return 5
        case .strip4, .square4: return 6
        case .grid6: return 8
        }
    }
}

enum BoothFilter: String, CaseIterable, Identifiable {
    case natural, softGlow, mono, warmFilm, coolWinter
    var id: String { rawValue }

    var title: String {
        switch self {
        case .natural: return "Natural"
        case .softGlow: return "Soft glow"
        case .mono: return "Black & white"
        case .warmFilm: return "Warm film"
        case .coolWinter: return "Cool winter"
        }
    }

    func apply(_ image: CIImage) -> CIImage {
        let extent = image.extent
        switch self {
        case .natural:
            return image
        case .softGlow:
            // The bright, smooth look of Korean photo booths.
            let soft = image.applyingFilter("CIColorControls", parameters: [
                kCIInputSaturationKey: 0.9, kCIInputBrightnessKey: 0.05, kCIInputContrastKey: 0.92])
            return soft.applyingFilter("CIBloom", parameters: [
                kCIInputRadiusKey: 10, kCIInputIntensityKey: 0.45]).cropped(to: extent)
        case .mono:
            return image.applyingFilter("CIPhotoEffectMono")
                .applyingFilter("CIColorControls", parameters: [
                    kCIInputContrastKey: 1.12, kCIInputBrightnessKey: 0.02])
        case .warmFilm:
            let warm = image.applyingFilter("CIColorMatrix", parameters: [
                "inputRVector": CIVector(x: 1.08, y: 0, z: 0, w: 0),
                "inputGVector": CIVector(x: 0, y: 1.0, z: 0, w: 0),
                "inputBVector": CIVector(x: 0, y: 0, z: 0.84, w: 0),
                "inputBiasVector": CIVector(x: 0.03, y: 0.015, z: 0, w: 0)])
            return warm.applyingFilter("CIColorControls", parameters: [kCIInputSaturationKey: 0.88])
                .applyingFilter("CIVignette", parameters: [kCIInputIntensityKey: 0.7, kCIInputRadiusKey: 1.6])
                .cropped(to: extent)
        case .coolWinter:
            return image.applyingFilter("CIColorMatrix", parameters: [
                "inputRVector": CIVector(x: 0.93, y: 0, z: 0, w: 0),
                "inputGVector": CIVector(x: 0, y: 0.99, z: 0, w: 0),
                "inputBVector": CIVector(x: 0, y: 0, z: 1.1, w: 0),
                "inputBiasVector": CIVector(x: 0.0, y: 0.015, z: 0.045, w: 0)])
                .applyingFilter("CIColorControls", parameters: [kCIInputBrightnessKey: 0.02])
        }
    }
}

struct FrameColor: Identifiable, Equatable {
    let id: String
    let name: String
    let r: CGFloat, g: CGFloat, b: CGFloat
    let isDark: Bool

    var cgColor: CGColor { CGColor(red: r, green: g, blue: b, alpha: 1) }
    var color: Color { Color(red: r, green: g, blue: b) }
    /// Colour for the logo and date on this frame.
    var inkColor: CGColor {
        isDark ? CGColor(red: 0.98, green: 0.93, blue: 0.85, alpha: 1)
               : CGColor(red: 0.29, green: 0.08, blue: 0.16, alpha: 1)
    }

    static let all: [FrameColor] = [
        FrameColor(id: "cream", name: "Cream", r: 0.953, g: 0.914, b: 0.855, isDark: false),
        FrameColor(id: "plum", name: "Plum", r: 0.17, g: 0.08, b: 0.16, isDark: true),
        FrameColor(id: "lilac", name: "Lilac", r: 0.80, g: 0.70, b: 0.87, isDark: false),
        FrameColor(id: "white", name: "White", r: 1, g: 1, b: 1, isDark: false),
        FrameColor(id: "black", name: "Black", r: 0.11, g: 0.11, b: 0.105, isDark: true),
        FrameColor(id: "pink", name: "Baby pink", r: 0.97, g: 0.83, b: 0.87, isDark: false),
        FrameColor(id: "sky", name: "Sky blue", r: 0.81, g: 0.89, b: 0.96, isDark: false),
        FrameColor(id: "mint", name: "Mint", r: 0.83, g: 0.93, b: 0.87, isDark: false)
    ]
    static var cream: FrameColor { all[0] }
}

// MARK: - Things on the strip

struct BoothShot: Identifiable {
    let id = UUID()
    let image: CGImage   // unfiltered, 4:3, snow already in it if snow was on
}

struct BoothSticker: Identifiable {
    let id = UUID()
    let emoji: String
    var x: CGFloat       // centre, in strip pixels (top-left origin)
    var y: CGFloat
    var size: CGFloat
    var rotation: Double
}

struct BoothStroke: Identifiable {
    let id = UUID()
    var points: [CGPoint]   // strip pixels, top-left origin
    let color: CGColor
    let width: CGFloat
}

/// Snowflakes drifting over the live camera. Where they are depends only on the time,
/// so the flakes you see are exactly the ones that end up in the photo.
struct BoothSnow {
    struct Flake { let x, y, r, speed, sway, phase: CGFloat }
    let flakes: [Flake]

    init(count: Int = 80, maxRadius: CGFloat = 0.011) {
        flakes = (0..<count).map { _ in
            Flake(x: .random(in: 0...1), y: .random(in: 0...1.1), r: .random(in: 0.0025...maxRadius),
                  speed: .random(in: 0.07...0.16), sway: .random(in: 0.004...0.018), phase: .random(in: 0...6.28))
        }
    }

    /// Each flake's centre (0...1 across and down the photo) and radius (as a share of the width).
    func positions(at t: Double) -> [(CGPoint, CGFloat)] {
        let time = CGFloat(t)
        return flakes.map { f in
            let y = (f.y + time * f.speed).truncatingRemainder(dividingBy: 1.1) - 0.05
            let x = f.x + sin(time * 1.3 + f.phase) * f.sway
            return (CGPoint(x: x, y: y), f.r)
        }
    }

    /// Draws the flakes onto a photo and returns the new picture.
    func bake(into image: CGImage, at t: Double) -> CGImage {
        let w = image.width, h = image.height
        guard let ctx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0,
                                  space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return image }
        ctx.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
        ctx.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 0.92))
        for (p, r) in positions(at: t) {
            let radius = r * CGFloat(w)
            let cx = p.x * CGFloat(w), cy = (1 - p.y) * CGFloat(h)
            ctx.fillEllipse(in: CGRect(x: cx - radius, y: cy - radius, width: radius * 2, height: radius * 2))
        }
        return ctx.makeImage() ?? image
    }
}

// MARK: - The booth

final class BoothModel: ObservableObject {
    enum Stage { case cabin, layout, shooting, picking, decorating }

    @Published var stage: Stage = .cabin
    @Published var layout: BoothLayout = .strip4
    @Published var filter: BoothFilter = .softGlow {
        didSet { camera.filter = filter; refreshStrip() }
    }
    @Published var snowOn = true
    @Published private(set) var shots: [BoothShot] = []
    @Published var picked: [UUID] = [] { didSet { refreshStrip() } }
    @Published var frameColor: FrameColor = .cream { didSet { refreshStrip() } }
    @Published var showDate = true { didSet { refreshStrip() } }
    @Published var stickers: [BoothSticker] = []
    @Published var strokes: [BoothStroke] = []
    @Published var selectedSticker: UUID?
    @Published var penOn = false { didSet { if penOn { selectedSticker = nil } } }
    @Published var penColor = 0
    @Published private(set) var countdown: Int?
    @Published private(set) var flash = false
    @Published private(set) var isShooting = false
    @Published private(set) var shotNumber = 0
    @Published private(set) var batchSize = 0
    /// How many photos the Start button takes next (all of them, or one more).
    @Published private(set) var nextBatch = 0
    @Published private(set) var stripImage: CGImage?
    @Published var savedMessage: String?
    @Published private(set) var lastSaved: URL?

    let camera = BoothCamera()
    let snow = BoothSnow()
    let snowStart = Date()

    static let penColors: [CGColor] = [
        CGColor(red: 1, green: 1, blue: 1, alpha: 1),
        CGColor(red: 0.29, green: 0.08, blue: 0.16, alpha: 1),
        CGColor(red: 0.93, green: 0.36, blue: 0.55, alpha: 1),
        CGColor(red: 0.89, green: 0.22, blue: 0.22, alpha: 1),
        CGColor(red: 0.98, green: 0.78, blue: 0.25, alpha: 1),
        CGColor(red: 0.30, green: 0.55, blue: 0.93, alpha: 1)
    ]
    static let stickerChoices = ["❄️", "⛄️", "🎄", "⭐️", "✨", "💜", "🤍", "🎀",
                                 "🧸", "☕️", "🍪", "🦌", "🐰", "🧣", "🌙", "💌", "🎁", "🕯️"]

    private var shootTask: Task<Void, Never>?
    private let ci = CIContext(options: [.cacheIntermediates: false])
    private var filteredCache: [String: CGImage] = [:]

    init() {
        camera.filter = filter
    }

    // MARK: Moving between screens

    func enterBooth() { stage = .layout }

    func chooseLayout(_ l: BoothLayout) {
        layout = l
    }

    func beginShooting() {
        resetPhotos()
        nextBatch = layout.shots
        stage = .shooting
        camera.start()
    }

    func backToLayouts() {
        cancelShooting()
        camera.stop()
        stage = .layout
    }

    func takeOneMore() {
        nextBatch = 1
        stage = .shooting
        camera.start()
    }

    func retakeAll() {
        resetPhotos()
        nextBatch = layout.shots
        stage = .shooting
        camera.start()
    }

    func goDecorate() {
        stage = .decorating
        refreshStrip()
    }

    func backToPicking() { stage = .picking }

    /// Back to the start, forgetting every photo (called when the window closes too).
    func reset(to newStage: Stage = .cabin) {
        cancelShooting()
        camera.stop()
        resetPhotos()
        stage = newStage
    }

    private func resetPhotos() {
        shots = []
        picked = []
        stickers = []
        strokes = []
        selectedSticker = nil
        penOn = false
        savedMessage = nil
        filteredCache = [:]
    }

    // MARK: Taking photos

    func startCountdown() {
        guard !isShooting, camera.state == .running, nextBatch > 0 else { return }
        let count = nextBatch
        isShooting = true
        batchSize = count
        shootTask = Task { @MainActor [weak self] in
            guard let self else { return }
            for i in 0..<count {
                self.shotNumber = i + 1
                for c in stride(from: 3, through: 1, by: -1) {
                    self.countdown = c
                    try? await Task.sleep(nanoseconds: 900_000_000)
                    if Task.isCancelled { return }
                }
                self.countdown = nil
                self.capture()
                self.flash = true
                try? await Task.sleep(nanoseconds: 160_000_000)
                self.flash = false
                try? await Task.sleep(nanoseconds: 650_000_000)
                if Task.isCancelled { return }
            }
            self.isShooting = false
            self.nextBatch = 0
            self.camera.stop()
            // Pick the first ones for you; tap to change.
            if self.picked.count < self.layout.count {
                for shot in self.shots where !self.picked.contains(shot.id) && self.picked.count < self.layout.count {
                    self.picked.append(shot.id)
                }
            }
            self.stage = .picking
        }
    }

    private func cancelShooting() {
        shootTask?.cancel()
        shootTask = nil
        isShooting = false
        countdown = nil
        flash = false
    }

    private func capture() {
        guard var image = camera.snapshot() else { return }
        if snowOn { image = snow.bake(into: image, at: Date().timeIntervalSince(snowStart)) }
        shots.append(BoothShot(image: image))
    }

    /// Developer previews only: fill the booth with ready-made photos.
    func loadPreviewShots(_ images: [CGImage], stage: Stage) {
        shots = images.map { BoothShot(image: $0) }
        self.stage = stage
        picked = shots.prefix(layout.count).map(\.id)
    }

    // MARK: Picking

    func togglePick(_ id: UUID) {
        if let i = picked.firstIndex(of: id) {
            picked.remove(at: i)
        } else if picked.count < layout.count {
            picked.append(id)
        } else {
            // Full: swap out the last pick for this one.
            picked[picked.count - 1] = id
        }
    }

    func removeShot(_ id: UUID) {
        shots.removeAll { $0.id == id }
        picked.removeAll { $0 == id }
    }

    func filtered(_ shot: BoothShot) -> CGImage {
        let key = "\(shot.id)-\(filter.rawValue)"
        if let cached = filteredCache[key] { return cached }
        let input = CIImage(cgImage: shot.image)
        let out = filter.apply(input)
        let image = ci.createCGImage(out, from: input.extent) ?? shot.image
        filteredCache[key] = image
        return image
    }

    private var pickedImages: [CGImage] {
        picked.compactMap { id in shots.first { $0.id == id } }.map { filtered($0) }
    }

    // MARK: Decorating

    func refreshStrip() {
        guard stage == .decorating || stage == .picking else { return }
        stripImage = StripRenderer.render(layout: layout, photos: pickedImages, frame: frameColor,
                                          date: showDate ? Date() : nil, stickers: [], strokes: [])
    }

    var stripSize: CGSize { StripRenderer.size(for: StripRenderer.spec(for: layout)) }

    func addSticker(_ emoji: String) {
        let size = stripSize
        let s = BoothSticker(emoji: emoji,
                             x: size.width * .random(in: 0.3...0.7),
                             y: size.height * .random(in: 0.25...0.6),
                             size: min(size.width, size.height) * 0.2,
                             rotation: .random(in: -14...14))
        stickers.append(s)
        selectedSticker = s.id
        penOn = false
    }

    func moveSticker(_ id: UUID, to p: CGPoint) {
        guard let i = stickers.firstIndex(where: { $0.id == id }) else { return }
        let size = stripSize
        stickers[i].x = min(max(p.x, 0), size.width)
        stickers[i].y = min(max(p.y, 0), size.height)
    }

    func resizeSelected(by factor: CGFloat) {
        guard let id = selectedSticker, let i = stickers.firstIndex(where: { $0.id == id }) else { return }
        stickers[i].size = min(max(stickers[i].size * factor, 30), 600)
    }

    @discardableResult
    func removeSelected() -> Bool {
        guard let id = selectedSticker else { return false }
        stickers.removeAll { $0.id == id }
        selectedSticker = nil
        return true
    }

    func beginStroke(at p: CGPoint) {
        strokes.append(BoothStroke(points: [p], color: BoothModel.penColors[penColor],
                                   width: max(8, stripSize.width * 0.012)))
    }

    func extendStroke(to p: CGPoint) {
        guard !strokes.isEmpty else { return }
        strokes[strokes.count - 1].points.append(p)
    }

    func undoStroke() { if !strokes.isEmpty { strokes.removeLast() } }

    // MARK: Saving

    func savePhoto() {
        guard let image = StripRenderer.render(layout: layout, photos: pickedImages, frame: frameColor,
                                               date: showDate ? Date() : nil, stickers: stickers, strokes: strokes)
        else { return }
        let url = BoothSaver.nextURL(ext: "png")
        if BoothSaver.writePNG(image, to: url) {
            lastSaved = url
            savedMessage = "Saved to Downloads as “\(url.lastPathComponent)”"
            Analytics.shared.send("PhotoBooth.saved", ["kind": "photo", "layout": layout.rawValue, "filter": filter.rawValue])
        } else {
            savedMessage = "Couldn't save to Downloads. Check that Nook may use the Downloads folder in System Settings → Privacy & Security → Files and Folders."
        }
    }

    func saveGIF() {
        let frames = pickedImages.compactMap {
            StripRenderer.gifFrame(photo: $0, frame: frameColor, date: showDate ? Date() : nil)
        }
        guard !frames.isEmpty else { return }
        let url = BoothSaver.nextURL(ext: "gif")
        if BoothSaver.writeGIF(frames, to: url) {
            lastSaved = url
            savedMessage = "Saved to Downloads as “\(url.lastPathComponent)”"
            Analytics.shared.send("PhotoBooth.saved", ["kind": "gif", "layout": layout.rawValue, "filter": filter.rawValue])
        } else {
            savedMessage = "Couldn't save to Downloads."
        }
    }

    func showInFinder() {
        if let lastSaved { NSWorkspace.shared.activateFileViewerSelecting([lastSaved]) }
    }
}
