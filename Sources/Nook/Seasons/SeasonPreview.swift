import AppKit
import SpriteKit

/// Developer previews (`Nook --render-monsoon <folder>`, `--render-summer`, `--render-spring`, `--render-autumn`): the season's drawings, and
/// its scene over a pretend desktop with a window and Dock. Set NOOK_VISITOR_DEMO=1 so visitors come quickly.
enum SeasonPreview {
    static func monsoon(to folder: String) {
        let art = [MonsoonArt.frogSit, MonsoonArt.frogCroak, MonsoonArt.frogLeap, MonsoonArt.duckWalk[0], MonsoonArt.duckWalk[1], MonsoonArt.ducklingWalk[0], MonsoonArt.boat]
            + [.stepA, .pass, .jump].map { MonsoonArt.child($0, 0) } + [MonsoonArt.child(.stepB, 1), MonsoonArt.child(.pass, 2)]
            + [MonsoonArt.peacockWalk[0], MonsoonArt.peacockOpening[0], MonsoonArt.peacockOpening[2]] + MonsoonArt.splash
        render(MonsoonSeason(), to: folder, art: art, sky: (0x33475C, 0x7F95A6)) { step, scene in
            if step == 300 { (scene as? MonsoonScene)?.lightning() }
            if step == 1260 { scene.rainbowOn = true }
        }
    }

    static func autumn(to folder: String) {
        var art: [SKTexture] = [AutumnArt.squirrelRun[0], AutumnArt.squirrelRun[2], AutumnArt.squirrelEat[0], AutumnArt.squirrelEat[1], AutumnArt.foxWalk[0], AutumnArt.owlStand, AutumnArt.owlLooks[1], AutumnArt.owlHop, AutumnArt.mouseWalk[0]]
        art += [AutumnArt.child(.stepA, 0), AutumnArt.child(.pass, 1), AutumnArt.child(.jump, 2)]
        art += AutumnArt.leaves + [AutumnArt.heap]
        art += AutumnArt.finds.map(\.texture)
        art += AutumnArt.goose + [AutumnArt.gust]
        render(AutumnSeason(), to: folder, art: art, sky: (0x86B4D2, 0xF3E3C6)) { step, scene in
            if step == 680 { (scene as? AutumnScene)?.gustSoon() }
            // The pointer sweeps along the Dock, left to right and back again.
            if let s = scene as? AutumnScene { s.pretendPointer = (540..<640).contains(step) ? CGPoint(x: 600 - 330 * cos(CGFloat(step - 540) / 50 * .pi), y: 92) : nil }
            if step == 1225 { scene.moonOn = true }
        }
    }

    static func spring(to folder: String) {
        var art: [SKTexture] = [SpringArt.henWalk[0], SpringArt.henPeck, SpringArt.chickWalk[0], SpringArt.hedgehogWalk[0], SpringArt.hedgehogBall[1], SpringArt.lambWalk[0], SpringArt.snail[0]]
        art += [SpringArt.child(step: 1, pour: 0, 0), SpringArt.child(step: 0, pour: 1, 1), SpringArt.child(step: 0, pour: 2, 2)]
        art += SpringArt.butterflies + SpringArt.blooms.map(\.texture)
        art += SpringArt.petals + [SpringArt.grass, SpringArt.balloons[0], SpringArt.balloons[1]]
        render(SpringSeason(), to: folder, art: art, sky: (0x7FC1EA, 0xE6F5E6)) { step, scene in if step == 1260 { scene.balloonsOn = true } }
    }

    static func summer(to folder: String) {
        var art: [SKTexture] = SummerArt.crabWalk + SummerArt.crabWave
        art += [SummerArt.turtleWalk[0], SummerArt.flamingoWalk[0], SummerArt.flamingoRest]
        art += [SummerArt.child(step: 1, licking: false, 0), SummerArt.child(step: 0, licking: false, 1), SummerArt.child(step: 0, licking: true, 2)]
        art += [SummerArt.ball[0], SummerArt.ball[3], SummerArt.boat, SummerArt.dolphin, SummerArt.bubble, SummerArt.sand]
        art += SummerArt.finds.map(\.texture)
        art += SummerArt.castles.map(\.texture)
        render(SummerSeason(), to: folder, art: art, sky: (0x4AA3DF, 0xBFE6F5)) { step, scene in
            if step == 460 { (scene as? SummerScene)?.leapSoon() }
            if step == 1260 { scene.sunsetOn = true }
        }
    }

