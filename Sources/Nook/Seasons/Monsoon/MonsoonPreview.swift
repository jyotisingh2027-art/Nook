import AppKit
import SpriteKit

/// Developer preview (`Nook --render-monsoon <folder>`): the visitor drawings, and the scene over a pretend
/// desktop with a window and Dock. Set NOOK_VISITOR_DEMO=1 so visitors come quickly.
enum MonsoonPreview {
    static func render(to folder: String) {
        let dir = URL(fileURLWithPath: folder)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        func save(_ i: CGImage, _ name: String) { try? NSBitmapImageRep(cgImage: i).representation(using: .png, properties: [:])?.write(to: dir.appendingPathComponent(name)) }
        func canvas(_ w: Int, _ h: Int, _ draw: (CGContext) -> Void) -> CGImage {
            let c = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
            draw(c); return c.makeImage()!
        }
        let art = [MonsoonArt.frogSit, MonsoonArt.frogCroak, MonsoonArt.frogLeap, MonsoonArt.duckWalk[0], MonsoonArt.duckWalk[1], MonsoonArt.ducklingWalk[0], MonsoonArt.boat, MonsoonArt.puddle]
            + [.stepA, .pass, .jump].map { MonsoonArt.child($0, 0) } + [MonsoonArt.child(.stepB, 1), MonsoonArt.child(.pass, 2)]
            + [MonsoonArt.peacockWalk[0], MonsoonArt.peacockOpening[0], MonsoonArt.peacockOpening[2]] + MonsoonArt.splash
        save(canvas(1500, 1160) { c in
            c.setFillColor(VisitorArt.rgb(0x7C93A8)); c.fill(CGRect(x: 0, y: 0, width: 1500, height: 1160))
            var x: CGFloat = 20, y: CGFloat = 1140, row: CGFloat = 0
            for t in art {
                let i = t.cgImage(), w = CGFloat(i.width), h = CGFloat(i.height)
                if x + w > 1490 { x = 20; y -= row + 20; row = 0 }
                c.draw(i, in: CGRect(x: x, y: y - h, width: w, height: h)); x += w + 20; row = max(row, h)
            }
        }, "art.png")

        let size = CGSize(width: 1200, height: 700)
        let scene = MonsoonScene(screenFrame: CGRect(origin: .zero, size: size), visibleTop: size.height - 24)
        scene.rainAmount = .medium; scene.backgroundColor = .clear
        let view = SKView(frame: CGRect(origin: .zero, size: size))
        view.allowsTransparency = true
        view.presentScene(scene)
        var window = CGRect(x: 640, y: 210, width: 440, height: 250)
        let dock = CGRect(x: 200, y: 6, width: 800, height: 60)
        var worst = 0.0
        for step in 0...1500 {
            var events: [WindowEvent] = []
            if (1200..<1210).contains(step) { window.origin.x -= 14; events = [.moved(id: 1, velocity: CGVector(dx: -420, dy: 0))] }
            if step % 4 == 0 || !events.isEmpty { scene.windowsDidUpdate([TrackedWindow(id: 1, pid: 1, frame: window)], events: events, dockRect: dock) }
            if step == 300 { scene.lightning() }
            if step == 1260 { scene.rainbowOn = true }
            let t = CACurrentMediaTime()
            scene.update(Double(step) / 30)
            worst = max(worst, CACurrentMediaTime() - t)
            guard [303, 480, 560, 640, 720, 800, 880, 960, 1040, 1120, 1212, 1440].contains(step) else { continue }
            guard let tex = view.texture(from: scene, crop: CGRect(origin: .zero, size: size)) else { continue }
            save(canvas(1200, 700) { c in
                let g = CGGradient(colorsSpace: nil, colors: [VisitorArt.rgb(0x33475C), VisitorArt.rgb(0x7F95A6)] as CFArray, locations: [0, 1])!
                c.drawLinearGradient(g, start: CGPoint(x: 0, y: 700), end: .zero, options: [])
                c.setFillColor(VisitorArt.rgb(0xF4F5F7)); c.addPath(CGPath(roundedRect: window, cornerWidth: 10, cornerHeight: 10, transform: nil)); c.fillPath()
                c.setFillColor(VisitorArt.rgb(0xDDE3EA, 0.75)); c.addPath(CGPath(roundedRect: dock, cornerWidth: 16, cornerHeight: 16, transform: nil)); c.fillPath()
                c.draw(tex.cgImage(), in: CGRect(origin: .zero, size: size))
            }, "scene-\(step).png")
        }
        print("slowest frame of work: \(String(format: "%.2f", worst * 1000)) ms")
    }
}

extension MonsoonPreview {
    /// Developer check (`Nook --test-seasons`): switches seasons on the real screen, measures the work, then puts your settings back.
    static func testSwitching() {
        NSApplication.shared.setActivationPolicy(.accessory)
        setbuf(stdout, nil)
        let s = Settings.shared, old = (s.season, s.isPaused, s.rainAmount, s.rainbowOn)
        let overlay = OverlayController(season: s.season.make())
        overlay.start()
        func cpu() -> Double { var r = rusage(); getrusage(RUSAGE_SELF, &r); return Double(r.ru_utime.tv_sec + r.ru_stime.tv_sec) + Double(r.ru_utime.tv_usec + r.ru_stime.tv_usec) / 1e6 }
        func check(_ label: String, _ seconds: Double) { autoreleasepool {
            RunLoop.main.run(until: Date().addingTimeInterval(2))
            let a = cpu(); RunLoop.main.run(until: Date().addingTimeInterval(seconds))
            let scenes = NSApp.windows.filter(\.isVisible).compactMap { ($0.contentView as? SKView)?.scene }.map { "\(type(of: $0))" }
            let all = NSApp.windows.filter { $0 is OverlayWindow }.map { w in "\(w.isVisible ? "on" : "off")/\(w.occlusionState.contains(.visible) ? "seen" : "covered")/\((w.contentView as? SKView)?.scene.map { "\(type(of: $0))" } ?? "empty")" }
            print("   windows: \(all)")
            print("\(label): \(scenes) CPU \(Int((cpu() - a) / seconds * 100))%")
        } }
        s.isPaused = false; s.season = .winter; check("winter", 4)
        s.season = .monsoon; s.rainAmount = .medium; check("monsoon, rain", 4)
        s.rainAmount = .heavy; check("monsoon, downpour", 4)
        s.rainbowOn = true; overlay.brushAllSnowOff(); check("rain and rainbow", 3)
        s.isPaused = true; check("rainbow, rain paused", 3)
        s.rainbowOn = false; check("all off", 2)
        s.isPaused = false; s.season = .winter; check("winter again", 2)
        s.season = old.0; s.isPaused = old.1; s.rainAmount = old.2; s.rainbowOn = old.3
        print("settings put back: \(s.season == old.0 && s.isPaused == old.1)")
    }
}
