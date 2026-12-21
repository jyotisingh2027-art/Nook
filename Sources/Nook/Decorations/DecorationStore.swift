import AppKit

/// Holds every decoration, saves them to this Mac, and answers "is there a decoration under the mouse?".
final class DecorationStore: ObservableObject {
    static let shared = DecorationStore()
    static let didChange = Notification.Name("NookDecorationsDidChange")

    @Published private(set) var items: [PlacedDecoration] = []   // back-to-front
    @Published var selectedID: UUID? { didSet { if oldValue != selectedID { notify() } } }
    @Published private(set) var unlocked: Set<String> = []
    /// A decoration shown on the desktop while you choose its options in the menu: it changes as
    /// you hover and click, and goes away unless you press Add to Desktop. Never saved.
    @Published private(set) var preview: PlacedDecoration?
    @Published var isHidden: Bool = UserDefaults.standard.bool(forKey: "decorationsHidden") {
        didSet { UserDefaults.standard.set(isHidden, forKey: "decorationsHidden"); notify() }
    }

    private var saveWork: DispatchWorkItem?
    /// Turned off only by the developer preview so it never touches your saved decorations.
    static var persistenceEnabled = true

    private var fileURL: URL { WallpaperLibrary.supportFolder.appendingPathComponent("decorations.json") }

    private init() {
        unlocked = Set(UserDefaults.standard.stringArray(forKey: "unlockedDecorations") ?? [])
        load()
        // When the Nook menu closes, any preview that wasn't added goes away.
        NotificationCenter.default.addObserver(forName: NSMenu.didEndTrackingNotification, object: nil, queue: .main) { [weak self] _ in
            self?.clearPreview()
        }
    }

    /// Shows (or updates) the preview with these options. It keeps its place on the desktop
    /// while you try options; a new kind of decoration starts at the side of the screen.
    func showPreview(_ draft: PlacedDecoration) {
        var d = draft
        if let p = preview, p.kind == draft.kind { d.id = p.id }
        placeBesideMenus(&d)
        if let p = preview, p.kind == draft.kind, draft.bends == nil, p.bends != nil, draft.sag == p.sag,
           p.x == d.x, p.x2 == d.x2 { d.bends = p.bends }
        guard d != preview else { return }
        preview = d
        notify()
    }

    /// Puts the preview in the clear part of the screen beside the open menus (they open from
    /// the menu bar and can cover most of one side), so you can watch it change as you choose.
    private func placeBesideMenus(_ d: inout PlacedDecoration) {
        let screen = NSScreen.main ?? NSScreen.screens[0]
        let vf = screen.visibleFrame
        let menus = NSApp.windows.filter { $0.isVisible && $0.level.rawValue >= NSWindow.Level.popUpMenu.rawValue && $0.screen == screen }
        let covered = menus.map(\.frame).reduce(NSRect.null) { $0.union($1) }
        // The wider of the two clear strips, left or right of the menus.
        var strip = vf
        if !covered.isNull {
            let left = NSRect(x: vf.minX, y: vf.minY, width: max(0, covered.minX - vf.minX), height: vf.height)
            let right = NSRect(x: covered.maxX, y: vf.minY, width: max(0, vf.maxX - covered.maxX), height: vf.height)
            strip = left.width >= right.width ? left : right
            if strip.width < 160 { strip = NSRect(x: vf.minX, y: vf.minY, width: 320, height: vf.height) }
        }
        d.x = strip.midX; d.y = vf.minY + 12
        if d.kind == .lights {
            let half = min(260, strip.width / 2 - 30)
            d.x = strip.midX - half; d.x2 = strip.midX + half
            d.y = vf.midY + 60; d.y2 = d.y
        } else if ([.wreath, .bells, .star, .ornament, .mistletoe] as [DecorationKind]).contains(d.kind) {
            d.y = vf.midY
        }
    }

    func clearPreview() {
        guard preview != nil else { return }
        preview = nil
        notify()
    }

    var selected: PlacedDecoration? { items.first { $0.id == selectedID } }

    func isUnlocked(_ kind: DecorationKind) -> Bool { !kind.lockedByDefault || unlocked.contains(kind.rawValue) }

