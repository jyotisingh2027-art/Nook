import AppKit
import SpriteKit

/// Ski Run: race down a snowy mountain while it snows. Steer with the mouse or the arrow keys,
/// dodge pines and rocks, fly off jumps, ski through slalom gates, grab gifts, and stay ahead
/// of the yeti. Three lives; the run gets faster the further you go.
///
/// The camera looks down the slope from above. The skier stays near the top of the window and
/// the mountain scrolls up past them. Positions down the mountain ("wy") are in points; 8 points
/// make a metre.
final class SkiRunScene: SKScene {

    private enum State { case title, playing, paused, over }
    private enum Kind { case pine, bigPine, rock, mogul, ramp, gate, gift, drift }

    private final class Thing {
        let kind: Kind
        let node: SKNode
        let x: CGFloat
        let wy: CGFloat
        var used = false
        init(kind: Kind, node: SKNode, x: CGFloat, wy: CGFloat) {
            self.kind = kind; self.node = node; self.x = x; self.wy = wy
        }
    }

    private static let pointsPerMetre: CGFloat = 8
    private static let maxLives = 3
    private static let gateHalfGap: CGFloat = 70

    private var state = State.title
    private var lastTime: TimeInterval = 0

    // Layers
    private let world = SKNode()          // everything on the slope, including the skier
    private let snowLayer = SKNode()      // falling snow, in front of everything
    private let hudLayer = SKNode()
    private let overlayLayer = SKNode()   // title, pause and game over cards (snow falls in front)

    // The skier
    private let skier = SKSpriteNode(texture: SkiArt.skier(.ski).texture)
    private let skierShadow = SKSpriteNode(texture: SkiArt.shadow.texture)
    private var skierX: CGFloat = 0
    private var distance: CGFloat = 0     // how far down the mountain, in points
    private var skiSpeed: CGFloat = 0   // along the slope, points per second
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
    private var tracks: [(node: SKSpriteNode, wy: CGFloat)] = []
    private var nextRowWY: CGFloat = 0

    // The yeti
    private var yeti: SKSpriteNode?
    private var yetiPos = CGPoint.zero    // in window coordinates
    private var yetiT: CGFloat = 0
    private var yetiLeaving = false
    private var nextYetiMetres: CGFloat = 1500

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
    /// The skier's height on screen: near the top, so you can see what's coming.
    private var skierScreenY: CGFloat { size.height * 0.7 }

    // MARK: - Setup

