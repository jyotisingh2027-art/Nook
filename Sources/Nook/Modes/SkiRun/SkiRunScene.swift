import AppKit
import SpriteKit

/// Ski Run: race down a snowy mountain while it snows. You see your skier from behind as they
/// head down the slope towards the mountains on the horizon. Steer with the mouse or the arrow
/// keys, dodge pines and rocks, fly off jumps, ski through slalom gates, grab gifts, and stay
/// ahead of the yeti chasing you from behind. Three lives; the run speeds up as you go.
///
/// The slope is drawn in simple 3D: every thing on it has a sideways position `x` (the run is
/// about 560 units wide) and a distance down the mountain `wy`. The camera sits a little behind
/// and above the skier, and things are scaled and placed by how far ahead of the camera they are.
/// 8 units make a metre.
final class SkiRunScene: SKScene {

    private enum State { case title, playing, paused, over }
    private enum Kind { case pine, bigPine, rock, mogul, ramp, gate, flag, gift, drift, track }

    private final class Thing {
        let kind: Kind
        let node: SKNode
        let x: CGFloat
        let wy: CGFloat
        let baseSize: CGSize
        var used = false
        init(kind: Kind, node: SKNode, x: CGFloat, wy: CGFloat, baseSize: CGSize) {
            self.kind = kind; self.node = node; self.x = x; self.wy = wy; self.baseSize = baseSize
        }
    }

    private static let pointsPerMetre: CGFloat = 8
    private static let maxLives = 3
    private static let gateHalfGap: CGFloat = 70
    /// How far behind the skier the camera is, and how far ahead you can see.
    private static let camBack: CGFloat = 120
    private static let viewDistance: CGFloat = 2600
    /// The skier may go this far either side of the middle; pines line the run beyond it.
    private static let runHalfWidth: CGFloat = 270

    private var state = State.title
    private var lastTime: TimeInterval = 0

    // Layers
    private let backdrop = SKNode()       // sky, mountains, slope
    private let world = SKNode()          // everything on the slope, including the skier
    private let snowLayer = SKNode()      // falling snow
    private let hudLayer = SKNode()
    private let overlayLayer = SKNode()   // title, pause and game over cards (snow falls in front)

    private let sky = SKSpriteNode(texture: SkiArt.horizon.texture)
    private let slope = SKSpriteNode(texture: SkiArt.slope.texture)

    // The skier
    private let skier = SKSpriteNode(texture: SkiArt.skier(.ski).texture)
    private let skierShadow = SKSpriteNode(texture: SkiArt.shadow.texture)
    private var skierX: CGFloat = 0
    private var camX: CGFloat = 0
    private var distance: CGFloat = 0     // how far down the mountain the skier is
    private var skiSpeed: CGFloat = 0     // along the slope, units per second
    private var steer: CGFloat = 0        // -1 hard left … 1 hard right
    private var airT: CGFloat = 0         // time left in the air
    private var airDuration: CGFloat = 1
    private var airPeak: CGFloat = 0
    private var hopCooldown: CGFloat = 0
    private var crashT: CGFloat = 0
    private var safeT: CGFloat = 0        // can't crash again just after a crash
    private var trackTimer: CGFloat = 0

    // The run
    private var lives = SkiRunScene.maxLives
    private var bonus = 0
    private var gatesInARow = 0
    private var things: [Thing] = []
    private var nextRowWY: CGFloat = 0

    // The yeti, chasing from behind
    private var yeti: SKSpriteNode?
    private var yetiX: CGFloat = 0
    private var yetiWY: CGFloat = 0
    private var yetiT: CGFloat = 0
    private var yetiLeaving = false
    private var nextYetiMetres: CGFloat = 1500
    private let yetiWarning = SkiRunScene.label(size: 22, align: .center)

    // Input
    private var keys = Set<UInt16>()
    private var mouseSteering = true
    private var lastMouseX: CGFloat = -1

    // Screen furniture
    private var flakes: [(node: SKSpriteNode, fall: CGFloat, sway: CGFloat)] = []
    private var hud: GameHUD?
    private let distanceLabel = SkiRunScene.label(size: 18, align: .left)
    private let speedLabel = SkiRunScene.label(size: 18, align: .right)

