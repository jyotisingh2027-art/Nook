import AppKit
import SwiftUI

// Stickers, text, photos and pen strokes. The photo strip and the album pages both use these.

struct DecorItem: Identifiable, Codable, Equatable {
    enum Kind: String, Codable { case sticker, text, photo }
    var id = UUID()
    var kind: Kind
    /// Sticker name, the words, or the photo's file name.
    var value: String
    var x: CGFloat          // centre, in the board's own units (top-left origin)
    var y: CGFloat
    var size: CGFloat       // sticker width, text size, or photo height
    var rotation: Double = 0
    var font = 0
    var color = 0
}

struct DecorStroke: Identifiable, Codable {
    var id = UUID()
    var points: [CGPoint]
    var color: Int
    var width: CGFloat
}

enum DecorStyle {
    static let colors: [UInt32] = [0x4B1528, 0xFFFFFF, 0xE8437F, 0xE23B3B, 0xFF9A3C, 0xFFD23F, 0x35A06B, 0x3F86E0, 0x8A5FD0, 0x111111]
    static let fonts: [(name: String, faces: [String])] = [
        ("Bubbly", []), ("Script", ["SnellRoundhand-Bold"]), ("Marker", ["MarkerFelt-Wide"]),
        ("Handwritten", ["BradleyHandITCTT-Bold", "Noteworthy-Bold"]), ("Typewriter", ["AmericanTypewriter-Semibold", "AmericanTypewriter"]), ("Classic", ["Didot-Bold", "Georgia-Bold"])
    ]
    static func color(_ i: Int) -> CGColor { Paint.hex(colors[max(0, min(i, colors.count - 1))]) }
    static func font(_ i: Int, _ size: CGFloat) -> NSFont { Paint.font(fonts[max(0, min(i, fonts.count - 1))].faces, size) }
}

/// Everything placed on one strip or one album page.
final class DecorBoard: ObservableObject {
    @Published var size: CGSize
    @Published var items: [DecorItem] = [] { didSet { onChange?() } }
    @Published var strokes: [DecorStroke] = [] { didSet { onChange?() } }
    @Published var selected: UUID?
    @Published var penOn = false { didSet { if penOn { selected = nil } } }
    @Published var penColor = 2
    @Published var penWidth: CGFloat = 1
    var folder: URL?
    var onChange: (() -> Void)?

    init(size: CGSize) { self.size = size }

    var selectedIndex: Int? { items.firstIndex { $0.id == selected } }

    func addSticker(_ name: String) {
        add(DecorItem(kind: .sticker, value: name, x: size.width * .random(in: 0.3...0.7), y: size.height * .random(in: 0.25...0.65),
                      size: min(size.width, size.height) * 0.24, rotation: .random(in: -12...12)))
    }
    func addText(_ text: String = "Write here") {
        add(DecorItem(kind: .text, value: text, x: size.width / 2, y: size.height * 0.5, size: min(size.width, size.height) * 0.1, font: 1, color: 2))
    }
    private func add(_ i: DecorItem) { items.append(i); penOn = false; selected = i.id }

    func update(_ id: UUID, _ change: (inout DecorItem) -> Void) {
        guard let i = items.firstIndex(where: { $0.id == id }) else { return }
        change(&items[i])
    }
    func move(_ id: UUID, to p: CGPoint) {
        update(id) { $0.x = min(max(p.x, 0), size.width); $0.y = min(max(p.y, 0), size.height) }
    }
    @discardableResult func removeSelected() -> Bool {
        guard let i = selectedIndex else { return false }
        items.remove(at: i); selected = nil
        return true
    }
    func beginStroke(_ p: CGPoint) { strokes.append(DecorStroke(points: [p], color: penColor, width: size.width * 0.011 * penWidth)) }
    func extendStroke(_ p: CGPoint) { if !strokes.isEmpty { strokes[strokes.count - 1].points.append(p) } }
    func clear() { items = []; strokes = []; selected = nil; penOn = false }

    /// Draws everything into a top-left context that uses the board's own units.
    func draw(_ ctx: CGContext) { DecorArt.draw(items, strokes, folder: folder, ctx) }
}

enum DecorArt {
    private static let cache: NSCache<NSString, CGImage> = { let c = NSCache<NSString, CGImage>(); c.countLimit = 160; return c }()

