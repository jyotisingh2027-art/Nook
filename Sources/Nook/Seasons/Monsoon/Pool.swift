import SpriteKit

/// Rainwater standing along the top of a window or the Dock: a few puddles at first, which spread and join
/// into one deep, gently rippling pool as the rain keeps falling. Drawn by a small shader, so it costs almost nothing.
final class Pool {
    let node = SKSpriteNode(texture: Pool.blank)
    var level: CGFloat = 0
    private let seed = CGFloat.random(in: 0...6)
    private var width: CGFloat = 0, deepest: CGFloat = 0

    init() { node.anchorPoint = .zero; node.shader = Pool.shader }

    func place(at p: CGPoint, width w: CGFloat, deepest d: CGFloat, blocked: [ClosedRange<CGFloat>]) {
        width = w; deepest = d
        node.position = p; node.size = CGSize(width: w, height: d + 5)
        node.isHidden = level < 0.02
        node.setValue(SKAttributeValue(vectorFloat4: vector_float4(Float(w), Float(d + 5), Float(level), Float(seed))), forAttribute: "a_pool")
        // Up to two stretches can be behind windows in front.
        func edge(_ i: Int) -> (Float, Float) { i < blocked.count ? (Float(blocked[i].lowerBound), Float(blocked[i].upperBound)) : (-9, -9) }
        let a = edge(0), b = edge(1)
        node.setValue(SKAttributeValue(vectorFloat4: vector_float4(a.0, a.1, b.0, b.1)), forAttribute: "a_gone")
    }

    /// How deep the water is `x` points from the left end (the same shape the shader draws).
    func depth(at x: CGFloat) -> CGFloat {
        guard x > 0, x < width else { return 0 }
        func ease(_ v: CGFloat) -> CGFloat { let t = min(1, max(0, v)); return t * t * (3 - 2 * t) }
        let n = 0.5 + 0.28 * sin(x * 0.021 + seed) + 0.22 * sin(x * 0.047 + seed * 2.3)
        let swell = 0.86 + 0.14 * sin(x * 0.013 + seed * 1.7)
        return min(1, max(0, level * 1.7 - n * 0.7)) * swell * ease(x / 80) * ease((width - x) / 80) * deepest
    }

    private static let blank = VisitorArt.texture(4, 4) { c in c.setFillColor(VisitorArt.rgb(0xFFFFFF)); c.fill(CGRect(x: 0, y: 0, width: 4, height: 4)) }
    private static let shader: SKShader = {
        let s = SKShader(source: """
        void main() {
            float w = a_pool.x, x = v_tex_coord.x * w, y = v_tex_coord.y * a_pool.y, s = a_pool.w;
            float n = 0.5 + 0.28 * sin(x * 0.021 + s) + 0.22 * sin(x * 0.047 + s * 2.3);
            float d = clamp(a_pool.z * 1.7 - n * 0.7, 0.0, 1.0) * (0.86 + 0.14 * sin(x * 0.013 + s * 1.7)) * smoothstep(0.0, 80.0, x) * smoothstep(0.0, 80.0, w - x);
            float top = d * (a_pool.y - 5.0) + min(1.0, d * 3.0) * (1.4 * sin(x * 0.075 + u_time * 1.9) + 0.8 * sin(x * 0.16 - u_time * 2.6));
            float keep = (1.0 - smoothstep(top - 0.7, top + 0.7, y)) * smoothstep(0.02, 0.09, d);
            keep *= 1.0 - step(a_gone.x, x) * step(x, a_gone.y);
            keep *= 1.0 - step(a_gone.z, x) * step(x, a_gone.w);
            float k = clamp(y / max(top, 1.0), 0.0, 1.0);
            vec3 c = mix(vec3(0.20, 0.42, 0.62), vec3(0.55, 0.77, 0.92), k);
            float shine = smoothstep(top - 2.6, top - 1.0, y);
            float glint = smoothstep(0.93, 1.0, sin(x * 0.045 + u_time * 0.7 + y * 0.5)) * smoothstep(0.3, 0.6, k) * 0.5;
            c = mix(c, vec3(0.95, 0.985, 1.0), max(shine * 0.85, glint));
            float a = keep * mix(0.66, 0.86, max(k * 0.7, shine)) * v_color_mix.a;
            gl_FragColor = vec4(c * a, a);
        }
        """)
        s.attributes = [SKAttribute(name: "a_pool", type: .vectorFloat4), SKAttribute(name: "a_gone", type: .vectorFloat4)]
        return s
    }()
}
