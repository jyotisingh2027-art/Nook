import AppKit
import SceneKit
import SwiftUI

/// The Photo Booth opens in its own window. Closing it turns the camera off and forgets
/// any photos you didn't download or put in the album.
final class PhotoBoothController: NSObject, NSWindowDelegate {
    static let shared = PhotoBoothController()

    private(set) var window: NSWindow?
    private var model: BoothModel?

    func show() {
        if window == nil { build(); model?.walkUp() } else if model?.stage == .album { model?.closeAlbum() }
        front()
        Analytics.shared.send("PhotoBooth.opened")
        Analytics.shared.reachedAha(via: "photoBooth")
    }

    /// Straight to the photo album.
    func showAlbum() {
        if window == nil { build() }
        // Don't throw away photos that are being made.
        if let m = model, [.outside, .home, .layout].contains(m.stage) { m.openAlbum() }
        front()
        Analytics.shared.send("Album.opened")
    }

    private func front() {
        NSApp.activate(ignoringOtherApps: true)
        window?.makeKeyAndOrderFront(nil)
    }

    private func build() {
        let m = BoothModel()
        let room = NSScreen.main?.visibleFrame.size ?? CGSize(width: 1280, height: 800)
        let w = NSWindow(contentRect: NSRect(x: 0, y: 0, width: max(1000, min(1280, room.width - 60)), height: max(680, min(826, room.height - 60))),
                         styleMask: [.titled, .closable, .miniaturizable, .resizable], backing: .buffered, defer: false)
        w.title = "Nook Photo Booth"
        w.isReleasedWhenClosed = false
        w.contentMinSize = NSSize(width: 1000, height: 680)
        w.delegate = self
        w.contentView = NSHostingView(rootView: BoothRootView(model: m))
        w.center()
        window = w
        model = m
    }

    /// Delete key: removes the selected sticker. Returns false if there wasn't one.
    func deleteSelected() -> Bool { model?.removeSelected() ?? false }

    func windowWillClose(_ notification: Notification) {
        model?.leave()
        model = nil
        window?.contentView = nil
        window = nil
    }
    func windowDidMiniaturize(_ notification: Notification) {
        if let m = model, m.stage == .shooting, !m.isShooting { m.camera.stop() }
    }
    func windowDidDeminiaturize(_ notification: Notification) {
        if model?.stage == .shooting { model?.camera.start() }
    }
}

private final class FrameCounter: NSObject, SCNSceneRendererDelegate {
    var n = 0
    func renderer(_ renderer: SCNSceneRenderer, didRenderScene scene: SCNScene, atTime time: TimeInterval) { n += 1 }
}

extension PhotoBoothPreview {
    /// `Nook --test-photobooth <folder>`: opens the real window, walks in, decorates and prints, and checks each step happens.
    static func liveTest(_ folder: String) {
        MainActor.assumeIsolated {
            NSApplication.shared.setActivationPolicy(.accessory)
            let model = BoothModel()
            let w = NSWindow(contentRect: NSRect(x: 60, y: 60, width: 1000, height: 680), styleMask: [.titled], backing: .buffered, defer: false)
            w.isReleasedWhenClosed = false
            w.contentView = NSHostingView(rootView: BoothRootView(model: model))
            w.orderFrontRegardless()
            func wait(_ s: Double) { RunLoop.main.run(until: Date().addingTimeInterval(s)) }
            func cpu() -> Double { var r = rusage(); getrusage(RUSAGE_SELF, &r); return Double(r.ru_utime.tv_sec + r.ru_stime.tv_sec) + Double(r.ru_utime.tv_usec + r.ru_stime.tv_usec) / 1e6 }
            func snap(_ n: String) { if let i = model.world.view?.snapshot().cgImage(forProposedRect: nil, context: nil, hints: nil) { _ = BoothSaver.writePNG(i, to: URL(fileURLWithPath: folder).appendingPathComponent(n + ".png")) } }
            let frames = FrameCounter()
            func busy(_ label: String, _ s: Double) {
                model.world.view?.delegate = frames
                let a = cpu(), f = frames.n; wait(s)
                print("\(label): CPU \(Int((cpu() - a) / s * 100))%, \(Int(Double(frames.n - f) / s)) frames a second, playing \(model.world.view?.isPlaying ?? false), continuous \(model.world.view?.rendersContinuously ?? false)")
            }
            wait(0.3); model.walkUp()
            wait(1); busy("walking", 3); snap("live-walk"); wait(4)
            print("walked in: \(model.stage == .home)")
            busy("just arrived", 1.5); busy("standing still", 3)
            model.preview(.decorating, photos: Backdrop.all.prefix(2).compactMap(\.picture))
            wait(0.5); model.printStrip()
            wait(3.4); snap("live-tray"); wait(3)
            print("printed: \(model.stage == .done)"); snap("live-hold")
            busy("holding the strip", 2)
            model.backToDecorating(); wait(0.3); print("back to decorating: \(model.stage == .decorating)")
            if let i = CommandLine.arguments.firstIndex(of: "--test-photobooth"), i + 2 < CommandLine.arguments.count {
                model.goHome(); model.start(uploading: true)
                model.addPhotos([URL(fileURLWithPath: CommandLine.arguments[i + 2])]); model.setBackdrop("holi-colours"); wait(3)
                model.goDecorate(); wait(0.3)
                if let img = model.stripImage { _ = BoothSaver.writePNG(img, to: URL(fileURLWithPath: folder).appendingPathComponent("upload.png")) }
                print("uploaded photo with backdrop: \(model.stripImage != nil && !model.busy && model.message == nil)")
            }
            model.walkUp(); wait(1); model.skipWalk(); wait(0.5); print("skip: \(model.stage == .home)")
            model.walkUp(); wait(1); model.leave(); wait(7); print("closed mid-walk stays closed: \(model.stage == .outside)")
        }
    }
}