    /// The item's picture, and its size on the board.
    static func picture(_ i: DecorItem, folder: URL?) -> (image: CGImage, size: CGSize)? {
        switch i.kind {
        case .sticker:
            return (sticker(i.value), CGSize(width: i.size, height: i.size))
        case .photo:
            guard let img = photo(folder?.appendingPathComponent(i.value)) else { return nil }
            return (img, CGSize(width: i.size * CGFloat(img.width) / CGFloat(img.height), height: i.size))
        case .text:
            let img = text(i.value.isEmpty ? " " : i.value, i.font, i.color)
            return (img, CGSize(width: CGFloat(img.width) * i.size / 120, height: CGFloat(img.height) * i.size / 120))
        }
    }

    static func photo(_ url: URL?) -> CGImage? {
        guard let url else { return nil }
        let key = url.path as NSString
        if let c = cache.object(forKey: key) { return c }
        guard let src = CGImageSourceCreateWithURL(url as CFURL, nil), let img = CGImageSourceCreateImageAtIndex(src, 0, nil) else { return nil }
        cache.setObject(img, forKey: key)
        return img
    }

    private static func text(_ s: String, _ font: Int, _ color: Int) -> CGImage {
        let key = "t\(font).\(color).\(s)" as NSString
        if let c = cache.object(forKey: key) { return c }
        let para = NSMutableParagraphStyle(); para.alignment = .center
        let str = NSAttributedString(string: s, attributes: [.font: DecorStyle.font(font, 120), .paragraphStyle: para,
                                                             .foregroundColor: NSColor(cgColor: DecorStyle.color(color)) ?? .black])
        let b = str.boundingRect(with: CGSize(width: 4000, height: 4000), options: [.usesLineFragmentOrigin])
        let w = ceil(b.width) + 60, h = ceil(b.height) + 30
        let img = Paint.image(w, h) { _ in str.draw(with: CGRect(x: 30, y: 15, width: w - 60, height: h - 30), options: [.usesLineFragmentOrigin]) }
        cache.setObject(img, forKey: key)
        return img
    }

    static func draw(_ items: [DecorItem], _ strokes: [DecorStroke], folder: URL?, _ ctx: CGContext) {
        // Photos lie on the page; pen, stickers and words go on top.
        for i in items where i.kind == .photo { drawItem(i, folder, ctx) }
        for s in strokes {
            guard let f = s.points.first else { continue }
            ctx.line(s.points.count == 1 ? [f, CGPoint(x: f.x + 0.1, y: f.y)] : s.points, DecorStyle.color(s.color), s.width)
        }
        for i in items where i.kind != .photo { drawItem(i, folder, ctx) }
    }

    private static func drawItem(_ i: DecorItem, _ folder: URL?, _ ctx: CGContext) {
        guard let p = picture(i, folder: folder) else { return }
        ctx.saveGState()
        ctx.translateBy(x: i.x, y: i.y); ctx.rotate(by: CGFloat(i.rotation) * .pi / 180)
        let r = CGRect(x: -p.size.width / 2, y: -p.size.height / 2, width: p.size.width, height: p.size.height)
        if i.kind == .photo {
            ctx.saveGState()
            ctx.setShadow(offset: CGSize(width: 0, height: -5), blur: 14, color: Paint.hex(0, 0.35)); ctx.box(r, Paint.hex(0xFFFFFF)); ctx.restoreGState()
        }
        ctx.picture(p.image, in: r)
        ctx.restoreGState()
    }

    // MARK: Stickers

    static let packs: [(name: String, stickers: [String])] = [
        ("Cute", ["bow", "bunny", "bear", "strawberry", "cherry", "daisy", "hearts", "smile", "cloud", "camera", "sparkles", "eyes"]),
        ("Words", ["w:cutie", "w:besties", "w:xoxo", "w:yay!", "w:love you", "w:best day", "w:so fun", "w:slay", "w:family", "w:party!", "w:forever", "w:hello"]),
        ("Party", ["🎉", "🎂", "🎈", "🥳", "🪩", "👑", "🎁", "🕶️", "🎓", "🥂", "💐", "💍"]),
        ("Festive", ["🪔", "🎄", "⛄️", "🎃", "🌙", "🐰", "🧧", "🕎", "🎆", "🌼", "🎅", "❄️"]),
        ("Mood", ["💜", "💕", "✨", "🔥", "🌈", "🦋", "🌸", "🍓", "🧸", "🍪", "☕️", "⭐️"])
    ]