    private var metres: CGFloat { distance / Self.pointsPerMetre }
    private var score: Int { Int(metres) + bonus }

    // MARK: - The camera

    /// Where the horizon is, from the bottom of the window.
    private var horizonY: CGFloat { size.height * 0.58 }
    /// Where the skier's skis touch the snow on screen.
    private var skierGroundY: CGFloat { size.height * 0.12 }
    /// Size of things at the skier's distance, relative to their drawings.
    private var nearScale: CGFloat { max(1.2, size.height / 720 * 1.9) }

    /// Screen position and size factor for something `dz` units in front of the camera.
    private func project(x: CGFloat, dz: CGFloat) -> (point: CGPoint, scale: CGFloat) {
        let k = Self.camBack / dz
        let lateral = size.width / 560 * k
        let y = horizonY - (horizonY - skierGroundY) * k
        return (CGPoint(x: size.width / 2 + (x - camX) * lateral, y: y), nearScale * k)
    }

    private var cameraWY: CGFloat { distance - Self.camBack }

    // MARK: - Setup

    override func didMove(to view: SKView) {
        backgroundColor = NSColor(red: 0.95, green: 0.97, blue: 1, alpha: 1)
        guard world.parent == nil else { layout(); return }
        backdrop.zPosition = -30_000       // behind everything on the slope (nearer things have higher z)
        world.zPosition = 10
        snowLayer.zPosition = 40
        hudLayer.zPosition = 50
        overlayLayer.zPosition = 35
        [backdrop, world, snowLayer, hudLayer, overlayLayer].forEach { addChild($0) }

        sky.anchorPoint = CGPoint(x: 0.5, y: 0)
        slope.anchorPoint = CGPoint(x: 0.5, y: 0)
        backdrop.addChild(sky)
        backdrop.addChild(slope)

        skierShadow.alpha = 0
        world.addChild(skierShadow)
        skier.anchorPoint = CGPoint(x: SkiArt.skierFeet.x / SkiArt.skierSize.width, y: SkiArt.skierFeet.y / SkiArt.skierSize.height)
        skier.isHidden = true
        world.addChild(skier)

        hudLayer.addChild(distanceLabel)
        hudLayer.addChild(speedLabel)
        yetiWarning.fontColor = NSColor(red: 0.85, green: 0.15, blue: 0.2, alpha: 1)
        yetiWarning.isHidden = true
        hudLayer.addChild(yetiWarning)
        hudLayer.isHidden = true

        makeSnowfall()
        showTitle()
        layout()
    }

    override func didChangeSize(_ oldSize: CGSize) {
        layout()
    }

    private func layout() {
        guard size.width > 10 else { return }
        // The sky picture is wide; it covers the window above the horizon and slides as you steer.
        let art = SkiArt.horizon.size
        let k = max(size.width * 1.4 / art.width, (size.height - horizonY + 4) / art.height)
        sky.size = CGSize(width: art.width * k, height: art.height * k)
        sky.position = CGPoint(x: size.width / 2 - camX * 0.25, y: horizonY - 2)
        slope.size = CGSize(width: size.width + 4, height: horizonY)
        slope.position = CGPoint(x: size.width / 2, y: 0)

        hud?.position = CGPoint(x: size.width / 2, y: size.height - 30)
        distanceLabel.position = CGPoint(x: 20, y: size.height - 34)
        speedLabel.position = CGPoint(x: size.width - 20, y: size.height - 34)
        yetiWarning.position = CGPoint(x: size.width / 2, y: 40)
        for child in overlayLayer.children { child.position = CGPoint(x: size.width / 2, y: size.height / 2) }
        if let pic = overlayLayer.childNode(withName: "//backdrop") as? SKSpriteNode {
            let m = SkiArt.mountain.size
            let f = max(size.width / m.width, size.height / m.height)
            pic.size = CGSize(width: m.width * f, height: m.height * f)
        }
    }

    // MARK: - Every frame