    /// Used by Catch the Gift to reveal a new extra.
    func unlock(_ kind: DecorationKind) {
        unlocked.insert(kind.rawValue)
        UserDefaults.standard.set(Array(unlocked), forKey: "unlockedDecorations")
        notify()
    }

    // MARK: - Editing

    /// Puts a decoration that was designed in the panel onto the desktop.
    @discardableResult
    func place(_ draft: PlacedDecoration) -> PlacedDecoration {
        var d = add(draft.kind, select: false)
        d.options = draft.options
        d.sag = draft.sag
        if draft.x != 0 || draft.y != 0 {   // it was previewed: keep it right where you saw it
            d.x = draft.x; d.y = draft.y; d.x2 = draft.x2; d.y2 = draft.y2; d.bends = draft.bends
        }
        update(d)
        selectedID = d.id
        Analytics.shared.send("Decoration.added", ["kind": d.kind.rawValue])
        Analytics.shared.reachedAha(via: "decoration")
        return d
    }

    @discardableResult
    func add(_ kind: DecorationKind, select: Bool = true) -> PlacedDecoration {
        let screen = NSScreen.main ?? NSScreen.screens[0]
        let vf = screen.visibleFrame
        let offset = Double((items.count % 6) - 3) * 70
        var d = PlacedDecoration(kind: kind, x: vf.midX + offset, y: vf.minY + 12)
        if kind == .lights {
            d.x = vf.midX - 220 + offset; d.y = vf.maxY - 140
            d.x2 = vf.midX + 220 + offset; d.y2 = vf.maxY - 140
        } else if kind == .wreath || kind == .bells || kind == .star || kind == .ornament || kind == .mistletoe {
            d.y = vf.midY + 120   // things you'd hang up start higher
        }
        items.append(d)
        if select { selectedID = d.id }
        changed()
        return d
    }

    func update(_ d: PlacedDecoration, save: Bool = true) {
        guard let i = items.firstIndex(where: { $0.id == d.id }) else { return }
        items[i] = d
        if save { changed() } else { notify() }
    }

    func setOption(_ key: String, _ value: String, for id: UUID) {
        guard var d = items.first(where: { $0.id == id }) else { return }
        d.options[key] = value
        update(d)
    }

    func remove(_ id: UUID) {
        if let d = items.first(where: { $0.id == id }) { Analytics.shared.send("Decoration.removed", ["kind": d.kind.rawValue]) }
        items.removeAll { $0.id == id }
        if selectedID == id { selectedID = nil }
        changed()
    }

    func removeAll() {
        items.removeAll()
        selectedID = nil
        changed()
    }

    func duplicate(_ id: UUID) {
        guard var d = items.first(where: { $0.id == id }) else { return }
        d.id = UUID()
        d.x += 40; d.x2 += 40
        d.bends = d.bends?.map { CGPoint(x: $0.x + 40, y: $0.y) }
        d.seed = UInt64.random(in: 1...UInt64.max)
        items.append(d)
        selectedID = d.id
        changed()
    }

    func bringToFront(_ id: UUID) {
        guard let i = items.firstIndex(where: { $0.id == id }), i != items.count - 1 else { return }
        let d = items.remove(at: i)
        items.append(d)
        notify()
    }

    // MARK: - Hit testing (global coordinates)

    enum Part { case body, end1, end2, bend1, bend2, remove, resize, rotate }

    /// The selection box around a decoration: centred on it, turned with it.
    struct Box {
        let centre: CGPoint
        let half: CGSize        // half the box's width and height, before turning
        let angle: CGFloat
        func toLocal(_ p: CGPoint) -> CGPoint {
            let dx = p.x - centre.x, dy = p.y - centre.y
            return CGPoint(x: dx * cos(-angle) - dy * sin(-angle), y: dx * sin(-angle) + dy * cos(-angle))
        }
        func toScreen(_ l: CGPoint) -> CGPoint {
            CGPoint(x: centre.x + l.x * cos(angle) - l.y * sin(angle), y: centre.y + l.x * sin(angle) + l.y * cos(angle))
        }
        var corners: [CGPoint] { [CGPoint(x: -half.width, y: -half.height), CGPoint(x: half.width, y: -half.height),
                                  CGPoint(x: -half.width, y: half.height), CGPoint(x: half.width, y: half.height)] }
        /// The round handle above the box that turns the decoration.
        var rotateHandle: CGPoint { CGPoint(x: 0, y: half.height + 30) }
        /// The red ✕, just outside the top-right corner.
        var removeHandle: CGPoint { CGPoint(x: half.width + 18, y: half.height + 18) }
    }

