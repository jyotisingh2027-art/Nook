import AppKit
import SceneKit
import SwiftUI

/// The photo booth as a real 3D place: a snowy street, the booth, its curtain, and the machine inside.
/// You always see it through one pair of eyes: walk up, step in, look at the screen, look down at the tray.
final class BoothWorld {
    let scene = SCNScene()
    let cameraNode = SCNNode()
    private let outside = SCNNode()
    private var curtains: [SCNNode] = []
    private let strip = SCNNode()
    private let ringGlow = SCNMaterial()
    private var calm: DispatchWorkItem?
    private var flakes: SCNNode?
    private var bulbs: [(SCNMaterial, Double)] = []

    // The machine's screen, in metres.
    static let screenSize = CGSize(width: 1.7, height: 1.0)
    static let screenY: CGFloat = 1.62, wallZ: CGFloat = -1.5
    static let fov: CGFloat = 50
    static let walkTime = 6.6
    private static let eyeLift: CGFloat = 0.1

    private(set) var aspect: CGFloat = 1.55
    private(set) var atScreen = false
    weak var view: SCNView?

    // MARK: Where you stand

    /// How far back you stand so the screen fits the window.
    static func distance(_ aspect: CGFloat) -> CGFloat {
        let t = tan(fov / 2 * .pi / 180) * 2
        return max(screenSize.height / (0.75 * t), screenSize.width / (0.93 * t * aspect))
    }

    /// Where the machine's screen lands in a window of this size, so the buttons sit exactly on it.
    static func screenRect(in size: CGSize) -> CGRect {
        let ppm = size.height / (distance(size.width / max(1, size.height)) * tan(fov / 2 * .pi / 180) * 2)
        let w = screenSize.width * ppm, h = screenSize.height * ppm
        return CGRect(x: (size.width - w) / 2, y: size.height / 2 + eyeLift * ppm - h / 2, width: w, height: h)
    }

    private var station: SCNVector3 { SCNVector3(0, BoothWorld.screenY + BoothWorld.eyeLift, BoothWorld.wallZ + BoothWorld.distance(aspect)) }