    override func update(_ currentTime: TimeInterval) {
        let dt = CGFloat(lastTime == 0 ? 1.0 / 60 : min(0.05, max(0.001, currentTime - lastTime)))
        lastTime = currentTime
        stepSnowfall(dt)
        guard state == .playing else { return }

        readMouse()
        stepSkier(dt)
        spawnAhead()
        checkCollisions()
        stepYeti(dt)
        placeThings()
        refreshHUD()
    }

    private func readMouse() {
        guard let view, let window = view.window else { return }
        let inView = view.convert(window.mouseLocationOutsideOfEventStream, from: nil)
        guard view.bounds.contains(inView) else { return }
        let p = convertPoint(fromView: inView)
        if lastMouseX >= 0, abs(p.x - lastMouseX) > 2 { mouseSteering = true }
        lastMouseX = p.x
    }

    private func stepSkier(_ dt: CGFloat) {
        hopCooldown = max(0, hopCooldown - dt)
        safeT = max(0, safeT - dt)

        if crashT > 0 {
            crashT -= dt
            skiSpeed = 0
            if crashT <= 0 {
                if lives <= 0 { endRun(); return }
                skier.texture = SkiArt.skier(.ski).texture
            }
            placeSkier(dt)
            return
        }

        // Where you want to go: towards the pointer (left or right of the middle), or with the keys.
        let left = keys.contains(123) || keys.contains(0)
        let right = keys.contains(124) || keys.contains(2)
        let tuck = keys.contains(125) || keys.contains(1)
        let brake = keys.contains(126) || keys.contains(13)
        var target: CGFloat = 0
        if left || right {
            mouseSteering = false
            target = (right ? 1 : 0) - (left ? 1 : 0)
        } else if mouseSteering, lastMouseX >= 0 {
            target = max(-1, min(1, (lastMouseX - size.width / 2) / (size.width * 0.28)))
        }
        steer += (target - steer) * min(1, dt * 6)

        // Faster the further you go; tuck for more speed, or brake.
        let base = min(640, 300 + metres * 0.12)
        let wanted = base * (tuck ? 1.3 : 1) * (brake ? 0.5 : 1)
        skiSpeed += (wanted - skiSpeed) * min(1, dt * 1.2)

        distance += skiSpeed * (1 - 0.3 * abs(steer)) * dt
        skierX = max(-Self.runHalfWidth, min(Self.runHalfWidth, skierX + skiSpeed * steer * 0.6 * dt))

        if airT > 0 {
            airT = max(0, airT - dt)
            if airT == 0 { landed() }
        }
        skier.texture = SkiArt.skier(airT > 0 ? .air : (tuck ? .tuck : .ski)).texture
        // Blink while you can't crash again.
        skier.alpha = safeT > 0 && Int(safeT * 10) % 2 == 0 ? 0.45 : 1

        // Ski tracks stretch back towards you.
        trackTimer -= dt
        if airT == 0 && trackTimer <= 0 {
            trackTimer = 0.03
            for side in [-1, 1] as [CGFloat] { add(.track, x: skierX + side * 8, wy: distance - 2) }
        }
        placeSkier(dt)
    }

    private func placeSkier(_ dt: CGFloat) {
        // The camera follows the skier sideways, a little behind, so turns are easy to see.
        camX += (skierX - camX) * min(1, dt * 3.5)
        let lift: CGFloat = airT > 0 ? sin(.pi * (1 - airT / airDuration)) * airPeak : 0
        let ground = project(x: skierX, dz: Self.camBack).point
        skier.size = CGSize(width: SkiArt.skierSize.width * nearScale * 1.15, height: SkiArt.skierSize.height * nearScale * 1.15)
        skier.position = CGPoint(x: ground.x, y: ground.y + lift)
        skier.zRotation = crashT > 0 ? 0 : -steer * 0.35       // lean into the turn
        skier.zPosition = -Self.camBack + 0.5
        skierShadow.size = CGSize(width: SkiArt.shadow.size.width * nearScale, height: SkiArt.shadow.size.height * nearScale)
        skierShadow.position = CGPoint(x: ground.x, y: ground.y - 2)
        skierShadow.zPosition = -Self.camBack + 0.4
        skierShadow.alpha = airT > 0 ? 0.8 : 0
        skierShadow.setScale(max(0.5, 1 - lift / 160))
        sky.position.x = size.width / 2 - camX * 0.25
    }

