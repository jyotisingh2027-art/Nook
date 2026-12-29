import SpriteKit

/// Fallen leaves lying along the top of one window or the Dock, as deep and uneven as the winter snow.
/// A row of column heights says how deep it is; a leafy backing fills it and loose leaves lie on top.
/// The pointer sweeps both along: loose leaves swing the way it moves and the heap itself shifts.
final class LeafHeap {
    private struct Leaf { let node: SKSpriteNode; let x, depth, turn: CGFloat; var off = CGPoint.zero, vel = CGVector.zero }
    static let column: CGFloat = 8
    private static let clumpStep: CGFloat = 16

    let node = SKNode()
    let width: CGFloat
    var maxHeight: CGFloat
    private var heights: [CGFloat]
    private var clumps: [SKSpriteNode] = [], leaves: [Leaf] = []
    private var blocked: [ClosedRange<CGFloat>] = []
    private let phase = (CGFloat.random(in: 0...6.28), CGFloat.random(in: 0...6.28))
    private var dirty = true, moving = false, drawIn: CGFloat = 0

    init(width: CGFloat, maxHeight: CGFloat, fill: CGFloat, leaves count: Int) {
        self.width = width; self.maxHeight = maxHeight
        heights = Array(repeating: 0, count: max(2, Int(width / LeafHeap.column) + 1))
        for i in heights.indices { heights[i] = cap(i) * fill }
        for k in 0..<Int(width / LeafHeap.clumpStep) {
            let n = SKSpriteNode(texture: AutumnArt.heap)
            n.anchorPoint = CGPoint(x: 0.5, y: 0); n.zPosition = 0.0002 * CGFloat(k); n.xScale = Bool.random() ? 1 : -1
            n.position.x = min(width - 22, max(22, (CGFloat(k) + 0.5) * LeafHeap.clumpStep))
            node.addChild(n); clumps.append(n)
        }
        for k in 0..<count {
            let n = SKSpriteNode(texture: AutumnArt.leaves.randomElement()!), s = CGFloat.random(in: 14...22)
            n.size = CGSize(width: s, height: s * .random(in: 0.65...1)); n.zPosition = 0.2 + 0.0002 * CGFloat(k)
            node.addChild(n)
            leaves.append(Leaf(node: n, x: (CGFloat(k) + .random(in: 0...1)) / CGFloat(count) * width, depth: 1.02 - pow(.random(in: 0...1), 1.7) * 0.85, turn: .random(in: 0...6.28)))
        }
    }

    /// The deepest it gets at a column: drifts and dips, thinning out at both ends.
    private func cap(_ i: Int) -> CGFloat {
        let x = CGFloat(i) * LeafHeap.column, t = min(1, max(0, min(x, width - x) / 44))
        return maxHeight * t * (2 - t) * (0.78 + 0.2 * sin(x / 58 + phase.0) + 0.12 * sin(x / 23 + phase.1))
    }

    /// Depth `x` points from the left end.
    func depth(at x: CGFloat) -> CGFloat {
        guard x >= 0, x <= width else { return 0 }
        let f = x / LeafHeap.column, i = min(heights.count - 1, Int(f)), j = min(heights.count - 1, i + 1), k = f - CGFloat(i)
        return heights[i] * (1 - k) + heights[j] * k
    }
    func isCovered(_ x: CGFloat) -> Bool { blocked.contains { $0.contains(x) } }
    /// How full it is around `x`, 0…1.
    func fullness(at x: CGFloat) -> CGFloat { min(1, depth(at: x) / max(1, cap(Int(x / LeafHeap.column)))) }

    func grow(_ amount: CGFloat) {
        for i in heights.indices { let c = cap(i); if heights[i] < c { heights[i] = min(c, heights[i] + amount * c / maxHeight) } }
        dirty = true
    }
    func add(at x: CGFloat, _ amount: CGFloat) {
        let i = Int(x / LeafHeap.column)
        for (o, k) in [(-1, CGFloat(0.5)), (0, 1), (1, 0.5)] where heights.indices.contains(i + o) { heights[i + o] = min(max(heights[i + o], cap(i + o)), heights[i + o] + amount * k) }
        dirty = true
    }
    func take(at x: CGFloat, _ amount: CGFloat) { add(at: x, 0); let i = Int(x / LeafHeap.column); if heights.indices.contains(i) { heights[i] = max(0, heights[i] - amount) } }
    func keep(_ part: CGFloat) { for i in heights.indices { heights[i] *= part }; dirty = true }