    /// A die-cut sticker: the drawing with a white edge and a soft shadow.
    static func sticker(_ name: String) -> CGImage {
        let key = "s\(name)" as NSString
        if let c = cache.object(forKey: key) { return c }
        let S: CGFloat = 320
        let art = Paint.image(S, S) { drawArt(name, $0, S) }
        let white = Paint.image(S, S) { ctx in
            ctx.picture(art, in: CGRect(x: 0, y: 0, width: S, height: S))
            ctx.setBlendMode(.sourceIn); ctx.box(CGRect(x: 0, y: 0, width: S, height: S), Paint.hex(0xFFFFFF))
        }
        let edge = Paint.image(S, S) { ctx in
            for k in 0..<28 { let a = CGFloat(k) / 28 * .pi * 2; ctx.picture(white, in: CGRect(x: cos(a) * 11, y: sin(a) * 11, width: S, height: S)) }
        }
        let out = Paint.image(S, S) { ctx in
            ctx.saveGState(); ctx.setShadow(offset: CGSize(width: 0, height: -4), blur: 9, color: Paint.hex(0x40102A, 0.4))
            ctx.picture(edge, in: CGRect(x: 0, y: 0, width: S, height: S)); ctx.restoreGState()
            ctx.picture(art, in: CGRect(x: 0, y: 0, width: S, height: S))
        }
        cache.setObject(out, forKey: key)
        return out
    }