    /// Puts everything on the slope where the camera sees it this frame, and drops what's behind it.
    private func placeThings() {
        let camWY = cameraWY
        things.removeAll { t in
            let dz = t.wy - camWY
            guard dz > 12 else { t.node.removeFromParent(); return true }
            let v = project(x: t.x, dz: dz)
            t.node.position = v.point
            // Things rushing past right in front of the camera are capped so they don't fill the window.
            let scale = min(v.scale, nearScale * (t.kind == .track ? 1.6 : 3))
            if let s = t.node as? SKSpriteNode {
                s.size = CGSize(width: t.baseSize.width * scale, height: t.baseSize.height * scale)
            }
            // Nearer things are drawn in front; tracks and drifts lie flat under everything.
            t.node.zPosition = t.kind == .track || t.kind == .drift ? -10_000 - dz * 0.01 : -dz
            // Things fade in out of the haze far away (a caught gift fades out on its own).
            if !(t.used && t.kind == .gift) { t.node.alpha = min(1, (Self.viewDistance - dz) / 500) }
            return false
        }
    }

    // MARK: - Jumping, crashing, scoring

    private func jump(duration: CGFloat, peak: CGFloat) {
        airT = duration
        airDuration = duration
        airPeak = peak * nearScale / 1.9
    }

    /// A little puff of snow when you land.
    private func landed() {
        ModeEffects.burst(in: self, at: CGPoint(x: skier.position.x, y: skierGroundY + 6), count: 8,
                          colours: ModeEffects.snowColours, sizes: 3...7, distance: 12...36)
    }

    private func hop() {
        guard airT == 0, crashT <= 0, hopCooldown == 0 else { return }
        hopCooldown = 0.9
        jump(duration: 0.45, peak: 34)
    }

    private func crash(_ message: String) {
        crashT = 1.2
        safeT = 2.8
        airT = 0
        steer = 0
        gatesInARow = 0
        lives -= 1
        skier.texture = SkiArt.skier(.crash).texture
        ModeEffects.burst(in: self, at: CGPoint(x: skier.position.x, y: skierGroundY + 30), count: 20,
                          colours: ModeEffects.snowColours, sizes: 5...12, distance: 30...100)
        let left = lives == 0 ? "No lives left!" : (lives == 1 ? "Last life!" : "\(lives) lives left")
        popup("\(message)  ·  \(left)", size: 22)
    }

    private func addPoints(_ points: Int, _ text: String) {
        bonus += points
        popup("+\(points)  \(text)", size: 20)
    }

    private func popup(_ text: String, size: CGFloat, hold: TimeInterval = 0.5) {
        ModeEffects.floatText(in: self, text, at: CGPoint(x: self.size.width / 2, y: skierGroundY + 150 * nearScale / 1.9),
                              size: size, hold: hold, screenWidth: self.size.width)
    }

    private func checkCollisions() {
        guard crashT <= 0 else { return }
        let inAir = airT > 0
        for t in things where !t.used {
            let dy = t.wy - distance          // positive: still ahead of the skier
            guard dy > -30, dy < 40 else { continue }
            let dx = t.x - skierX
            switch t.kind {
            case .pine, .bigPine:
                let reach: CGFloat = t.kind == .bigPine ? 16 : 13
                if !inAir, safeT == 0, abs(dx) < reach, dy > -6, dy < 10 { t.used = true; crash("Thwack! A tree") }
            case .rock:
                if !inAir, safeT == 0, abs(dx) < 17, dy > -6, dy < 9 { t.used = true; crash("Ouch! A rock") }
            case .mogul:
                if !inAir, abs(dx) < 20, abs(dy) < 8 {
                    t.used = true
                    skiSpeed *= 0.82
                    jump(duration: 0.25, peak: 12)
                }
            case .ramp:
                if !inAir, abs(dx) < 28, dy > -4, dy < 14 {
                    t.used = true
                    jump(duration: 1.0, peak: 80)
                    addPoints(50, "Big air!")
                }
            case .gift:
                if abs(dx) < 24, abs(dy) < 18 {
                    t.used = true
                    t.node.run(.sequence([.fadeOut(withDuration: 0.2), .removeFromParent()]))
                    ModeEffects.burst(in: self, at: CGPoint(x: skier.position.x, y: skier.position.y + 40), count: 14)
                    addPoints(30, "Gift!")
                }
            case .gate:
                if dy <= 0 {
                    t.used = true
                    if abs(dx) < Self.gateHalfGap - 6 {
                        gatesInARow += 1
                        let points = 25 * min(gatesInARow, 4)
                        addPoints(points, gatesInARow >= 2 ? "Gate  ·  \(gatesInARow) in a row" : "Gate!")
                    } else {
                        gatesInARow = 0
                        popup("Missed the gate", size: 18)
                    }
                }
            case .flag, .drift, .track:
                break
            }
        }
    }

