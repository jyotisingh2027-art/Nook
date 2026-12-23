import AppKit
import SwiftUI

/// The Photo Booth opens in its own window. Closing it turns the camera off and forgets
/// any photos you didn't download.
final class PhotoBoothController: NSObject, NSWindowDelegate {
    static let shared = PhotoBoothController()

    private(set) var window: NSWindow?
    private let model = BoothModel()

    func show() {
        if window == nil { build() }
        NSApp.activate(ignoringOtherApps: true)
        window?.makeKeyAndOrderFront(nil)
        Analytics.shared.send("PhotoBooth.opened")
        Analytics.shared.reachedAha(via: "photoBooth")
    }

    private func build() {
        let w = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 1040, height: 720),
                         styleMask: [.titled, .closable, .miniaturizable, .resizable],
                         backing: .buffered, defer: false)
        w.title = "Nook Photo Booth"
        w.isReleasedWhenClosed = false
        w.appearance = NSAppearance(named: .darkAqua)
        w.backgroundColor = NSColor(red: 0.12, green: 0.05, blue: 0.11, alpha: 1)
        w.contentMinSize = NSSize(width: 900, height: 640)
        w.delegate = self
        w.contentView = NSHostingView(rootView: BoothRootView(model: model))
        w.center()
        window = w
    }

    /// Delete key: removes the selected sticker. Returns false if there wasn't one.
    func deleteSelected() -> Bool { model.removeSelected() }

    func windowWillClose(_ notification: Notification) {
        model.reset()
    }

    func windowDidMiniaturize(_ notification: Notification) {
        if model.stage == .shooting && !model.isShooting { model.camera.stop() }
    }

    func windowDidDeminiaturize(_ notification: Notification) {
        if model.stage == .shooting { model.camera.start() }
    }
}

/// Developer previews (`Nook --render-photobooth <folder>`): every layout with made-up photos,
/// plus the cabin and layout screens.
enum PhotoBoothPreview {
    static func render(to folder: String) {
        MainActor.assumeIsolated { renderOnMain(to: folder) }
    }

    @MainActor private static func renderOnMain(to folder: String) {
        let dir = URL(fileURLWithPath: folder)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let hues: [CGFloat] = [0.85, 0.55, 0.1, 0.65, 0.95, 0.35, 0.75, 0.2]
        let snow = BoothSnow()
        let photos = hues.enumerated().map { i, h -> CGImage in
            snow.bake(into: fakePhoto(hue: h), at: Double(i) * 1.7)
        }
        for (i, layout) in BoothLayout.allCases.enumerated() {
            let filter = BoothFilter.allCases[i % BoothFilter.allCases.count]
            let ci = CIContext()
            let filtered = photos.prefix(layout.count).map { p -> CGImage in
                let input = CIImage(cgImage: p)
                return ci.createCGImage(filter.apply(input), from: input.extent) ?? p
            }
            let frame = FrameColor.all[i % FrameColor.all.count]
            let size = StripRenderer.size(for: StripRenderer.spec(for: layout))
            let stickers = [
                BoothSticker(emoji: "❄️", x: size.width * 0.82, y: size.height * 0.08, size: 110, rotation: 12),
                BoothSticker(emoji: "💜", x: size.width * 0.18, y: size.height * 0.55, size: 90, rotation: -10)
            ]
            let stroke = BoothStroke(points: (0..<30).map { CGPoint(x: size.width * (0.2 + Double($0) * 0.02), y: size.height * 0.3 + sin(Double($0) / 3) * 30) },
                                     color: BoothModel.penColors[2], width: 12)
            if let img = StripRenderer.render(layout: layout, photos: filtered, frame: frame, date: Date(),
                                              stickers: stickers, strokes: [stroke]) {
                _ = BoothSaver.writePNG(img, to: dir.appendingPathComponent("strip-\(layout.rawValue).png"))
            }
        }
        let model = BoothModel()
        snapshot(CabinView(model: model).frame(width: 1040, height: 690), to: dir.appendingPathComponent("cabin.png"))
        model.loadPreviewShots(Array(photos.prefix(6)), stage: .picking)
        snapshot(PickView(model: model).frame(width: 1040, height: 690).background(BoothTheme.plum),
                 to: dir.appendingPathComponent("pick.png"))
        model.goDecorate()
        model.addSticker("⛄️")
        snapshot(DecorateView(model: model).frame(width: 1040, height: 690).background(BoothTheme.plum),
                 to: dir.appendingPathComponent("decorate.png"))
        snapshot(LayoutPickView(model: model).frame(width: 1040, height: 690).background(BoothTheme.plum),
                 to: dir.appendingPathComponent("layouts.png"))
    }

    @MainActor private static func snapshot<V: View>(_ view: V, to url: URL) {
        let r = ImageRenderer(content: view.environment(\.colorScheme, .dark))
        r.scale = 1
        if let img = r.cgImage { _ = BoothSaver.writePNG(img, to: url) }
    }

    /// A stand-in photo: a coloured background with a simple person shape.
    private static func fakePhoto(hue: CGFloat) -> CGImage {
        let w = 960, h = 720
        let ctx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0,
                            space: CGColorSpace(name: CGColorSpace.sRGB)!,
                            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        ctx.setFillColor(NSColor(hue: hue, saturation: 0.35, brightness: 0.85, alpha: 1).cgColor)
        ctx.fill(CGRect(x: 0, y: 0, width: w, height: h))
        ctx.setFillColor(NSColor(hue: hue, saturation: 0.5, brightness: 0.45, alpha: 1).cgColor)
        ctx.fillEllipse(in: CGRect(x: 330, y: -200, width: 300, height: 420))
        ctx.setFillColor(NSColor(red: 0.93, green: 0.78, blue: 0.66, alpha: 1).cgColor)
        ctx.fillEllipse(in: CGRect(x: 390, y: 260, width: 180, height: 220))
        return ctx.makeImage()!
    }
}