    private static func drawArt(_ name: String, _ c: CGContext, _ S: CGFloat) {
        let ink = Paint.hex(0x5A2A3A), pink = Paint.hex(0xFF8FB4), m = S / 2
        func eyes(_ y: CGFloat, _ gap: CGFloat) {
            for d in [CGFloat(-1), 1] { c.circle(m + d * gap, y, 9, ink); c.circle(m + d * gap + 3, y - 3, 3, Paint.hex(0xFFFFFF)); c.circle(m + d * gap * 1.7, y + 20, 13, Paint.hex(0xFF9DB8, 0.75)) }
        }
        func smileLine(_ y: CGFloat, _ w: CGFloat) { c.line((0...10).map { let u = CGFloat($0) / 10; return CGPoint(x: m - w + w * 2 * u, y: y + sin(u * .pi) * w * 0.7) }, ink, 5) }
        switch name {
        case "bow": c.bow(m, m - 12, 200, Paint.hex(0xFF6F9F))
        case "bunny", "bear":
            let bunny = name == "bunny", fur = Paint.hex(bunny ? 0xFFF4F6 : 0xD9A273), edge = Paint.shade(fur, -0.22)
            for d in [CGFloat(-1), 1] {
                if bunny {
                    c.setFillColor(edge); c.fillEllipse(in: CGRect(x: m + d * 42 - 27, y: 34, width: 54, height: 134)); c.setFillColor(fur); c.fillEllipse(in: CGRect(x: m + d * 42 - 23, y: 38, width: 46, height: 126))
                    c.setFillColor(pink); c.fillEllipse(in: CGRect(x: m + d * 42 - 11, y: 58, width: 22, height: 84))
                } else { c.circle(m + d * 74, 96, 38, edge); c.circle(m + d * 74, 96, 34, fur); c.circle(m + d * 74, 98, 18, Paint.hex(0xF3CBA5)) }
            }
            c.setFillColor(edge); c.fillEllipse(in: CGRect(x: m - 108, y: 100, width: 216, height: 178)); c.setFillColor(fur); c.fillEllipse(in: CGRect(x: m - 104, y: 104, width: 208, height: 170))
            if !bunny { c.setFillColor(Paint.hex(0xF6DCC0)); c.fillEllipse(in: CGRect(x: m - 38, y: 192, width: 76, height: 58)) }
            eyes(184, 44); c.setFillColor(ink); c.fillEllipse(in: CGRect(x: m - 9, y: 200, width: 18, height: 12)); smileLine(216, 13)
            c.bow(m + (bunny ? 62 : 0), bunny ? 122 : 104, 64, Paint.hex(0xFF6F9F))
        case "strawberry":
            let p = CGMutablePath(); p.move(to: CGPoint(x: m, y: 276))
            p.addCurve(to: CGPoint(x: m, y: 96), control1: CGPoint(x: m - 120, y: 236), control2: CGPoint(x: m - 130, y: 72)); p.addCurve(to: CGPoint(x: m, y: 276), control1: CGPoint(x: m + 130, y: 72), control2: CGPoint(x: m + 120, y: 236))
            c.setFillColor(Paint.hex(0xF04E63)); c.addPath(p); c.fillPath()
            for (x, y) in [(-50, 140), (0, 128), (50, 140), (-58, 180), (58, 180), (-26, 232), (26, 232), (0, 256)] { c.setFillColor(Paint.hex(0xFFE08A)); c.fillEllipse(in: CGRect(x: m + CGFloat(x) - 4, y: CGFloat(y) - 6, width: 8, height: 13)) }
            c.star(m, 92, 58, Paint.hex(0x5DAF5B), points: 6, inner: 0.45); c.box(CGRect(x: m - 5, y: 44, width: 10, height: 42), Paint.hex(0x4A9148), radius: 5); eyes(184, 30); smileLine(198, 11)
        case "cherry":
            c.line([CGPoint(x: 112, y: 210), CGPoint(x: 134, y: 120), CGPoint(x: 190, y: 54)], Paint.hex(0x5D8F45), 8); c.line([CGPoint(x: 212, y: 222), CGPoint(x: 206, y: 130), CGPoint(x: 190, y: 54)], Paint.hex(0x5D8F45), 8)
            c.setFillColor(Paint.hex(0x6DB255)); c.fillEllipse(in: CGRect(x: 186, y: 44, width: 84, height: 40))
            for (x, y) in [(CGFloat(108), CGFloat(222)), (212, 232)] { c.circle(x, y, 47, Paint.hex(0xE63950)); c.circle(x - 16, y - 17, 10, Paint.hex(0xFFFFFF, 0.8)) }
        case "daisy":
            for k in 0..<10 { let a = CGFloat(k) / 10 * .pi * 2; c.circle(m + cos(a) * 72, m + sin(a) * 72, 36, Paint.hex(k.isMultiple(of: 2) ? 0xFFFFFF : 0xFFE3EE)) }
            c.circle(m, m, 52, Paint.hex(0xFFC83D)); for d in [CGFloat(-1), 1] { c.circle(m + d * 17, m - 5, 6, ink) }; smileLine(m + 8, 12)
        case "hearts": c.heart(130, 180, 130, Paint.hex(0xFF5C8A)); c.heart(222, 118, 86, Paint.hex(0xFFA3C0)); c.heart(236, 226, 58, Paint.hex(0xE8437F)); c.circle(104, 146, 11, Paint.hex(0xFFFFFF, 0.75))
        case "smile": c.circle(m, m, 106, Paint.hex(0xFFD23F)); c.circle(m - 40, m - 46, 14, Paint.hex(0xFFFFFF, 0.6)); for d in [CGFloat(-1), 1] { c.setFillColor(ink); c.fillEllipse(in: CGRect(x: m + d * 34 - 9, y: m - 38, width: 18, height: 34)) }; smileLine(m + 14, 50)
        case "cloud": for (x, y, r) in [(CGFloat(96), CGFloat(188), CGFloat(50)), (136, 146, 58), (196, 140, 62), (232, 188, 48), (160, 198, 52)] { c.circle(x, y, r, Paint.hex(0xBFE3FA)) }; eyes(178, 32); smileLine(190, 11)
        case "camera":
            c.box(CGRect(x: 104, y: 78, width: 72, height: 50), Paint.hex(0xE8437F), radius: 12); c.box(CGRect(x: 46, y: 104, width: 228, height: 148), Paint.hex(0xFF8FB4), radius: 28); c.box(CGRect(x: 46, y: 150, width: 228, height: 34), Paint.hex(0xFFD0DF))
            c.circle(m, 180, 54, Paint.hex(0xFFFFFF)); c.circle(m, 180, 42, Paint.hex(0x5A2A3A)); c.circle(m, 180, 24, Paint.hex(0x8A5FD0)); c.circle(m - 13, 167, 9, Paint.hex(0xFFFFFF)); c.circle(244, 130, 10, Paint.hex(0xFFD23F))
        case "sparkles": for (x, y, r, col) in [(CGFloat(134), CGFloat(174), CGFloat(96), UInt32(0xFFD23F)), (228, 100, 50, 0xFF9DC0), (236, 232, 38, 0xB79AF0)] { c.star(x, y, r, Paint.hex(col), points: 4, inner: 0.32) }
        case "eyes": for x in [CGFloat(98), 222] { StripRenderer.drawEye(ctx: c, center: CGPoint(x: x, y: m), diameter: 116, color: ink) }
        default:
            if name.hasPrefix("w:") {
                let word = String(name.dropFirst(2)), tone = [0xE8437F, 0x8A5FD0, 0x3F86E0, 0xF07A2A, 0x35A06B][word.count % 5] as UInt32
                var size: CGFloat = 120
                while NSAttributedString(string: word, attributes: [.font: Paint.font(["MarkerFelt-Wide"], size)]).size().width > S - 44 { size -= 4 }
                c.text(word, m, m, Paint.font(["MarkerFelt-Wide"], size), Paint.hex(tone))
                c.heart(m + 96, m - size * 0.62 - 6, 34, Paint.hex(0xFF8FB4))
            } else { c.text(name, m, m, NSFont.systemFont(ofSize: 208), ink) }
        }
    }
}