    // MARK: - The slope

    /// Adds rows of trees, rocks, bumps, jumps, gates and gifts far ahead, where they appear out of the haze.
    private func spawnAhead() {
        let farWY = distance + Self.viewDistance
        while nextRowWY < farWY {
            spawnRow(at: nextRowWY)
            let crowd = max(0.5, 1 - metres / 6000)
            nextRowWY += CGFloat.random(in: 60...130) * crowd
        }
    }

    private func spawnRow(at wy: CGFloat) {
        let edge = Self.runHalfWidth
        var used: [CGFloat] = []
        func free(_ x: CGFloat, _ room: CGFloat) -> Bool { used.allSatisfy { abs($0 - x) > room } }

        // Forest on both sides of the run, and drifts in the snow that show your speed.
        for side in [-1, 1] as [CGFloat] where Double.random(in: 0...1) < 0.75 {
            add(Bool.random() ? .bigPine : .pine, x: side * CGFloat.random(in: (edge + 40)...(edge + 170)),
                wy: wy + CGFloat.random(in: -25...25))
        }
        for _ in 0..<2 { add(.drift, x: CGFloat.random(in: -edge...edge), wy: wy + CGFloat.random(in: -40...40)) }

        let count = Int.random(in: 1...(metres > 800 ? 3 : 2))
        for _ in 0..<count {
            let kind: Kind
            switch Int.random(in: 0..<100) {
            case ..<30: kind = .pine
            case ..<42: kind = .bigPine
            case ..<52: kind = .rock
            case ..<64: kind = .mogul
            case ..<76: kind = .gift
            case ..<82: kind = .ramp
            case ..<90: kind = .gate
            default: kind = .drift
            }
            if kind == .gate {
                let x = CGFloat.random(in: (-edge + 80)...(edge - 80))
                guard free(x, Self.gateHalfGap + 40) else { continue }
                add(.gate, x: x, wy: wy)
                add(.flag, x: x - Self.gateHalfGap, wy: wy, red: true)
                add(.flag, x: x + Self.gateHalfGap, wy: wy, red: false)
                used.append(x)
                continue
            }
            for _ in 0..<4 {
                let x = CGFloat.random(in: -edge...edge)
                if free(x, 60) {
                    add(kind, x: x, wy: wy + CGFloat.random(in: -15...15))
                    used.append(x)
                    break
                }
            }
        }
    }

    private func add(_ kind: Kind, x: CGFloat, wy: CGFloat, red: Bool = true) {
        let art: SkiArt.Art?
        switch kind {
        case .pine: art = SkiArt.pine(big: false)
        case .bigPine: art = SkiArt.pine(big: true)
        case .rock: art = SkiArt.rock
        case .mogul: art = SkiArt.mogul
        case .ramp: art = SkiArt.ramp
        case .flag: art = SkiArt.flag(red: red)
        case .drift: art = SkiArt.drift
        case .track: art = SkiArt.track
        case .gift, .gate: art = nil
        }
        let node: SKNode
        var base = CGSize.zero
        if let art {
            let s = SKSpriteNode(texture: art.texture)
            base = art.size
            // Stand things on their base. (Flags stand on their pole.)
            s.anchorPoint = kind == .flag ? CGPoint(x: 6 / art.size.width, y: 3 / art.size.height)
                : CGPoint(x: 0.5, y: min(0.5, 6 / art.size.height))
            node = s
        } else if kind == .gift {
            let s = SKSpriteNode(texture: CatchItemArt.texture(.gift, variant: Int.random(in: 0...3)))
            base = CatchItemKind.gift.size
            s.anchorPoint = CGPoint(x: 0.5, y: 0.05)
            node = s
        } else {
            node = SKNode()           // a gate is just the line between its two flags
        }
        node.alpha = 0
        world.addChild(node)
        things.append(Thing(kind: kind, node: node, x: x, wy: wy, baseSize: base))
    }