/// Developer previews (`Nook --render-photobooth <folder> [photo]`): the walk, every screen and the album.
/// Uses a throwaway album inside the folder, never your real one.
enum PhotoBoothPreview {
    static func render(to folder: String) { MainActor.assumeIsolated { renderOnMain(URL(fileURLWithPath: folder)) } }

    @MainActor private static func renderOnMain(_ dir: URL) {
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let size = CGSize(width: 1240, height: 800)
        let world = BoothWorld()
        world.setAspect(size.width / size.height)
        let renderer = SCNRenderer(device: MTLCreateSystemDefaultDevice(), options: nil)
        renderer.scene = world.scene; renderer.pointOfView = world.cameraNode
        func look() -> CGImage { renderer.snapshot(atTime: 1, with: size, antialiasingMode: .multisampling4X).cgImage(forProposedRect: nil, context: nil, hints: nil)! }
        func save(_ i: CGImage, _ n: String) { _ = BoothSaver.writePNG(i, to: dir.appendingPathComponent(n + ".png")) }
        for (i, p) in [0.0, 0.4, 0.62, 0.74, 0.88].enumerated() { world.pose(p); save(look(), "walk\(i)") }
        world.pose(1)
        let still = look()

        var photos = ["pink-birthday", "diwali-diyas", "christmas-tree", "red-roses", "surf-beach", "lets-party"].compactMap { Backdrop.find($0)?.picture }
        if let i = CommandLine.arguments.firstIndex(of: "--render-photobooth"), i + 2 < CommandLine.arguments.count, let own = Cutout.open(URL(fileURLWithPath: CommandLine.arguments[i + 2])) {
            photos.insert(own, at: 0)
            if let m = Cutout.fineMask(of: own), let wall = Backdrop.find("pink-birthday")?.picture {
                let c = Cutout.blend(CIImage(cgImage: own), m, wall)
                if let out = CIContext().createCGImage(c, from: c.extent) { save(out, "cutout") }
            }
        }
        let model = BoothModel()
        func shot<V: View>(_ v: V, _ name: String) {
            let host = NSHostingView(rootView: v.frame(width: size.width, height: size.height))
            host.frame = CGRect(origin: .zero, size: size)
            let w = NSWindow(contentRect: host.frame, styleMask: .borderless, backing: .buffered, defer: false)
            w.isReleasedWhenClosed = false
            w.contentView = host
            RunLoop.main.run(until: Date().addingTimeInterval(0.5))
            guard let rep = host.bitmapImageRepForCachingDisplay(in: host.bounds) else { return }
            host.cacheDisplay(in: host.bounds, to: rep)
            if let i = rep.cgImage { save(i, name) }
        }
        let root = BoothRootView(model: model, still: still)
        for (s, n) in [(BoothModel.Stage.home, "home"), (.layout, "layout"), (.shooting, "camera")] { model.preview(s); shot(root, n) }
        model.preview(.picking, photos: photos); shot(root, "pick")
        model.frameStyle = .film; model.frameColor = FrameColor.all[5]
        model.preview(.decorating)
        shot(root, "decorate")
        model.board.addSticker("bunny"); model.board.addText("best day ever")
        shot(BoothRootView(model: model, still: still), "decorate2")
        for (t, n) in [(1, "tab-backdrop"), (3, "tab-stickers")] { shot(DecorateView(model: model, tab: t), n) }
        let strip = StripRenderer.render(layout: .strip4, photos: Array(photos.prefix(4)), style: .film, frame: FrameColor.all[5], date: Date(), decor: model.board)!
        world.placeStrip(strip); world.holdStrip()
        model.preview(.done)
        shot(BoothRootView(model: model, still: look()), "keep")

        let album = AlbumStore(folder: dir.appendingPathComponent("album-\(UUID().uuidString)"))
        album.book.name = "Asha & Mia"
        shot(AlbumView(album: album) {}, "album-cover")
        _ = album.addPage(with: strip)
        _ = album.addPage(with: StripRenderer.render(layout: .square4, photos: photos, style: .hearts, frame: .cream, date: Date())!)
        album.active?.addSticker("strawberry")
        shot(AlbumView(album: album) {}, "album-open")
        album.active?.addText("So much fun")
        shot(AlbumView(album: album) {}, "album-text")
        album.active?.removeSelected()
        album.book.theme = .garden; album.book.color = 4
        shot(AlbumView(album: album, close: {}, tab: 1), "album-book")
        for t in AlbumTheme.allCases { album.book.theme = t; save(album.paper(0), "theme-\(t.rawValue)"); album.book.color = AlbumTheme.allCases.firstIndex(of: t)! + 1; save(album.paper(-1), "cover-\(t.rawValue)") }
        _ = album.writePDF(to: dir.appendingPathComponent("album.pdf"))
        album.save()
        for a in [50.0, 130] {
            let r = ImageRenderer(content: FlipPage(angle: a, front: album.picture(-1)!, back: album.picture(0)!, width: 300, height: 390).offset(x: 150).frame(width: 660, height: 460).background(Color.brown))
            if let i = r.cgImage { save(i, "flip\(Int(a))") }
        }
        let again = AlbumStore(folder: album.folder)
        print("album saved and reopened: \(again.book.pages.count == 2 && again.book.name == "Asha & Mia" && again.book.pages[1].items.count == 3)")
        album.show(1); album.deleteActivePage()
        print("page deleted: \(AlbumStore(folder: album.folder).book.pages.count == 1), files left: \((try? FileManager.default.contentsOfDirectory(atPath: album.folder.path).count) ?? -1)")
    }
}