// MARK: - On screen

/// A picture you can decorate: drag things, use the corner handle to resize and turn, or draw with the pen.
struct DecorCanvas: View {
    @ObservedObject var board: DecorBoard
    let base: CGImage?
    let scale: CGFloat
    @State private var drawing = false
    @State private var grab: CGSize?

    var body: some View {
        let w = board.size.width * scale, h = board.size.height * scale
        ZStack(alignment: .topLeading) {
            if let base {
                Image(decorative: base, scale: 1).resizable().interpolation(.high).frame(width: w, height: h)
                    .onTapGesture { board.selected = nil }
            }
            ForEach(board.items.filter { $0.kind == .photo }) { item($0) }
            Canvas { ctx, _ in
                for s in board.strokes {
                    var p = Path()
                    p.addLines(s.points.map { CGPoint(x: $0.x * scale, y: $0.y * scale) })
                    if s.points.count == 1, let f = s.points.first { p.addLine(to: CGPoint(x: f.x * scale + 0.1, y: f.y * scale)) }
                    ctx.stroke(p, with: .color(Color(cgColor: DecorStyle.color(s.color))), style: StrokeStyle(lineWidth: s.width * scale, lineCap: .round, lineJoin: .round))
                }
            }
            .frame(width: w, height: h).allowsHitTesting(false)
            ForEach(board.items.filter { $0.kind != .photo }) { item($0) }
            if let i = board.selectedIndex { handles(board.items[i]) }
            if board.penOn {
                Color.clear.contentShape(Rectangle()).frame(width: w, height: h)
                    .gesture(DragGesture(minimumDistance: 0, coordinateSpace: .named("board"))
                        .onChanged { v in
                            let p = CGPoint(x: v.location.x / scale, y: v.location.y / scale)
                            if drawing { board.extendStroke(p) } else { drawing = true; board.beginStroke(p) }
                        }
                        .onEnded { _ in drawing = false })
            }
        }
        .frame(width: w, height: h)
        .coordinateSpace(name: "board")
        .clipped()
    }

    @ViewBuilder private func item(_ i: DecorItem) -> some View {
        if let p = DecorArt.picture(i, folder: board.folder) {
            Image(decorative: p.image, scale: 1).resizable().interpolation(.high)
                .frame(width: p.size.width * scale, height: p.size.height * scale)
                .background(i.kind == .photo ? Color.white.shadow(color: .black.opacity(0.35), radius: 5, y: 3) : nil)
                .rotationEffect(.degrees(i.rotation))
                .contentShape(Rectangle())
                .gesture(DragGesture(minimumDistance: 0, coordinateSpace: .named("board"))
                    .onChanged { v in
                        if grab == nil { grab = CGSize(width: i.x - v.startLocation.x / scale, height: i.y - v.startLocation.y / scale); board.selected = i.id }
                        board.move(i.id, to: CGPoint(x: v.location.x / scale + grab!.width, y: v.location.y / scale + grab!.height))
                    }
                    .onEnded { _ in grab = nil })
                .position(x: i.x * scale, y: i.y * scale)
        }
    }