    func setAspect(_ a: CGFloat) {
        guard abs(a - aspect) > 0.001 else { return }
        aspect = a
        // Keep up while the window is being resized.
        view?.preferredFramesPerSecond = 60
        calm?.cancel()
        let w = DispatchWorkItem { [weak self] in self?.settle() }
        calm = w
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5, execute: w)
        if atScreen { cameraNode.position = station } else if holding { holdStrip() }
    }

    /// The walk, from the first full look (0) to standing at the machine (1).
    func pose(_ p: Double) {
        func ease(_ a: Double, _ b: Double) -> CGFloat { let u = min(max((p - a) / (b - a), 0), 1); return CGFloat(u * u * (3 - 2 * u)) }
        let approach = ease(0.16, 0.70), enter = ease(0.80, 1.0), end = station
        let start = SCNVector3(1.4, 1.66, 7.7), near = SCNVector3(0, 1.62, 2.7)
        func mix(_ a: CGFloat, _ b: CGFloat, _ t: CGFloat) -> CGFloat { a + (b - a) * t }
        var pos = SCNVector3(mix(start.x, near.x, approach), mix(start.y, near.y, approach), mix(start.z, near.z, approach))
        pos = SCNVector3(mix(pos.x, end.x, enter), mix(pos.y, end.y, enter), mix(pos.z, end.z, enter))
        // Footsteps: a small bob, only while moving.
        let moving = sin(CGFloat.pi * approach) + sin(CGFloat.pi * enter) * 0.5
        pos.y += abs(sin(approach * 5.5 * .pi + enter * 1.5 * .pi)) * 0.05 * moving
        pos.x += sin(approach * 5.5 * .pi) * 0.025 * moving
        cameraNode.position = pos
        let look = SCNVector3(mix(0.1, 0, approach), mix(1.62, end.y, enter), mix(0, BoothWorld.wallZ, enter))
        cameraNode.look(at: look, up: SCNVector3(0, 1, 0), localFront: SCNVector3(0, 0, -1))
        // The curtain opens as you reach it.
        let open = ease(0.64, 0.84)
        for (i, c) in curtains.enumerated() { c.scale = SCNVector3((1 - open * 0.84) * (i == 0 ? 1 : -1), 1, 1) }
        if p >= 1 { arrive() }
    }

    private func arrive() {
        atScreen = true
        outside.isHidden = true
        flakes?.isHidden = true
        cameraNode.position = station
        cameraNode.eulerAngles = SCNVector3Zero
        live(false)
    }

    /// Only animate while something is moving, so the booth costs nothing while you use the screen.
    private func live(_ on: Bool) {
        scene.isPaused = !on
        // The twinkling lights and falling snow only exist while you're outside.
        let street = on && !outside.isHidden
        for (m, delay) in bulbs {
            m.removeAllAnimations()
            guard street else { continue }
            let a = CABasicAnimation(keyPath: "emission.intensity"); a.fromValue = 0.6; a.toValue = 1.9; a.duration = 0.55; a.autoreverses = true; a.repeatCount = .infinity; a.timeOffset = delay
            m.addAnimation(a, forKey: "twinkle")
        }
        if let f = flakes { if street { if f.parent == nil { outside.addChildNode(f) } } else { f.removeFromParentNode() } }
        view?.isPlaying = on
        view?.rendersContinuously = on
        settle()
    }
    /// SceneKit keeps redrawing at full speed even when nothing moves, so slow it right down when still.
    private func settle() { view?.preferredFramesPerSecond = scene.isPaused ? 2 : 60 }

    func walkIn(done: @escaping () -> Void) {
        cameraNode.removeAllActions()
        atScreen = false
        outside.isHidden = false
        flakes?.isHidden = false
        strip.isHidden = true
        run += 1
        live(true)
        pose(0)
        let walk = SCNAction.customAction(duration: BoothWorld.walkTime) { [weak self] _, t in self?.pose(min(0.9999, Double(t) / BoothWorld.walkTime)) }
        cameraNode.runAction(walk, forKey: "walk") { [weak self] in
            DispatchQueue.main.async {
                guard let self, !self.atScreen else { return }
                self.pose(1)
                done()
            }
        }
    }

    func skipWalk() {
        cameraNode.removeAllActions()
        pose(1)
    }

    func pause() {
        run += 1
        cameraNode.removeAllActions()
        live(false)
    }
    /// Goes up whenever a new movement starts, so an old one can tell it was replaced.
    private var run = 0

    /// The lights round the lens warm up while photos are being taken.
    func setLensGlow(_ on: Bool) {
        ringGlow.emission.intensity = on ? 1.7 : 0.75
    }

    // MARK: Printing

    private static let trayLook = SCNVector3(0, 0.62, -1.5)

    /// Look down at the tray and watch the strip drop in, then lift it up to your eyes.
    func printStrip(_ image: CGImage, done: @escaping () -> Void) {
        atScreen = false
        placeStrip(image)
        run += 1
        live(true)
        move(1.0) { self.lookAtTray() }
        after(1.5) {
            self.strip.isHidden = false
            let y = self.trayRestY
            let ticks = (1...5).map { k in SCNAction.sequence([.move(to: SCNVector3(0, 1.12 - (1.12 - y) * CGFloat(k) / 5, -1.585), duration: 0.24), .wait(duration: 0.13)]) }
            self.strip.runAction(.sequence(ticks))
        }
        after(3.7) { self.move(1.15) { self.holdStrip() } }
        after(5.0) { self.live(false); done() }
    }

    func lookAtTray() {
        cameraNode.position = SCNVector3(0, 1.22, -0.42)
        cameraNode.look(at: BoothWorld.trayLook, up: SCNVector3(0, 1, 0), localFront: SCNVector3(0, 0, -1))
    }

    private var holding: Bool { !strip.isHidden && scene.isPaused }
    private var stripHeight: CGFloat = 0.5
    private var trayRestY: CGFloat { 0.375 + stripHeight / 2 }

    func placeStrip(_ image: CGImage) {
        let a = CGFloat(image.width) / CGFloat(image.height)
        stripHeight = min(0.47, 0.46 / a)
        let plane = SCNPlane(width: stripHeight * a, height: stripHeight)
        plane.firstMaterial = BoothWorld.paper(image, glow: 1)
        strip.geometry = plane
        strip.position = SCNVector3(0, 1.12, -1.585)
        strip.eulerAngles = SCNVector3Zero
        strip.isHidden = true
    }

    /// In your hand, a little to the left, with room for the buttons.
    func holdStrip() {
        strip.isHidden = false
        cameraNode.position = station
        cameraNode.eulerAngles = SCNVector3(-0.06, 0, 0)
        let a = (strip.geometry as? SCNPlane).map { $0.width / $0.height } ?? 1
        let t = tan(BoothWorld.fov / 2 * .pi / 180) * 2
        let d = max(stripHeight / (0.84 * t), stripHeight * a / (0.5 * t * aspect))
        let p = station
        strip.position = SCNVector3(p.x - d * t * aspect * 0.18, p.y - 0.06 * d, p.z - d)
        strip.eulerAngles = SCNVector3(-0.06, 0.1, 0.035)
    }

    func backToScreen() {
        strip.isHidden = true
        run += 1
        live(false)
        cameraNode.position = station
        cameraNode.eulerAngles = SCNVector3Zero
        atScreen = true
    }

    private func move(_ time: Double, _ change: @escaping () -> Void) {
        SCNTransaction.begin()
        SCNTransaction.animationDuration = time
        SCNTransaction.animationTimingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
        change()
        SCNTransaction.commit()
    }
    private func after(_ t: Double, _ f: @escaping () -> Void) {
        let mine = run
        DispatchQueue.main.asyncAfter(deadline: .now() + t) { [weak self] in if self?.run == mine { f() } }
    }

    // MARK: - Building it

    init() {
        let cam = SCNCamera()
        cam.fieldOfView = BoothWorld.fov
        cam.projectionDirection = .vertical
        cam.zNear = 0.05; cam.zFar = 60
        cam.wantsHDR = true
        cam.wantsExposureAdaptation = false
        cam.bloomIntensity = 0.4; cam.bloomThreshold = 1.0; cam.bloomBlurRadius = 9
        cam.screenSpaceAmbientOcclusionIntensity = 0.9; cam.screenSpaceAmbientOcclusionRadius = 0.25
        cameraNode.camera = cam
        scene.rootNode.addChildNode(cameraNode)
        scene.rootNode.addChildNode(outside)
        scene.rootNode.addChildNode(strip)
        strip.isHidden = true
        buildStreet()
        buildBooth()
        buildInside()
        buildLights()
        pose(0)
    }

    private static func mat(_ color: UInt32, rough: CGFloat = 0.65, metal: CGFloat = 0, glow: UInt32? = nil, _ power: CGFloat = 1) -> SCNMaterial {
        let m = SCNMaterial()
        m.lightingModel = .physicallyBased
        m.diffuse.contents = NSColor(cgColor: Paint.hex(color))
        m.roughness.contents = rough; m.metalness.contents = metal
        if let glow { m.emission.contents = NSColor(cgColor: Paint.hex(glow)); m.emission.intensity = power }
        return m
    }
    private static func paper(_ image: CGImage, glow: CGFloat = 0) -> SCNMaterial {
        let m = SCNMaterial()
        m.lightingModel = glow > 0 ? .constant : .physicallyBased
        m.roughness.contents = 0.9; m.metalness.contents = 0.0
        m.diffuse.contents = image
        m.diffuse.mipFilter = .linear; m.diffuse.maxAnisotropy = 8
        if glow == 0 { m.emission.contents = image; m.emission.intensity = 0.3; m.emission.mipFilter = .linear }
        m.isDoubleSided = true
        return m
    }

    @discardableResult
    private func box(_ w: CGFloat, _ h: CGFloat, _ l: CGFloat, _ x: CGFloat, _ y: CGFloat, _ z: CGFloat, _ m: SCNMaterial, r: CGFloat = 0, in parent: SCNNode? = nil) -> SCNNode {
        let g = SCNBox(width: w, height: h, length: l, chamferRadius: r); g.firstMaterial = m
        if r > 0 { g.chamferSegmentCount = 5 }
        return put(g, x, y, z, parent)
    }
    @discardableResult
    private func put(_ g: SCNGeometry, _ x: CGFloat, _ y: CGFloat, _ z: CGFloat, _ parent: SCNNode? = nil) -> SCNNode {
        let n = SCNNode(geometry: g); n.position = SCNVector3(x, y, z)
        (parent ?? scene.rootNode).addChildNode(n)
        return n
    }
    @discardableResult
    private func picture(_ img: CGImage, _ w: CGFloat, _ h: CGFloat, _ x: CGFloat, _ y: CGFloat, _ z: CGFloat, glow: CGFloat = 0, in parent: SCNNode? = nil) -> SCNNode {
        let g = SCNPlane(width: w, height: h); g.firstMaterial = BoothWorld.paper(img, glow: glow)
        return put(g, x, y, z, parent)
    }

    private func buildStreet() {
        let sky = Paint.image(64, 512) { c in c.gradient(CGRect(x: 0, y: 0, width: 64, height: 512), [Paint.hex(0x1B1440), Paint.hex(0x4A2C6B), Paint.hex(0xB5678F), Paint.hex(0xF2A98F)]) }
        scene.background.contents = sky
        scene.lightingEnvironment.contents = Paint.image(64, 32) { c in c.gradient(CGRect(x: 0, y: 0, width: 64, height: 32), [Paint.hex(0xFFE9F2), Paint.hex(0xD9B8D8), Paint.hex(0x8C6A8E)]) }
        scene.lightingEnvironment.intensity = 0.42
        scene.fogColor = NSColor(cgColor: Paint.hex(0x8E5C86))!
        scene.fogStartDistance = 12; scene.fogEndDistance = 34

        // Snowy ground with a trodden path
        let snow = Paint.image(1024, 1024) { c in
            var g = PaintRandom(3)
            c.box(CGRect(x: 0, y: 0, width: 1024, height: 1024), Paint.hex(0xE9E6F5))
            for _ in 0..<1500 { c.circle(.random(in: 0...1024, using: &g), .random(in: 0...1024, using: &g), .random(in: 2...26, using: &g), Paint.hex(Bool.random(using: &g) ? 0xFFFFFF : 0xD6CFEA, 0.22)) }
            c.gradient(CGRect(x: 440, y: 0, width: 150, height: 1024), [Paint.hex(0xCDBFDB, 0), Paint.hex(0xBCA9CB, 0.75), Paint.hex(0xCDBFDB, 0)], horizontal: true)
            for i in 0..<34 { let y = 1010 - CGFloat(i) * 15, x: CGFloat = 515 + (i.isMultiple(of: 2) ? -9 : 9); c.setFillColor(Paint.hex(0x9C86B4, 0.6)); c.fillEllipse(in: CGRect(x: x - 3, y: y - 6, width: 6, height: 12)) }
        }
        let ground = SCNPlane(width: 40, height: 40); ground.firstMaterial = BoothWorld.mat(0xFFFFFF, rough: 0.95); ground.firstMaterial!.diffuse.contents = snow
        put(ground, 0, 0, -4, outside).eulerAngles.x = -.pi / 2

        // Little shops either side, windows lit
        let walls: [UInt32] = [0x6B5B9A, 0xC9788F, 0x4F7C86, 0xD9A066, 0x8C5A7E, 0x5E6FA3]
        for (i, (x, z, w, h, turn)) in [(CGFloat(-6.4), CGFloat(-3.6), CGFloat(4.4), CGFloat(4.6), CGFloat(0.34)), (-3.0, -6.6, 3.8, 5.6, 0.1), (1.0, -7.2, 4.2, 4.9, 0), (4.9, -6.2, 3.9, 5.8, -0.14), (7.6, -3.2, 4.4, 4.7, -0.4), (-9.6, 0.6, 4.4, 5.4, 0.8), (10.4, 0.8, 4.4, 5.2, -0.85)].enumerated() {
            let house = SCNNode(); house.position = SCNVector3(x, 0, z); house.eulerAngles.y = turn; outside.addChildNode(house)
            box(w, h, 2, 0, h / 2, -1, BoothWorld.mat(walls[i % walls.count]), in: house)
            picture(BoothWorld.shopFront(walls[i % walls.count], seed: UInt64(i + 5)), w, h, 0, h / 2, 0.012, in: house).geometry!.firstMaterial!.emission.intensity = 0.7
            box(w + 0.3, 0.3, 2.5, 0, h + 0.1, -0.9, BoothWorld.mat(0xFAF8FF, rough: 0.9), r: 0.12, in: house)
        }
        // Snowy trees with fairy lights, and street lamps
        for (x, z, s) in [(CGFloat(-3.3), CGFloat(-1.2), CGFloat(1.0)), (3.6, -1.6, 1.15), (-5.0, 1.4, 1.3), (5.3, 1.8, 1.2)] {
            let tree = SCNNode(); tree.position = SCNVector3(x, 0, z); tree.scale = SCNVector3(s, s, s); outside.addChildNode(tree)
            let trunk = SCNCylinder(radius: 0.08, height: 0.4); trunk.firstMaterial = BoothWorld.mat(0x5A3A2A); put(trunk, 0, 0.2, 0, tree)
            for k in 0..<4 {
                let r = 0.78 - CGFloat(k) * 0.17, y = 0.68 + CGFloat(k) * 0.44
                let cone = SCNCone(topRadius: 0.04, bottomRadius: r, height: 0.74); cone.firstMaterial = BoothWorld.mat(0x3E7268, rough: 0.9); put(cone, 0, y, 0, tree)
                let cap = SCNCone(topRadius: 0.04, bottomRadius: r * 0.66, height: 0.48); cap.firstMaterial = BoothWorld.mat(0xF7F7FF, rough: 0.9); put(cap, 0, y + 0.15, 0, tree)
                for j in 0..<8 {
                    let a = CGFloat(j) / 8 * .pi * 2 + CGFloat(k) * 0.4, b = SCNSphere(radius: 0.03)
                    b.segmentCount = 10; b.firstMaterial = BoothWorld.mat(0xFFD98A, glow: [0xFFC95E, 0xFF8FB4, 0xFFE9B0][j % 3], 1.6); put(b, cos(a) * r * 0.92, y - 0.31, sin(a) * r * 0.92, tree)
                }
            }
        }
        for x in [CGFloat(-2.6), 2.8] {
            let pole = SCNCylinder(radius: 0.045, height: 3); pole.firstMaterial = BoothWorld.mat(0x33263F, rough: 0.4, metal: 0.5); put(pole, x, 1.5, 2.1, outside)
            let bulb = SCNSphere(radius: 0.17); bulb.firstMaterial = BoothWorld.mat(0xFFF0CC, glow: 0xFFD995, 1.6); put(bulb, x, 3.1, 2.1, outside)
            let hat = SCNCone(topRadius: 0.02, bottomRadius: 0.23, height: 0.16); hat.firstMaterial = BoothWorld.mat(0x33263F); put(hat, x, 3.29, 2.1, outside)
            light(.omni, 0xFFCB8A, 7, x, 2.9, 2.4, range: 7, parent: outside)
        }
        // Falling snow
        let p = SCNParticleSystem()
        p.particleImage = Paint.image(32, 32) { $0.glow(16, 16, 16, Paint.hex(0xFFFFFF)) }
        p.birthRate = 130; p.warmupDuration = 9; p.particleLifeSpan = 9; p.particleSize = 0.035; p.particleSizeVariation = 0.02
        p.emitterShape = SCNBox(width: 14, height: 0.1, length: 11, chamferRadius: 0); p.birthLocation = .volume
        p.particleVelocity = 0.6; p.emittingDirection = SCNVector3(0.1, -1, 0); p.spreadingAngle = 14; p.isAffectedByGravity = false
        p.blendMode = .alpha
        let n = SCNNode(); n.position = SCNVector3(0, 5.2, 4.9); n.addParticleSystem(p); outside.addChildNode(n); flakes = n
    }

    private static func shopFront(_ color: UInt32, seed: UInt64) -> CGImage {
        Paint.image(512, 600) { c in
            var g = PaintRandom(seed)
            c.box(CGRect(x: 0, y: 0, width: 512, height: 600), Paint.shade(Paint.hex(color), -0.25))
            for row in 0..<2 { for col in 0..<3 {
                let r = CGRect(x: 52 + CGFloat(col) * 148, y: 50 + CGFloat(row) * 150, width: 108, height: 112), lit = CGFloat.random(in: 0...1, using: &g) < 0.72
                c.box(r.insetBy(dx: -9, dy: -9), Paint.hex(0xF3E8EE), radius: 6)
                c.gradient(r, lit ? [Paint.hex(0xFFE2A0), Paint.hex(0xFFB964)] : [Paint.hex(0x3A3560), Paint.hex(0x554C80)])
                c.box(CGRect(x: r.midX - 3, y: r.minY, width: 6, height: r.height), Paint.hex(0xF3E8EE)); c.box(CGRect(x: r.minX, y: r.midY - 3, width: r.width, height: 6), Paint.hex(0xF3E8EE))
                for k in 0..<5 { c.circle(r.minX + 6 + CGFloat(k) * 24, r.maxY + 8, 14, Paint.hex(0xFFFFFF)) }
            } }
            let stripe: [UInt32] = [0xFFFFFF, [0xE8637F, 0x5FA8A0, 0xE0A04A][Int(seed) % 3]]
            for i in 0..<16 { c.box(CGRect(x: CGFloat(i) * 32, y: 352, width: 32, height: 46), Paint.hex(stripe[i % 2])); c.circle(CGFloat(i) * 32 + 16, 398, 16, Paint.hex(stripe[i % 2])) }
            c.gradient(CGRect(x: 38, y: 424, width: 276, height: 150), [Paint.hex(0xFFE9B8), Paint.hex(0xFFC077)])
            for k in 0..<7 { c.box(CGRect(x: 54 + CGFloat(k) * 37, y: 528 - CGFloat.random(in: 0...34, using: &g), width: 25, height: 50), Paint.hex([0xC75B7A, 0x6C8FBF, 0xF0C063, 0x8FB38A][k % 4]), radius: 4) }
            c.box(CGRect(x: 350, y: 416, width: 114, height: 184), Paint.shade(Paint.hex(color), -0.5), radius: 8); c.gradient(CGRect(x: 366, y: 432, width: 82, height: 86), [Paint.hex(0xFFE2A0), Paint.hex(0xFFB964)])
        }
    }

    private func buildBooth() {
        let pink = BoothWorld.mat(0xF59BB5, rough: 0.55), deep = BoothWorld.mat(0xE56A90, rough: 0.5), cream = BoothWorld.mat(0xFFF3E2, rough: 0.6)
        let W: CGFloat = 3.0, H: CGFloat = 2.95, D: CGFloat = 2.0, door: CGFloat = 1.34, doorH: CGFloat = 2.16
        // Outer walls and front face, with the doorway left open
        for s in [CGFloat(-1), 1] {
            box(0.08, H, D, s * (W / 2 - 0.04), H / 2 + 0.08, -D / 2, pink, in: outside)
            box((W - door) / 2, H, 0.1, s * (door / 2 + (W - door) / 4), H / 2 + 0.08, 0, pink, r: 0.03, in: outside)
        }
        box(door + 0.04, H - doorH, 0.1, 0, doorH + (H - doorH) / 2 + 0.08, 0, pink, in: outside)
        box(W + 0.3, 0.12, D + 0.7, 0, 0.04, -D / 2 + 0.2, cream, r: 0.03, in: outside)
        box(W + 0.24, 0.16, D + 0.3, 0, H + 0.14, -D / 2, deep, r: 0.05, in: outside)
        // Snow lying on the roof
        for (x, w, h) in [(CGFloat(-0.8), CGFloat(1.7), CGFloat(0.2)), (0.55, 2.1, 0.26), (0, 3.2, 0.15)] { box(w, h, D + 0.24, x, H + 0.25, -D / 2, BoothWorld.mat(0xFCFBFF, rough: 0.95), r: h / 2, in: outside) }

        // Sign with the Nook name
        let sign = Paint.image(1200, 380) { c in
            c.box(CGRect(x: 0, y: 0, width: 1200, height: 380), Paint.hex(0xFFF6E9))
            StripRenderer.drawLogo(ctx: c, centerX: 600, centerY: 150, height: 196, color: Paint.hex(0x7A1F4E))
            c.text("PHOTO BOOTH", 600, 304, StripRenderer.roundedFont(size: 70, weight: .heavy), Paint.hex(0xE0527F), kern: 20)
            c.heart(116, 190, 84, Paint.hex(0xFF7FA6)); c.heart(1084, 190, 84, Paint.hex(0xFF7FA6))
        }
        box(1.92, 0.68, 0.12, 0, 2.72, 0.09, deep, r: 0.06, in: outside)
        picture(sign, 1.8, 0.57, 0, 2.72, 0.156, glow: 1, in: outside)

        // Bulbs all round the front and the sign
        let on = BoothWorld.mat(0xFFF2D0, glow: 0xFFDDA0, 1.8), off = BoothWorld.mat(0xFFF2D0, glow: 0xFFD08A, 0.75)
        bulbs = [(on, 0), (off, 0.55)]
        var spots: [(CGFloat, CGFloat, CGFloat)] = []
        for i in 0...19 { let y = 0.2 + CGFloat(i) * 0.148; spots += [(-W / 2 + 0.09, y, 0.075), (W / 2 - 0.09, y, 0.075)] }
        for i in 0...17 { let y = 0.2 + CGFloat(i) * 0.115; spots += [(-door / 2 - 0.055, y, 0.07), (door / 2 + 0.055, y, 0.07)] }
        for i in 0...17 { spots.append((-0.94 + CGFloat(i) * 1.88 / 17, 3.02, 0.17)) }
        for (i, s) in spots.enumerated() { let b = SCNSphere(radius: 0.027); b.segmentCount = 12; b.firstMaterial = i.isMultiple(of: 2) ? on : off; put(b, s.0, s.1, s.2, outside) }

        // Left: a wall of happy strips. Right: a mirror and stool-side poster.
        picture(BoothWorld.sideArt(strips: true), 0.62, 1.66, -1.075, 1.22, 0.056, in: outside)
        picture(BoothWorld.sideArt(strips: false), 0.62, 1.66, 1.075, 1.22, 0.056, in: outside)

        // Scalloped awning over the door
        for i in 0..<9 {
            let m = i.isMultiple(of: 2) ? deep : cream, x = -0.64 + CGFloat(i) * 0.16
            box(0.16, 0.03, 0.42, x, 2.27, 0.22, m, in: outside).eulerAngles.x = 0.45
            let s = SCNCylinder(radius: 0.08, height: 0.024); s.firstMaterial = m; put(s, x, 2.17, 0.415, outside).eulerAngles.x = .pi / 2
        }

        // Curtain: two halves of folded velvet that bunch up to the sides
        let velvet = BoothWorld.mat(0xB8336F, rough: 0.8); velvet.isDoubleSided = true
        let half = BoothWorld.curtain(width: door / 2 + 0.02, height: doorH - 0.1); half.firstMaterial = velvet
        for s in [CGFloat(-1), 1] {
            let n = put(half, s * (door / 2 + 0.01), 0.12, -0.12, outside)
            n.scale = SCNVector3(-s, 1, 1)
            curtains.append(n)
        }
        let rod = SCNCylinder(radius: 0.022, height: door); rod.firstMaterial = BoothWorld.mat(0xE7B860, rough: 0.3, metal: 0.9); put(rod, 0, 2.17, -0.12, outside).eulerAngles.z = .pi / 2
    }

    /// Folded cloth, hung from x = 0 towards +x.
    private static func curtain(width: CGFloat, height: CGFloat) -> SCNGeometry {
        let cols = 120, rows = 14
        var v: [SCNVector3] = [], n: [SCNVector3] = [], idx: [Int32] = []
        for j in 0...rows { for i in 0...cols {
            let u = CGFloat(i) / CGFloat(cols), y = CGFloat(j) / CGFloat(rows), a = u * .pi * 13, amp = 0.036 * (1.25 - y * 0.5)
            v.append(SCNVector3(u * width, y * height, sin(a) * amp))
            let slope = cos(a) * amp * .pi * 13 / width, len = sqrt(slope * slope + 1)
            n.append(SCNVector3(-slope / len, 0, 1 / len))
        } }
        for j in 0..<rows { for i in 0..<cols { let a = Int32(j * (cols + 1) + i), b = a + 1, c = a + Int32(cols + 1), d = c + 1; idx += [a, b, c, b, d, c] } }
        return SCNGeometry(sources: [SCNGeometrySource(vertices: v), SCNGeometrySource(normals: n)], elements: [SCNGeometryElement(indices: idx, primitiveType: .triangles)])
    }

    private static func sideArt(strips: Bool) -> CGImage {
        Paint.image(440, 1180) { c in
            c.addPath({ let p = CGMutablePath(); p.move(to: CGPoint(x: 0, y: 1180)); p.addLine(to: CGPoint(x: 0, y: 220)); p.addArc(center: CGPoint(x: 220, y: 220), radius: 220, startAngle: .pi, endAngle: 0, clockwise: false); p.addLine(to: CGPoint(x: 440, y: 1180)); p.closeSubpath(); return p }())
            c.clip()
            c.gradient(CGRect(x: 0, y: 0, width: 440, height: 1180), [Paint.hex(0xFFF4EC), Paint.hex(0xFFE1E9)])
            if strips {
                c.picture(DecorArt.sticker("bear"), in: CGRect(x: 130, y: 40, width: 180, height: 180))
                var g = PaintRandom(8)
                for (k, (x, y, r)) in [(CGFloat(120), CGFloat(460), CGFloat(-0.08)), (312, 480, 0.07), (130, 880, 0.05), (316, 900, -0.07)].enumerated() {
                    c.saveGState(); c.translateBy(x: x, y: y); c.rotate(by: r)
                    c.setShadow(offset: CGSize(width: 0, height: -5), blur: 9, color: Paint.hex(0x5A2040, 0.4)); c.box(CGRect(x: -72, y: -184, width: 144, height: 384), Paint.hex([0x2A1428, 0xFFFFFF, 0xCDB3E0, 0xFF9DBB][k])); c.setShadow(offset: .zero, blur: 0, color: nil)
                    for j in 0..<4 {
                        let y0 = -172 + CGFloat(j) * 86; c.box(CGRect(x: -60, y: y0, width: 120, height: 78), Paint.hex([0xFFD0DC, 0xCFE6F7, 0xFFE7B0, 0xD5EFDB][(j + k) % 4]))
                        for d in [CGFloat(-22), 22] { let skin = [0xF4CBA8, 0xC98F66, 0x8F5B3C, 0xE8B48C].randomElement(using: &g)! as UInt32; c.circle(d, y0 + 34, 21, Paint.hex(0x3B2230)); c.circle(d, y0 + 38, 16, Paint.hex(skin)); c.box(CGRect(x: d - 21, y: y0 + 56, width: 42, height: 22), Paint.hex([0xE8637F, 0x7C6BC4, 0x4F9C8C][(j + k) % 3]), radius: 9) }
                    }
                    c.restoreGState(); c.circle(x, y - 186, 9, Paint.hex(0xE8437F))
                }
            } else {
                c.box(CGRect(x: 60, y: 150, width: 320, height: 500), Paint.hex(0xE8A24C), radius: 160); c.saveGState(); c.addPath(CGPath(roundedRect: CGRect(x: 76, y: 166, width: 288, height: 468), cornerWidth: 144, cornerHeight: 144, transform: nil)); c.clip()
                c.gradient(CGRect(x: 76, y: 166, width: 288, height: 468), [Paint.hex(0xC9D6F2), Paint.hex(0xF7D5E2)]); c.poly([CGPoint(x: 76, y: 420), CGPoint(x: 230, y: 166), CGPoint(x: 290, y: 166), CGPoint(x: 76, y: 540)], Paint.hex(0xFFFFFF, 0.5)); c.restoreGState()
                c.text("looking", 220, 730, Paint.script(82), Paint.hex(0xD63C72)); c.text("lovely!", 220, 810, Paint.script(82), Paint.hex(0xD63C72))
                for (s, x, y) in [("bow", CGFloat(120), CGFloat(60)), ("strawberry", 40, 900), ("bunny", 220, 920)] { c.picture(DecorArt.sticker(s), in: CGRect(x: x, y: y, width: 190, height: 190)) }
            }
        }
    }

    private func buildInside() {
        let pink = BoothWorld.mat(0xF7A9C0, rough: 0.7), shell = BoothWorld.mat(0xFFD9E5, rough: 0.35), dark = BoothWorld.mat(0x2B1428, rough: 0.35)
        let z = BoothWorld.wallZ, sw = BoothWorld.screenSize.width, sh = BoothWorld.screenSize.height, sy = BoothWorld.screenY
        for s in [CGFloat(-1), 1] { box(0.04, 2.8, 1.62, s * 1.12, 1.4, -0.86, pink) }
        box(2.3, 0.04, 1.62, 0, 0.09, -0.86, BoothWorld.mat(0xB56A86, rough: 0.8))
        box(2.3, 0.04, 1.62, 0, 2.72, -0.86, shell)
        // Soft light panel in the ceiling
        box(1.3, 0.03, 0.7, 0, 2.69, -0.8, BoothWorld.mat(0xFFFFFF, glow: 0xFFF1F4, 1.1), r: 0.01)

        // Back wall with clouds and hearts, above the console
        let paper = Paint.image(1150, 900) { c in
            c.gradient(CGRect(x: 0, y: 0, width: 1150, height: 900), [Paint.hex(0xF9AFC6), Paint.hex(0xFFC9D8)])
            let p = BackdropPainter(c, seed: 4)
            for (x, y, s) in [(CGFloat(70), CGFloat(120), CGFloat(44)), (1080, 110, 48), (60, 560, 40), (1096, 600, 44)] { p.cloud(x, y, s, 0xFFFFFF, 0.9) }
            for i in 0..<30 { c.heart(p.r(0, 1150), p.r(0, 900), p.r(12, 24), Paint.hex(i.isMultiple(of: 2) ? 0xFFFFFF : 0xF27FA3, 0.65)) }
        }
        picture(paper, 2.24, 1.75, 0, 1.92, z - 0.05)
        // Screen: dark rim and a glowing face
        box(sw + 0.09, sh + 0.09, 0.05, 0, sy, z - 0.028, dark, r: 0.025)
        let face = SCNPlane(width: sw, height: sh); let glass = SCNMaterial(); glass.lightingModel = .constant; glass.diffuse.contents = NSColor(cgColor: Paint.hex(0xFFE3ED)); face.firstMaterial = glass
        put(face, 0, sy, z)

        // LOOK HERE: the lens, between the two Nook eyes
        let top = sy + sh / 2 + 0.155
        ringGlow.lightingModel = .constant; ringGlow.diffuse.contents = NSColor.black; ringGlow.emission.contents = NSColor(cgColor: Paint.hex(0xFFF6EC)); ringGlow.emission.intensity = 0.75
        for x in [CGFloat(-0.29), 0.29] {
            box(0.25, 0.2, 0.05, x, top, z - 0.02, shell, r: 0.024)
            let ring = SCNTorus(ringRadius: 0.083, pipeRadius: 0.008); ring.firstMaterial = ringGlow; put(ring, x, top, z + 0.006).eulerAngles.x = .pi / 2
            let eye = Paint.image(300, 300) { c in c.circle(150, 150, 148, Paint.hex(0xFFFFFF)); StripRenderer.drawEye(ctx: c, center: CGPoint(x: 150, y: 150), diameter: 216, color: Paint.hex(0x5A1B3E)) }
            let d = picture(eye, 0.155, 0.155, x, top, z + 0.0075, glow: 1); d.geometry!.firstMaterial!.transparencyMode = .aOne
        }
        let rim = SCNTorus(ringRadius: 0.066, pipeRadius: 0.013); rim.firstMaterial = ringGlow; put(rim, 0, top, z + 0.004).eulerAngles.x = .pi / 2
        let lens = SCNSphere(radius: 0.056); lens.firstMaterial = BoothWorld.mat(0x120A18, rough: 0.05, metal: 0.4); put(lens, 0, top, z - 0.012).scale.z = 0.4
        for (word, x) in [("LOOK", CGFloat(-0.62)), ("HERE", 0.62)] {
            picture(Paint.image(420, 160) { c in c.text(word, 210, 80, StripRenderer.roundedFont(size: 104, weight: .black), Paint.hex(0x7A1F4E), kern: 12) }, 0.25, 0.095, x, top, z + 0.004, glow: 1)
        }

        // Console below, with the tray the strip drops into
        let hole = CGRect(x: -0.27, y: 0.35, width: 0.54, height: 0.55), low: CGFloat = 0.1, high: CGFloat = 1.06, fz = z - 0.015
        box(1.12 + hole.minX, high - low, 0.05, (-1.12 + hole.minX) / 2, (low + high) / 2, fz, shell); box(1.12 - hole.maxX, high - low, 0.05, (1.12 + hole.maxX) / 2, (low + high) / 2, fz, shell)
        box(hole.width, hole.minY - low, 0.05, 0, (low + hole.minY) / 2, fz, shell); box(hole.width, high - hole.maxY, 0.05, 0, (high + hole.maxY) / 2, fz, shell)
        box(0.62, 0.62, 0.02, 0, 0.625, z - 0.17, BoothWorld.mat(0xE56A90))
        box(hole.width, 0.02, 0.15, 0, hole.minY + 0.005, z - 0.09, BoothWorld.mat(0xFF9DBB))
        let edge = BoothWorld.mat(0xE8437F, rough: 0.4)
        for s in [CGFloat(-1), 1] { box(0.035, hole.height + 0.07, 0.05, s * (hole.width / 2 + 0.0175), hole.midY, z + 0.015, edge, r: 0.012) }
        for y in [hole.minY - 0.0175, hole.maxY + 0.0175] { box(hole.width + 0.07, 0.035, 0.05, 0, y, z + 0.015, edge, r: 0.012) }
        picture(Paint.image(900, 170) { c in c.text("collect here!", 450, 80, Paint.font(["MarkerFelt-Wide"], 122), Paint.hex(0xD63C72)) }, 0.52, 0.098, 0, 0.99, z + 0.0115)
        picture(DecorArt.sticker("bear"), 0.3, 0.3, -0.68, 0.64, z + 0.0115); picture(DecorArt.sticker("bunny"), 0.3, 0.3, 0.68, 0.64, z + 0.0115)
        picture(DecorArt.sticker("hearts"), 0.15, 0.15, -0.46, 0.84, z + 0.0115); picture(DecorArt.sticker("sparkles"), 0.15, 0.15, 0.46, 0.84, z + 0.0115)
        light(.omni, 0xFFE3C8, 0.5, 0, 0.8, z + 0.35, range: 1.4)
    }

    private func buildLights() {
        light(.ambient, 0xC9B6E6, 150, 0, 0, 0)
        let moon = light(.directional, 0xC9CEFF, 260, 4, 8, 7, parent: outside)
        moon.look(at: SCNVector3(0, 0, -1)); moon.light!.castsShadow = true; moon.light!.shadowMode = .forward
        moon.light!.shadowColor = NSColor(white: 0, alpha: 0.4); moon.light!.shadowRadius = 7; moon.light!.shadowMapSize = CGSize(width: 2048, height: 2048); moon.light!.orthographicScale = 9
        light(.omni, 0xFFC98C, 25, 0, 2.5, 2.0, range: 6, parent: outside)
        light(.omni, 0xFFE6EC, 5, 0, 2.2, -0.35, range: 4)
    }

    @discardableResult
    private func light(_ type: SCNLight.LightType, _ color: UInt32, _ power: CGFloat, _ x: CGFloat, _ y: CGFloat, _ z: CGFloat, range: CGFloat = 0, parent: SCNNode? = nil) -> SCNNode {
        let l = SCNLight(); l.type = type; l.color = NSColor(cgColor: Paint.hex(color))!; l.intensity = power
        if range > 0 { l.attenuationStartDistance = 0; l.attenuationEndDistance = range }
        let n = SCNNode(); n.light = l; n.position = SCNVector3(x, y, z); (parent ?? scene.rootNode).addChildNode(n)
        return n
    }
}

/// Shows the 3D booth in the window.
struct BoothWorldView: NSViewRepresentable {
    let world: BoothWorld
    func makeNSView(context: Context) -> SCNView {
        let v = SCNView()
        v.scene = world.scene
        v.pointOfView = world.cameraNode
        v.antialiasingMode = .multisampling4X
        v.preferredFramesPerSecond = world.scene.isPaused ? 2 : 60
        v.backgroundColor = .black
        v.isPlaying = !world.scene.isPaused
        v.rendersContinuously = !world.scene.isPaused
        world.view = v
        return v
    }
    func updateNSView(_ v: SCNView, context: Context) {}
}