    override func didMove(to view: SKView) {
        backgroundColor = NSColor(red: 0.95, green: 0.97, blue: 1, alpha: 1)
        guard world.parent == nil else { layout(); return }
        world.zPosition = 10
        snowLayer.zPosition = 40
        hudLayer.zPosition = 50
        overlayLayer.zPosition = 35       // under the falling snow, so it snows on the mountain
        [world, snowLayer, hudLayer, overlayLayer].forEach { addChild($0) }

        skierShadow.size = SkiArt.shadow.size
        skierShadow.alpha = 0
        world.addChild(skierShadow)
        skier.size = SkiArt.skierSize
        skier.anchorPoint = CGPoint(x: SkiArt.skierFeet.x / SkiArt.skierSize.width, y: SkiArt.skierFeet.y / SkiArt.skierSize.height)
        skier.isHidden = true
        world.addChild(skier)

        hudLayer.addChild(distanceLabel)
        hudLayer.addChild(speedLabel)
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
        world.position = CGPoint(x: 0, y: skierScreenY + distance)
        hud?.position = CGPoint(x: size.width / 2, y: size.height - 30)
        distanceLabel.position = CGPoint(x: 20, y: size.height - 34)
        speedLabel.position = CGPoint(x: size.width - 20, y: size.height - 34)
        for child in overlayLayer.children { child.position = CGPoint(x: size.width / 2, y: size.height / 2) }
        if let backdrop = overlayLayer.childNode(withName: "//backdrop") as? SKSpriteNode {
            let art = SkiArt.mountain.size
            let k = max(size.width / art.width, size.height / art.height)
            backdrop.size = CGSize(width: art.width * k, height: art.height * k)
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
        cleanUp()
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
            placeSkier()
            return
        }

        // Where you want to go: towards the pointer, or with the arrow keys.
        let left = keys.contains(123) || keys.contains(0)
        let right = keys.contains(124) || keys.contains(2)
        let tuck = keys.contains(125) || keys.contains(1)
        let brake = keys.contains(126) || keys.contains(13)
        var target: CGFloat = 0
        if left || right {
            mouseSteering = false
            target = (right ? 1 : 0) - (left ? 1 : 0)
        } else if mouseSteering, lastMouseX >= 0 {
            target = max(-1, min(1, (lastMouseX - skierX) / 160))
        }
        steer += (target - steer) * min(1, dt * 6)

        // Faster the further you go; tuck for more speed, or brake.
        let base = min(640, 300 + metres * 0.12)
        let wanted = base * (tuck ? 1.3 : 1) * (brake ? 0.5 : 1)
        skiSpeed += (wanted - skiSpeed) * min(1, dt * 1.2)

        let down = skiSpeed * (1 - 0.45 * abs(steer))
        skierX = max(24, min(size.width - 24, skierX + skiSpeed * steer * 0.75 * dt))
        distance += down * dt
        world.position = CGPoint(x: 0, y: skierScreenY + distance)

        if airT > 0 {
            airT = max(0, airT - dt)
            if airT == 0 { landed() }
        }

        // Pose: in the air, tucked, or skiing.
        if airT > 0 {
            skier.texture = SkiArt.skier(.air).texture
        } else {
            skier.texture = SkiArt.skier(tuck ? .tuck : .ski).texture
        }
        // Blink while you can't crash again.
        skier.alpha = safeT > 0 && Int(safeT * 10) % 2 == 0 ? 0.45 : 1

        // Ski tracks in the snow.
        trackTimer -= dt
        if airT == 0 && trackTimer <= 0 {
            trackTimer = 0.022
            let angle = steer * 0.7
            for side in [-1, 1] as [CGFloat] {
                let t = SKSpriteNode(texture: SkiArt.track.texture)
                t.size = SkiArt.track.size
                t.position = CGPoint(x: skierX + side * 7 * cos(angle), y: -distance + 4 + side * 7 * sin(angle))
                t.zPosition = -1
                world.addChild(t)
                tracks.append((t, distance))
            }
        }
        placeSkier()
    }

    private func placeSkier() {
        let lift: CGFloat = airT > 0 ? sin(.pi * (1 - airT / airDuration)) * airPeak : 0
        skier.position = CGPoint(x: skierX, y: -distance + lift)
        skier.zRotation = crashT > 0 ? 0 : steer * 0.7
        skier.setScale(1 + lift / 160)
        skier.zPosition = depth(distance) + 0.00005
        skierShadow.position = CGPoint(x: skierX, y: -distance - 2)
        skierShadow.zPosition = skier.zPosition - 0.00002
        skierShadow.alpha = airT > 0 ? 0.8 : 0
        skierShadow.setScale(max(0.5, 1 - lift / 120))
    }

    /// Things further down the slope are drawn in front of things higher up.
    private func depth(_ wy: CGFloat) -> CGFloat { wy * 0.0001 }

    // MARK: - Jumping, crashing, scoring

    private func jump(duration: CGFloat, peak: CGFloat) {
        airT = duration
        airDuration = duration
        airPeak = peak
    }

    /// A little puff of snow when you land.
    private func landed() {
        ModeEffects.burst(in: self, at: CGPoint(x: skierX, y: skierScreenY + 4), count: 8,
                          colours: ModeEffects.snowColours, sizes: 3...6, distance: 10...30)
    }

    private func hop() {
        guard airT == 0, crashT <= 0, hopCooldown == 0 else { return }
        hopCooldown = 0.9
        jump(duration: 0.45, peak: 20)
    }

    private func crash(_ message: String) {
        crashT = 1.2
        safeT = 2.8
        airT = 0
        steer = 0
        gatesInARow = 0
        lives -= 1
        skier.texture = SkiArt.skier(.crash).texture
        ModeEffects.burst(in: self, at: CGPoint(x: skierX, y: skierScreenY + 10), count: 18,
                          colours: ModeEffects.snowColours, sizes: 4...10, distance: 25...80)
        let left = lives == 0 ? "No lives left!" : (lives == 1 ? "Last life!" : "\(lives) lives left")
        popup("\(message)  ·  \(left)", size: 22)
    }