    // MARK: - The yeti

    private func stepYeti(_ dt: CGFloat) {
        if yeti == nil {
            guard metres >= nextYetiMetres, crashT <= 0 else { return }
            let y = SKSpriteNode(texture: FrostImpArt.texture(.walk(0)))
            y.anchorPoint = CGPoint(x: 0.5, y: 0.05)
            y.isHidden = true
            world.addChild(y)
            yeti = y
            yetiX = skierX + CGFloat.random(in: -120...120)
            yetiWY = distance - Self.camBack - 280      // behind you, out of sight
            yetiT = 0
            yetiLeaving = false
            popup("A YETI is chasing you! Tuck (↓) and ski for your life!", size: 22, hold: 1.2)
            return
        }
        guard let y = yeti else { return }
        yetiT += dt
        let gapMetres = (distance - yetiWY) / Self.pointsPerMetre

        if yetiLeaving {
            yetiWY -= 300 * dt
            y.alpha -= dt
            if y.alpha <= 0 { dismissYeti(); return }
        } else {
            // It runs a little slower than you can when you tuck.
            let yetiSpeed = min(700, 470 + metres * 0.04)
            yetiWY += yetiSpeed * dt
            yetiX += max(-220 * dt, min(220 * dt, skierX - yetiX))
            y.texture = FrostImpArt.texture(.walk(Int(yetiT * 8) % 4))

            if distance - yetiWY < 8, abs(yetiX - skierX) < 34, crashT <= 0, safeT == 0 {
                crash("The yeti got you!")
                yetiLeaving = true
                y.texture = FrostImpArt.texture(.reach)
            } else if yetiT > 14 || (yetiT > 3 && gapMetres > 90) {
                yetiLeaving = true
                bonus += 100
                popup("You escaped the yeti!  +100", size: 22, hold: 0.8)
            }
        }

        // It only comes into view once it has caught up with the camera; until then a warning says how close it is.
        let dz = yetiWY - cameraWY
        if dz > 14 {
            let v = project(x: yetiX, dz: dz)
            let scale = min(v.scale, nearScale * 2.2) * 1.3
            y.isHidden = false
            y.size = CGSize(width: FrostImpArt.size.width * scale, height: FrostImpArt.size.height * scale)
            y.position = v.point
            y.zPosition = -dz
        } else {
            y.isHidden = true
        }
        yetiWarning.isHidden = yetiLeaving
        if !yetiLeaving { yetiWarning.text = "⚠︎ Yeti behind you!  \(max(0, Int(gapMetres))) m" }
    }

    private func dismissYeti() {
        yeti?.removeFromParent()
        yeti = nil
        yetiWarning.isHidden = true
        nextYetiMetres = metres + 1200
    }

    // MARK: - Snowfall

    private func makeSnowfall() {
        for _ in 0..<120 {
            let f = SKSpriteNode(texture: SnowTextures.shared.dot)
            let d = CGFloat.random(in: 2...6)
            f.size = CGSize(width: d, height: d)
            f.alpha = CGFloat.random(in: 0.55...0.95)
            f.position = CGPoint(x: CGFloat.random(in: 0...2000), y: CGFloat.random(in: 0...1400))
            snowLayer.addChild(f)
            flakes.append((f, d * 14 + CGFloat.random(in: 10...30), CGFloat.random(in: -18...18)))
        }
    }