    @ViewBuilder private func handles(_ i: DecorItem) -> some View {
        if let p = DecorArt.picture(i, folder: board.folder) {
            Rectangle().stroke(BoothTheme.pink, style: StrokeStyle(lineWidth: 1.5, dash: [5, 4]))
                .frame(width: p.size.width * scale, height: p.size.height * scale)
                .rotationEffect(.degrees(i.rotation)).position(x: i.x * scale, y: i.y * scale).allowsHitTesting(false)
            knob("xmark", .red).onTapGesture { board.removeSelected() }.position(corner(i, p.size, 1, -1))
            knob("arrow.up.left.and.arrow.down.right", BoothTheme.pink)
                .gesture(DragGesture(minimumDistance: 0, coordinateSpace: .named("board")).onChanged { v in
                    let dx = v.location.x / scale - i.x, dy = v.location.y / scale - i.y
                    let ratio = p.size.height / i.size, aspect = p.size.width / p.size.height
                    let height = hypot(dx, dy) * 2 / sqrt(1 + aspect * aspect)
                    board.update(i.id) {
                        $0.size = min(max(height / ratio, 24), board.size.height)
                        $0.rotation = Double(atan2(dy, dx) - atan2(1, aspect)) * 180 / .pi
                    }
                })
                .position(corner(i, p.size, 1, 1))
        }
    }

    /// A corner of the item on screen, kept reachable when the item hangs over the edge.
    private func corner(_ i: DecorItem, _ size: CGSize, _ dx: CGFloat, _ dy: CGFloat) -> CGPoint {
        let a: CGFloat = CGFloat(i.rotation) * .pi / 180
        let ox: CGFloat = dx * size.width / 2, oy: CGFloat = dy * size.height / 2
        let x: CGFloat = (i.x + ox * cos(a) - oy * sin(a)) * scale
        let y: CGFloat = (i.y + ox * sin(a) + oy * cos(a)) * scale
        return CGPoint(x: min(max(x, 12), board.size.width * scale - 12), y: min(max(y, 12), board.size.height * scale - 12))
    }

    private func knob(_ symbol: String, _ color: Color) -> some View {
        Image(systemName: symbol).font(.system(size: 9, weight: .bold)).foregroundColor(.white)
            .frame(width: 21, height: 21).background(Circle().fill(color)).overlay(Circle().stroke(Color.white, lineWidth: 1.5))
            .contentShape(Circle())
    }
}