    static let boxPadding: CGFloat = 8

    func box(_ d: PlacedDecoration) -> Box {
        let s = DecorationRenderer.shared.render(d).size
        return Box(centre: CGPoint(x: d.x, y: d.y + s.height / 2),
                   half: CGSize(width: s.width / 2 + Self.boxPadding, height: s.height / 2 + Self.boxPadding),
                   angle: CGFloat(d.rotation ?? 0))
    }

    /// Where the red ✕ sits on a selected decoration, in screen coordinates: the top-right
    /// corner of its outline (for string lights, just above the first end).
    func removeButtonPoint(_ d: PlacedDecoration) -> CGPoint {
        if d.kind == .lights { return CGPoint(x: d.x, y: d.y + 26) }
        let b = box(d)
        return b.toScreen(b.removeHandle)
    }

    func hitTest(_ p: CGPoint) -> (id: UUID, part: Part)? {
        guard !isHidden else { return nil }
        // The ✕ on the selected decoration comes first, so it works even where things overlap.
        if let id = selectedID, let d = items.first(where: { $0.id == id }) {
            let b = removeButtonPoint(d)
            if hypot(p.x - b.x, p.y - b.y) < 14 { return (id, .remove) }
        }
        // The selected decoration's corner handles (resize) and top handle (turn).
        if let id = selectedID, let d = items.first(where: { $0.id == id }), d.kind != .lights {
            let b = box(d), l = b.toLocal(p)
            if hypot(l.x - b.rotateHandle.x, l.y - b.rotateHandle.y) < 13 { return (id, .rotate) }
            if b.corners.contains(where: { hypot(l.x - $0.x, l.y - $0.y) < 12 }) { return (id, .resize) }
            // Anywhere inside its box grabs it, so it's easy to move once selected.
            if abs(l.x) <= b.half.width, abs(l.y) <= b.half.height { return (id, .body) }
        }
        for d in items.reversed() {
            if d.kind == .lights {
                if hypot(p.x - d.x, p.y - d.y) < 16 { return (d.id, .end1) }
                if hypot(p.x - d.x2, p.y - d.y2) < 16 { return (d.id, .end2) }
                // The two shaping points in between can be grabbed once the strand is selected.
                if d.id == selectedID {
                    let b = StringLightsGeometry.bendPoints(d)
                    if hypot(p.x - b[0].x, p.y - b[0].y) < 14 { return (d.id, .bend1) }
                    if hypot(p.x - b[1].x, p.y - b[1].y) < 14 { return (d.id, .bend2) }
                }
                if StringLightsGeometry.distance(from: p, to: d) < 9 { return (d.id, .body) }
                continue
            }
            let r = DecorationRenderer.shared.render(d)
            let l = box(d).toLocal(p)          // undo any turn, then test the picture itself
            let q = CGPoint(x: l.x + r.size.width / 2, y: l.y + r.size.height / 2)
            guard q.x >= 0, q.y >= 0, q.x < r.size.width, q.y < r.size.height else { continue }
            if r.isSolid(at: q) { return (d.id, .body) }
        }
        return nil
    }

    // MARK: - Saving

    private func notify() {
        NotificationCenter.default.post(name: DecorationStore.didChange, object: self)
    }

    private func changed() {
        notify()
        guard DecorationStore.persistenceEnabled else { return }
        saveWork?.cancel()
        let items = self.items
        let url = fileURL
        let work = DispatchWorkItem {
            if let data = try? JSONEncoder().encode(items) { try? data.write(to: url, options: .atomic) }
        }
        saveWork = work
        DispatchQueue.global(qos: .utility).asyncAfter(deadline: .now() + 0.5, execute: work)
    }