    /// The pointer passing through at `p` (relative to the heap) with velocity `v`.
    func sweep(_ p: CGPoint, _ v: CGVector, _ dt: CGFloat) {
        let speed = hypot(v.dx, v.dy), reach: CGFloat = 64
        for i in leaves.indices {
            let dx = leaves[i].x + leaves[i].off.x - p.x
            guard abs(dx) < reach else { continue }
            let dy = leaves[i].node.position.y - p.y, near = 1 - hypot(dx, dy) / reach
            guard near > 0 else { continue }
            leaves[i].vel.dx += v.dx * near * 9 * dt
            leaves[i].vel.dy += (v.dy * 3 + speed * 2.2 * leaves[i].depth) * near * dt
        }
        moving = true
        // The heap itself is pushed along, piling up in front of the pointer.
        let dir = v.dx > 0 ? 1 : -1, share = min(0.35, abs(v.dx) / 1000 * 5 * dt)
        let span = Array(max(0, Int((p.x - 34) / LeafHeap.column))...max(0, min(heights.count - 1, Int((p.x + 34) / LeafHeap.column))))
        for i in dir > 0 ? span.reversed() : span where heights.indices.contains(i) && heights.indices.contains(i + dir) {
            let room = max(0, maxHeight * 1.35 - heights[i + dir]), move = min(room, heights[i] * share)
            heights[i] -= move; heights[i + dir] += move
        }
        dirty = true; drawIn = 0
    }

    /// Wind leaning on the loose leaves.
    func blow(_ force: CGFloat, _ dt: CGFloat) {
        for i in leaves.indices where leaves[i].depth > 0.5 { leaves[i].vel.dx += force * leaves[i].depth * (0.6 + 0.6 * sin(leaves[i].turn)) * dt; leaves[i].vel.dy += abs(force) * 0.35 * dt }
        moving = true
    }

    func step(_ dt: CGFloat, blocked b: [ClosedRange<CGFloat>]) {
        if b != blocked { blocked = b; dirty = true }
        drawIn -= dt
        let redraw = dirty && drawIn <= 0
        if redraw {
            dirty = false; drawIn = 0.25
            settle()
            for n in clumps {
                let h = depth(at: n.position.x)
                n.isHidden = h < 2 || isCovered(n.position.x)
                if !n.isHidden { n.size = CGSize(width: 48, height: h + 5) }
            }
        }
        guard redraw || moving else { return }
        var busy = false
        for i in leaves.indices {
            var l = leaves[i]
            if moving {                                    // swings back to its place, a little further each way at first
                l.vel.dx = max(-460, min(460, l.vel.dx)); l.vel.dy = max(-300, min(300, l.vel.dy))
                l.vel.dx += (-l.off.x * 13 - l.vel.dx * 2.1) * dt; l.vel.dy += (-l.off.y * 20 - l.vel.dy * 3) * dt
                l.off.x += l.vel.dx * dt; l.off.y = max(-2, l.off.y + l.vel.dy * dt)
                if abs(l.off.x) + abs(l.off.y) < 0.4, abs(l.vel.dx) + abs(l.vel.dy) < 4 { l.off = .zero; l.vel = .zero } else { busy = true }
                leaves[i] = l
            }
            let x = l.x + l.off.x, h = depth(at: x)
            let hide = h < 1.5 || isCovered(x) || x < 7 || x > width - 7
            if l.node.isHidden != hide { l.node.isHidden = hide }
            guard !hide else { continue }
            l.node.position = CGPoint(x: x, y: max(5, l.depth * h) + l.off.y)
            l.node.zRotation = l.turn - l.off.x * 0.045
        }
        moving = busy
    }

    /// Steep sides slide down, so a swept-up heap looks natural.
    private func settle() {
        for _ in 0..<2 { for i in 0..<(heights.count - 1) {
            let d = heights[i] - heights[i + 1]
            if abs(d) > 6 { let m = (abs(d) - 6) * 0.4 * (d > 0 ? 1 : -1); heights[i] -= m; heights[i + 1] += m; dirty = true }
        } }
    }
}