    private func stepSnowfall(_ dt: CGFloat) {
        // While you ski, the snow streams past you, spreading out from the middle.
        let rush = state == .playing ? skiSpeed * 0.35 : 0
        let cx = size.width / 2
        for f in flakes {
            var p = f.node.position
            p.y -= (f.fall + rush * 0.4) * dt
            p.x += (f.sway + (p.x - cx) / max(1, size.width) * rush) * dt
            if p.y < -10 { p.y = size.height + 10; p.x = CGFloat.random(in: 0...max(1, size.width)) }
            if p.x < -10 || p.x > size.width + 10 { p.x = CGFloat.random(in: 0...max(1, size.width)); p.y = size.height + 10 }
            f.node.position = p
        }
    }

    // MARK: - Score bar

    private func refreshHUD() {
        if hud == nil {
            let h = GameHUD(maxLives: Self.maxLives)
            hudLayer.addChild(h)
            hud = h
            layout()
        }
        hud?.update(lives: max(0, lives), score: score)
        distanceLabel.text = "\(Int(metres).formatted()) m"
        speedLabel.text = "\(Int(skiSpeed * 0.18)) km/h"
    }

    private static func label(size: CGFloat, align: SKLabelHorizontalAlignmentMode) -> SKLabelNode {
        let l = SKLabelNode(text: "")
        l.fontName = "AvenirNext-Bold"
        l.fontSize = size
        l.fontColor = .white
        l.horizontalAlignmentMode = align
        l.verticalAlignmentMode = .center
        return l
    }

    // MARK: - Title, pause and game over cards

    private func card(lines: [(String, CGFloat, NSColor)], width: CGFloat) -> SKNode {
        let node = SKNode()
        let height = lines.reduce(CGFloat(40)) { $0 + $1.1 * 1.55 }
        let bg = SKShapeNode(rectOf: CGSize(width: width, height: height), cornerRadius: 22)
        bg.fillColor = NSColor(red: 0.1, green: 0.16, blue: 0.32, alpha: 0.82)
        bg.strokeColor = NSColor(white: 1, alpha: 0.25)
        bg.lineWidth = 1.5
        node.addChild(bg)
        var y = height / 2 - 20
        for (text, size, colour) in lines {
            y -= size * 1.55 / 2
            let l = SKLabelNode(text: text)
            l.fontName = size >= 30 ? "AvenirNext-Heavy" : "AvenirNext-DemiBold"
            l.fontSize = size
            l.fontColor = colour
            l.verticalAlignmentMode = .center
            l.position = CGPoint(x: 0, y: y)
            node.addChild(l)
            y -= size * 1.55 / 2
        }
        return node
    }

    private func showTitle() {
        overlayLayer.removeAllChildren()
        let holder = SKNode()
        let pic = SKSpriteNode(texture: SkiArt.mountain.texture)
        pic.name = "backdrop"
        pic.zPosition = -1
        holder.addChild(pic)
        let best = SkiStats.shared.bestScore
        let white = NSColor.white, soft = NSColor(white: 1, alpha: 0.8), gold = NSColor(red: 1, green: 0.85, blue: 0.45, alpha: 1)
        var lines: [(String, CGFloat, NSColor)] = [
            ("Ski Run", 46, white),
            ("Race down the snowy mountain!", 19, soft),
            ("Dodge pines and rocks · fly off jumps · ski through gates · grab gifts", 15, soft),
            ("…and stay ahead of the yeti chasing you.", 15, soft),
            (" ", 8, soft),
            ("Steer: move the mouse, or ← →    Faster: ↓    Slow down: ↑", 15, white),
            ("Hop: Space or click    Pause: Esc", 15, white),
            (" ", 8, soft),
        ]
        if best > 0 {
            lines.append(("Best score \(best.formatted())  ·  longest run \(SkiStats.shared.bestDistance.formatted()) m", 16, gold))
        }
        lines.append(("Click or press Space to start", 22, gold))
        let c = card(lines: lines, width: 640)
        holder.addChild(c)
        c.run(.repeatForever(.sequence([.moveBy(x: 0, y: 4, duration: 1.2), .moveBy(x: 0, y: -4, duration: 1.2)])))
        overlayLayer.addChild(holder)
        layout()
    }