    func saveNow() { changed() }

    private func load() {
        guard let data = try? Data(contentsOf: fileURL),
              var list = try? JSONDecoder().decode([PlacedDecoration].self, from: data) else { return }
        // Bring back anything left on a screen that's no longer connected.
        let screens = NSScreen.screens.map { $0.frame }
        if let main = NSScreen.screens.first?.visibleFrame {
            for i in list.indices where !screens.contains(where: { $0.insetBy(dx: -20, dy: -20).contains(list[i].point) }) {
                let dx = main.midX - list[i].x, dy = main.minY + 12 - list[i].y
                list[i].x += dx; list[i].y += dy; list[i].x2 += dx; list[i].y2 += dy
                list[i].bends = list[i].bends?.map { CGPoint(x: $0.x + dx, y: $0.y + dy) }
            }
        }
        items = list
    }
}

enum StringLightsGeometry {
    /// The two shaping points: where you've dragged them, or a third and two thirds of the
    /// way along the simple hanging curve if you haven't yet.
    static func bendPoints(_ d: PlacedDecoration) -> [CGPoint] {
        if let b = d.bends, b.count == 2 { return b }
        let a = d.point, z = d.point2
        let dip = hypot(z.x - a.x, z.y - a.y) * CGFloat(d.sag) * 0.5
        let thirds: [CGFloat] = [1.0 / 3, 2.0 / 3]
        return thirds.map { t in
            CGPoint(x: a.x + (z.x - a.x) * t, y: a.y + (z.y - a.y) * t - dip * 4 * t * (1 - t))
        }
    }

    /// Points along the hanging wire, in the same coordinates as the decoration's ends.
    static func points(_ d: PlacedDecoration, count: Int = 40) -> [CGPoint] {
        if let bends = d.bends, bends.count == 2 {
            return smoothCurve(through: [d.point, bends[0], bends[1], d.point2], count: count)
        }
        let a = d.point, b = d.point2
        let len = hypot(b.x - a.x, b.y - a.y)
        let dip = len * CGFloat(d.sag) * 0.5
        return (0...count).map { i in
            let t = CGFloat(i) / CGFloat(count)
            return CGPoint(x: a.x + (b.x - a.x) * t, y: a.y + (b.y - a.y) * t - dip * 4 * t * (1 - t))
        }
    }

    /// A smooth curve passing through every control point (Catmull-Rom).
    private static func smoothCurve(through c: [CGPoint], count: Int) -> [CGPoint] {
        let segments = c.count - 1
        let per = max(4, count / segments)
        var out: [CGPoint] = [c[0]]
        for i in 0..<segments {
            let p0 = c[max(i - 1, 0)], p1 = c[i], p2 = c[i + 1], p3 = c[min(i + 2, c.count - 1)]
            for s in 1...per {
                let t = CGFloat(s) / CGFloat(per), t2 = t * t, t3 = t2 * t
                func f(_ a: CGFloat, _ b: CGFloat, _ c: CGFloat, _ d: CGFloat) -> CGFloat {
                    0.5 * (2 * b + (-a + c) * t + (2 * a - 5 * b + 4 * c - d) * t2 + (-a + 3 * b - 3 * c + d) * t3)
                }
                out.append(CGPoint(x: f(p0.x, p1.x, p2.x, p3.x), y: f(p0.y, p1.y, p2.y, p3.y)))
            }
        }
        return out
    }

    static func distance(from p: CGPoint, to d: PlacedDecoration) -> CGFloat {
        let pts = points(d)
        var best = CGFloat.greatestFiniteMagnitude
        for (a, b) in zip(pts, pts.dropFirst()) {
            let ab = CGPoint(x: b.x - a.x, y: b.y - a.y)
            let l2 = max(ab.x * ab.x + ab.y * ab.y, 0.001)
            let t = max(0, min(1, ((p.x - a.x) * ab.x + (p.y - a.y) * ab.y) / l2))
            best = min(best, hypot(p.x - (a.x + ab.x * t), p.y - (a.y + ab.y * t)))
        }
        return best
    }
}