    private static func render(_ season: Season, to folder: String, art: [SKTexture], sky: (UInt32, UInt32), at: (Int, SeasonScene) -> Void) {
        let dir = URL(fileURLWithPath: folder)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        func save(_ i: CGImage, _ name: String) { try? NSBitmapImageRep(cgImage: i).representation(using: .png, properties: [:])?.write(to: dir.appendingPathComponent(name)) }
        func canvas(_ w: Int, _ h: Int, _ draw: (CGContext) -> Void) -> CGImage {
            let c = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
            draw(c); return c.makeImage()!
        }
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
        let scene = season.makeScene(screenFrame: CGRect(origin: .zero, size: size), visibleTop: size.height - 24)
        scene.backgroundColor = .clear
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
            at(step, scene)
            let t = CACurrentMediaTime()
            scene.update(Double(step) / 30)
            worst = max(worst, CACurrentMediaTime() - t)
            guard [303, 480, 545, 560, 566, 640, 720, 800, 880, 960, 1040, 1120, 1212, 1440].contains(step) else { continue }
            guard let tex = view.texture(from: scene, crop: CGRect(origin: .zero, size: size)) else { continue }
            save(canvas(1200, 700) { c in
                let g = CGGradient(colorsSpace: nil, colors: [VisitorArt.rgb(sky.0), VisitorArt.rgb(sky.1)] as CFArray, locations: [0, 1])!
                c.drawLinearGradient(g, start: CGPoint(x: 0, y: 700), end: .zero, options: [])
                c.setFillColor(VisitorArt.rgb(0xF4F5F7)); c.addPath(CGPath(roundedRect: window, cornerWidth: 10, cornerHeight: 10, transform: nil)); c.fillPath()
                c.setFillColor(VisitorArt.rgb(0xDDE3EA, 0.75)); c.addPath(CGPath(roundedRect: dock, cornerWidth: 16, cornerHeight: 16, transform: nil)); c.fillPath()
                c.draw(tex.cgImage(), in: CGRect(origin: .zero, size: size))
            }, "scene-\(step).png")
        }
        print("slowest frame of work: \(String(format: "%.2f", worst * 1000)) ms")
    }
}

extension SeasonPreview {
    /// Developer check (`Nook --test-seasons [spring|summer|autumn]`): switches seasons on the real screen, measures the work, then puts your settings back.
    static func testSwitching() {
        NSApplication.shared.setActivationPolicy(.accessory)
        setbuf(stdout, nil)
        let s = Settings.shared, old = (s.season, s.isPaused, s.rainAmount, s.rainbowOn, s.sunsetOn, s.balloonsOn, s.moonOn)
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
        if CommandLine.arguments.contains("autumn") {
            s.isPaused = false; s.moonOn = false; s.season = .autumn; check("autumn", 8)
            overlay.brushAllSnowOff(); s.moonOn = true; check("autumn and moon", 4)
            s.isPaused = true; check("moon, autumn paused", 4)
            s.moonOn = false; check("all off", 2)
            s.isPaused = false; s.season = .spring; check("spring after", 2)
        } else if CommandLine.arguments.contains("spring") {
            s.isPaused = false; s.balloonsOn = false; s.season = .spring; check("spring", 5)
            overlay.brushAllSnowOff(); s.balloonsOn = true; check("spring and balloons", 4)
            s.isPaused = true; check("balloons, spring paused", 4)
            s.balloonsOn = false; check("all off", 2)
            s.isPaused = false; s.season = .summer; check("summer after", 2)
        } else if CommandLine.arguments.contains("summer") {
            s.isPaused = false; s.sunsetOn = false; s.season = .summer; check("summer", 5)
            overlay.brushAllSnowOff(); s.sunsetOn = true; check("summer and sunset", 4)
            s.isPaused = true; check("sunset, summer paused", 4)
            s.sunsetOn = false; check("all off", 2)
            s.isPaused = false; s.season = .monsoon; check("monsoon after", 2)
        } else {
            s.isPaused = false; s.season = .winter; check("winter", 4)
            s.season = .monsoon; s.rainAmount = .medium; check("monsoon, rain", 4)
            s.rainAmount = .heavy; check("monsoon, downpour", 4)
            s.rainbowOn = true; overlay.brushAllSnowOff(); check("rain and rainbow", 3)
            s.isPaused = true; check("rainbow, rain paused", 3)
            s.rainbowOn = false; check("all off", 2)
            s.isPaused = false; s.season = .winter; check("winter again", 2)
        }
        s.season = old.0; s.isPaused = old.1; s.rainAmount = old.2; s.rainbowOn = old.3; s.sunsetOn = old.4; s.balloonsOn = old.5; s.moonOn = old.6
        print("settings put back: \(s.season == old.0 && s.isPaused == old.1)")
    }
}