    private func showPause() {
        overlayLayer.removeAllChildren()
        overlayLayer.addChild(card(lines: [("Paused", 34, NSColor.white),
                                           ("Press Esc, Space or click to keep skiing", 17, NSColor(white: 1, alpha: 0.85)),
                                           ("Press E to end the run", 15, NSColor(white: 1, alpha: 0.7))],
                                   width: 460))
        layout()
    }

    private func showGameOver(newBest: Bool) {
        overlayLayer.removeAllChildren()
        let gold = NSColor(red: 1, green: 0.85, blue: 0.45, alpha: 1), soft = NSColor(white: 1, alpha: 0.85)
        var lines: [(String, CGFloat, NSColor)] = [
            ("Wipeout!", 40, NSColor.white),
            ("Score \(score.formatted())", 30, gold),
            ("\(Int(metres).formatted()) m down the mountain", 17, soft),
        ]
        lines.append(newBest ? ("New best score!", 20, gold)
                             : ("Best score \(SkiStats.shared.bestScore.formatted())", 17, soft))
        lines += [(" ", 6, soft), ("Click or press Space to ski again", 19, NSColor.white)]
        overlayLayer.addChild(card(lines: lines, width: 520))
        layout()
    }

    // MARK: - Starting and stopping

    private func startRun() {
        things.forEach { $0.node.removeFromParent() }
        things.removeAll()
        if yeti != nil { yeti?.removeFromParent(); yeti = nil }
        yetiWarning.isHidden = true
        overlayLayer.removeAllChildren()

        distance = 0
        skiSpeed = 120
        steer = 0
        airT = 0
        crashT = 0
        safeT = 0
        lives = Self.maxLives
        bonus = 0
        gatesInARow = 0
        skierX = 0
        camX = 0
        lastMouseX = -1
        mouseSteering = true
        nextRowWY = 260               // a clear stretch to get going
        nextYetiMetres = 1500
        skier.isHidden = false
        skier.alpha = 1
        hudLayer.isHidden = false
        state = .playing
        spawnAhead()
        placeSkier(0)
        placeThings()
        refreshHUD()
        popup("Go!", size: 30)
    }

    private func endRun() {
        state = .over
        yetiWarning.isHidden = true
        let newBest = SkiStats.shared.record(score: score, metres: Int(metres))
        Analytics.shared.send("Game.ended", ["game": "skiRun", "score": "\(score)", "metres": "\(Int(metres))",
                                             "newBest": newBest ? "true" : "false"])
        showGameOver(newBest: newBest)
    }

    /// True while a run is going (playing or paused), for the Pause and End Game menu items.
    var isInRun: Bool { state == .playing || state == .paused }
    var isRunPaused: Bool { state == .paused }

    /// Pause Game / Resume Game from the menu.
    func togglePause() {
        if state == .playing { pauseIfPlaying() } else if state == .paused { resume() }
    }

    /// End Game from the menu (or E while paused): stops the run and shows the score.
    func endRunNow() {
        guard isInRun else { return }
        keys.removeAll()
        endRun()
    }

    func pauseIfPlaying() {
        guard state == .playing else { return }
        state = .paused
        keys.removeAll()
        showPause()
    }

    private func resume() {
        overlayLayer.removeAllChildren()
        state = .playing
        lastTime = 0
    }

    // MARK: - Input (from SkiRunView)

    func keyChanged(_ code: UInt16, down: Bool, isRepeat: Bool) {
        if down { keys.insert(code) } else { keys.remove(code) }
        guard down, !isRepeat else { return }
        switch code {
        case 53, 35:   // Esc, P
            if state == .playing { pauseIfPlaying() } else if state == .paused { resume() }
        case 49, 36:   // Space, Return
            press()
        case 14:       // E ends the run while paused
            if state == .paused { endRunNow() }
        default:
            break
        }
    }

    override func mouseDown(with event: NSEvent) {
        // The ⓘ beside the hearts: pause and show how to play.
        if state == .playing || state == .paused, hud?.infoHit(event.location(in: hudLayer)) == true {
            pauseIfPlaying()
            GameIntro.skiRun.show()
            return
        }
        press()
    }

    private func press() {
        switch state {
        case .title, .over: startRun()
        case .paused: resume()
        case .playing: hop()
        }
    }
}