    private func addPoints(_ points: Int, _ text: String) {
        bonus += points
        popup("+\(points)  \(text)", size: 20)
    }

    private func popup(_ text: String, size: CGFloat, hold: TimeInterval = 0.5) {
        ModeEffects.floatText(in: self, text, at: CGPoint(x: skierX, y: skierScreenY + 70), size: size, hold: hold,
                              screenWidth: self.size.width)
    }

    private func checkCollisions() {
        guard crashT <= 0 else { return }
        let inAir = airT > 0
        for t in things where !t.used {
            let dy = t.wy - distance          // positive: still below the skier
            guard dy > -30, dy < 40 else { continue }
            let dx = t.x - skierX
            switch t.kind {
            case .pine, .bigPine:
                let reach: CGFloat = t.kind == .bigPine ? 15 : 12
                if !inAir, safeT == 0, abs(dx) < reach, dy > -8, dy < 12 { t.used = true; crash("Thwack! A tree") }
            case .rock:
                if !inAir, safeT == 0, abs(dx) < 16, dy > -6, dy < 9 { t.used = true; crash("Ouch! A rock") }
            case .mogul:
                if !inAir, abs(dx) < 20, abs(dy) < 8 {
                    t.used = true
                    skiSpeed *= 0.82
                    jump(duration: 0.25, peak: 9)
                }
            case .ramp:
                if !inAir, abs(dx) < 28, dy > -4, dy < 14 {
                    t.used = true
                    jump(duration: 1.0, peak: 56)
                    addPoints(50, "Big air!")
                }
            case .gift:
                if abs(dx) < 22, abs(dy - 10) < 20 {
                    t.used = true
                    t.node.run(.sequence([.group([.scale(to: 1.6, duration: 0.2), .fadeOut(withDuration: 0.2)]), .removeFromParent()]))
                    ModeEffects.burst(in: self, at: CGPoint(x: t.x, y: skierScreenY - dy + 10), count: 14)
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
            case .drift:
                break
            }
        }
    }

    // MARK: - The slope

    /// Adds rows of trees, rocks, bumps, jumps, gates and gifts just below the bottom of the window.
    private func spawnAhead() {
        let bottomWY = distance + skierScreenY + 80
        while nextRowWY < bottomWY {
            spawnRow(at: nextRowWY)
            let crowd = max(0.5, 1 - metres / 6000)
            nextRowWY += CGFloat.random(in: 60...130) * crowd
        }
    }

    private func spawnRow(at wy: CGFloat) {
        let w = size.width
        var used: [CGFloat] = []
        func free(_ x: CGFloat, _ room: CGFloat) -> Bool { used.allSatisfy { abs($0 - x) > room } }

        // The edges of the run are lined with pines.
        if Double.random(in: 0...1) < 0.5 {
            let x = Bool.random() ? CGFloat.random(in: 8...40) : CGFloat.random(in: (w - 40)...(w - 8))
            add(Bool.random() ? .bigPine : .pine, x: x, wy: wy + CGFloat.random(in: -20...20))
            used.append(x)
        }

        let count = Int.random(in: 1...(metres > 800 ? 3 : 2))
        for _ in 0..<count {
            let roll = Int.random(in: 0..<100)
            let kind: Kind
            switch roll {
            case ..<30: kind = .pine
            case ..<42: kind = .bigPine
            case ..<52: kind = .rock
            case ..<64: kind = .mogul
            case ..<74: kind = .gift
            case ..<79: kind = .ramp
            case ..<86: kind = .gate
            default: kind = .drift
            }
            if kind == .gate {
                guard w > 360 else { continue }
                let x = CGFloat.random(in: 120...(w - 120))
                guard free(x, Self.gateHalfGap + 40) else { continue }
                add(.gate, x: x, wy: wy)
                used.append(x)
                continue
            }
            for _ in 0..<4 {
                let x = CGFloat.random(in: 50...max(51, w - 50))
                if free(x, 60) {
                    add(kind, x: x, wy: wy + CGFloat.random(in: -15...15))
                    used.append(x)
                    break
                }
            }
        }
    }

    private func add(_ kind: Kind, x: CGFloat, wy: CGFloat) {
        let node: SKNode
        switch kind {
        case .gate:
            let gate = SKNode()
            for (red, side) in [(true, -1), (false, 1)] as [(Bool, CGFloat)] {
                let art = SkiArt.flag(red: red)
                let f = SKSpriteNode(texture: art.texture)
                f.size = art.size
                f.anchorPoint = CGPoint(x: 6 / art.size.width, y: 3 / art.size.height)
                f.position = CGPoint(x: side * Self.gateHalfGap, y: 0)
                gate.addChild(f)
            }
            node = gate
        case .gift:
            let s = SKSpriteNode(texture: CatchItemArt.texture(.gift, variant: Int.random(in: 0...3)))
            s.size = CatchItemKind.gift.size
            s.anchorPoint = CGPoint(x: 0.5, y: 0.1)
            s.run(.repeatForever(.sequence([.moveBy(x: 0, y: 4, duration: 0.5), .moveBy(x: 0, y: -4, duration: 0.5)])))
            node = s
        default:
            let art: SkiArt.Art
            switch kind {
            case .pine: art = SkiArt.pine(big: false)
            case .bigPine: art = SkiArt.pine(big: true)
            case .rock: art = SkiArt.rock
            case .mogul: art = SkiArt.mogul
            case .ramp: art = SkiArt.ramp
            default: art = SkiArt.drift
            }
            let s = SKSpriteNode(texture: art.texture)
            s.size = art.size
            s.anchorPoint = CGPoint(x: 0.5, y: min(0.5, 6 / art.size.height))
            node = s
        }
        node.position = CGPoint(x: x, y: -wy)
        node.zPosition = kind == .drift || kind == .mogul || kind == .ramp ? -0.5 : depth(wy)
        world.addChild(node)
        things.append(Thing(kind: kind, node: node, x: x, wy: wy))
    }

    /// Forgets everything that has scrolled off the top.
    private func cleanUp() {
        let topWY = distance - (size.height - skierScreenY) - 120
        things.removeAll { t in
            guard t.wy < topWY else { return false }
            t.node.removeFromParent()
            return true
        }
        tracks.removeAll { t in
            guard t.wy < topWY else { return false }
            t.node.removeFromParent()
            return true
        }
    }

    // MARK: - The yeti

    private func stepYeti(_ dt: CGFloat) {
        if yeti == nil {
            guard metres >= nextYetiMetres, crashT <= 0 else { return }
            let y = SKSpriteNode(texture: FrostImpArt.texture(.walk(0)))
            y.size = CGSize(width: FrostImpArt.size.width * 1.3, height: FrostImpArt.size.height * 1.3)
            y.anchorPoint = CGPoint(x: 0.5, y: 0.05)
            y.zPosition = 30
            yetiPos = CGPoint(x: CGFloat.random(in: 80...max(81, size.width - 80)), y: size.height + 40)
            y.position = yetiPos
            addChild(y)
            yeti = y
            yetiT = 0
            yetiLeaving = false
            popup("A YETI! Tuck (↓) and ski for your life!", size: 24, hold: 1.2)
            return
        }
        guard let y = yeti else { return }
        yetiT += dt
        let down = skiSpeed * (1 - 0.45 * abs(steer))

        if yetiLeaving {
            yetiPos.y += 420 * dt
            y.alpha -= dt
            if yetiPos.y > size.height + 150 || y.alpha <= 0 { dismissYeti() }
        } else {
            // It runs down the mountain a little slower than you can when you tuck.
            let yetiSpeed = min(700, 470 + metres * 0.04)
            yetiPos.y -= (yetiSpeed - down) * dt
            yetiPos.y = min(yetiPos.y, size.height + 140)
            let dx = skierX - yetiPos.x
            yetiPos.x += max(-300 * dt, min(300 * dt, dx))
            y.texture = FrostImpArt.texture(.walk(Int(yetiT * 8) % 4))
            y.xScale = dx < 0 ? -1 : 1

            if hypot(yetiPos.x - skierX, yetiPos.y - skierScreenY) < 36, crashT <= 0, safeT == 0 {
                crash("The yeti got you!")
                yetiLeaving = true
                y.texture = FrostImpArt.texture(.reach)
            } else if yetiT > 14 || (yetiT > 3 && yetiPos.y >= size.height + 140) {
                yetiLeaving = true
                popup("You escaped the yeti!  +100", size: 22, hold: 0.8)
                bonus += 100
            }
        }
        y.position = yetiPos
    }

    private func dismissYeti() {
        yeti?.removeFromParent()
        yeti = nil
        nextYetiMetres = metres + 1200
    }

    // MARK: - Snowfall

    private func makeSnowfall() {
        for _ in 0..<110 {
            let f = SKSpriteNode(texture: SnowTextures.shared.dot)
            let d = CGFloat.random(in: 2...5.5)
            f.size = CGSize(width: d, height: d)
            f.alpha = CGFloat.random(in: 0.55...0.95)
            f.position = CGPoint(x: CGFloat.random(in: 0...2000), y: CGFloat.random(in: 0...1400))
            snowLayer.addChild(f)
            flakes.append((f, d * 14 + CGFloat.random(in: 10...30), CGFloat.random(in: -18...18)))
        }
    }

    private func stepSnowfall(_ dt: CGFloat) {
        // While you ski the snow seems to rush up past you, like the slope does.
        let rush = state == .playing ? skiSpeed * 0.25 : 0
        for f in flakes {
            var p = f.node.position
            p.y += (rush - f.fall) * dt
            p.x += f.sway * dt
            if p.y < -10 { p.y = size.height + 10; p.x = CGFloat.random(in: 0...size.width) }
            if p.y > size.height + 12 { p.y = -8; p.x = CGFloat.random(in: 0...size.width) }
            if p.x < -10 { p.x = size.width + 8 }
            if p.x > size.width + 10 { p.x = -8 }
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
        let m = Int(metres)
        distanceLabel.text = "\(m.formatted()) m"
        speedLabel.text = "\(Int(skiSpeed * 0.18)) km/h"
    }

    private static func label(size: CGFloat, align: SKLabelHorizontalAlignmentMode) -> SKLabelNode {
        let l = SKLabelNode(text: "")
        l.fontName = "AvenirNext-Bold"
        l.fontSize = size
        l.fontColor = NSColor(red: 0.16, green: 0.24, blue: 0.42, alpha: 1)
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
        let backdrop = SKSpriteNode(texture: SkiArt.mountain.texture)
        backdrop.name = "backdrop"
        backdrop.zPosition = -1
        holder.addChild(backdrop)
        let best = SkiStats.shared.bestScore
        let white = NSColor.white, soft = NSColor(white: 1, alpha: 0.8), gold = NSColor(red: 1, green: 0.85, blue: 0.45, alpha: 1)
        var lines: [(String, CGFloat, NSColor)] = [
            ("Ski Run", 46, white),
            ("Race down the snowy mountain!", 19, soft),
            ("Dodge pines and rocks · fly off jumps · ski through gates · grab gifts", 15, soft),
            ("…and keep ahead of the yeti.", 15, soft),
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
        overlayLayer.addChild(card(lines: [("Paused", 34, NSColor.white), ("Press Esc, Space or click to keep skiing", 17, NSColor(white: 1, alpha: 0.85))],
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
        tracks.forEach { $0.node.removeFromParent() }
        tracks.removeAll()
        if yeti != nil { yeti?.removeFromParent(); yeti = nil }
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
        skierX = size.width / 2
        lastMouseX = -1
        mouseSteering = true
        nextRowWY = 220
        nextYetiMetres = 1500
        skier.isHidden = false
        skier.alpha = 1
        hudLayer.isHidden = false
        state = .playing
        // Fill the slope below the skier so it isn't empty at the start.
        spawnAhead()
        placeSkier()
        refreshHUD()
        popup("Go!", size: 30)
    }

    private func endRun() {
        state = .over
        let newBest = SkiStats.shared.record(score: score, metres: Int(metres))
        showGameOver(newBest: newBest)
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
        default:
            break
        }
    }

    override func mouseDown(with event: NSEvent) { press() }

    private func press() {
        switch state {
        case .title, .over: startRun()
        case .paused: resume()
        case .playing: hop()
        }
    }
}