/// Sticker, text and pen controls for a board.
struct DecorTools: View {
    enum Tab: String, CaseIterable { case stickers = "Stickers", text = "Text", draw = "Draw" }
    @ObservedObject var board: DecorBoard
    @State var tab: Tab = .stickers
    @State private var pack = 0

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            BoothTabs(titles: Tab.allCases.map(\.rawValue), selected: Tab.allCases.firstIndex(of: tab)!) {
                tab = Tab.allCases[$0]
                board.penOn = tab == .draw
            }
            switch tab {
            case .stickers: stickers
            case .text: text
            case .draw: draw
            }
        }
        .onChange(of: board.selected) { _ in
            if let i = board.selectedIndex, board.items[i].kind == .text { tab = .text }
        }
        .onDisappear { board.penOn = false }
    }

    private var stickers: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 4) {
                ForEach(0..<DecorArt.packs.count, id: \.self) { i in
                    Button { pack = i } label: {
                        Text(DecorArt.packs[i].name).font(BoothTheme.rounded(11, .bold)).lineLimit(1).fixedSize().padding(.horizontal, 7).padding(.vertical, 4)
                            .foregroundColor(pack == i ? .white : BoothTheme.ink).background(Capsule().fill(pack == i ? BoothTheme.pink : Color.white)).contentShape(Capsule())
                    }.buttonStyle(.plain)
                }
            }
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 4), spacing: 6) {
                ForEach(DecorArt.packs[pack].stickers, id: \.self) { s in
                    Button { board.addSticker(s) } label: {
                        Image(decorative: DecorArt.sticker(s), scale: 1).resizable().aspectRatio(1, contentMode: .fit).padding(3)
                            .background(RoundedRectangle(cornerRadius: 10).fill(Color.white)).contentShape(Rectangle())
                    }.buttonStyle(.plain)
                }
            }
            Text("Click to add. Drag to move, pull the pink corner to resize or turn.").font(BoothTheme.rounded(11)).foregroundColor(BoothTheme.ink.opacity(0.7)).fixedSize(horizontal: false, vertical: true)
        }
    }

    private var text: some View {
        VStack(alignment: .leading, spacing: 10) {
            BoothButton(title: "Add text", symbol: "plus", small: true) { board.addText() }
            if let i = board.selectedIndex, board.items[i].kind == .text {
                let id = board.items[i].id
                TextField("Write here", text: Binding(get: { board.items.first { $0.id == id }?.value ?? "" }, set: { v in board.update(id) { $0.value = v } }), axis: .vertical)
                    .textFieldStyle(.plain).font(BoothTheme.rounded(14, .medium)).foregroundColor(BoothTheme.ink).padding(8)
                    .background(RoundedRectangle(cornerRadius: 9).fill(Color.white))
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 6), GridItem(.flexible())], spacing: 6) {
                    ForEach(0..<DecorStyle.fonts.count, id: \.self) { f in
                        Button { board.update(id) { $0.font = f } } label: {
                            Text(DecorStyle.fonts[f].name).font(Font(DecorStyle.font(f, 14))).lineLimit(1).foregroundColor(BoothTheme.ink)
                                .frame(maxWidth: .infinity, minHeight: 28).background(RoundedRectangle(cornerRadius: 8).fill(Color.white))
                                .overlay(RoundedRectangle(cornerRadius: 8).stroke(board.items[i].font == f ? BoothTheme.pink : .clear, lineWidth: 2)).contentShape(Rectangle())
                        }.buttonStyle(.plain)
                    }
                }
                swatches(board.items[i].color) { c in board.update(id) { $0.color = c } }
            } else {
                Text("Click a text to change its words, font or colour.").font(BoothTheme.rounded(11)).foregroundColor(BoothTheme.ink.opacity(0.7))
            }
        }
    }

    private var draw: some View {
        VStack(alignment: .leading, spacing: 10) {
            swatches(board.penColor) { board.penColor = $0; board.penOn = true }
            HStack(spacing: 14) {
                ForEach([CGFloat(0.5), 1, 2.2], id: \.self) { w in
                    Button { board.penWidth = w; board.penOn = true } label: {
                        Circle().fill(BoothTheme.ink).frame(width: 7 + w * 6, height: 7 + w * 6).frame(width: 30, height: 30)
                            .background(Circle().fill(board.penWidth == w ? BoothTheme.pink.opacity(0.35) : Color.white)).contentShape(Circle())
                    }.buttonStyle(.plain)
                }
                Spacer()
            }
            HStack {
                BoothButton(title: "Undo", symbol: "arrow.uturn.backward", small: true) { if !board.strokes.isEmpty { board.strokes.removeLast() } }
                BoothButton(title: "Clear", symbol: "eraser", small: true) { board.strokes = [] }
            }
            Text("Draw straight onto the picture with your mouse.").font(BoothTheme.rounded(11)).foregroundColor(BoothTheme.ink.opacity(0.7))
        }
    }

    private func swatches(_ on: Int, _ pick: @escaping (Int) -> Void) -> some View {
        LazyVGrid(columns: Array(repeating: GridItem(.fixed(28), spacing: 10), count: 5), alignment: .leading, spacing: 9) {
            ForEach(0..<DecorStyle.colors.count, id: \.self) { i in
                Button { pick(i) } label: {
                    Circle().fill(Color(cgColor: DecorStyle.color(i))).frame(width: 24, height: 24)
                        .overlay(Circle().stroke(on == i ? BoothTheme.pink : BoothTheme.ink.opacity(0.2), lineWidth: on == i ? 3 : 1).padding(-2)).contentShape(Circle())
                }.buttonStyle(.plain)
            }
        }
    }
}
