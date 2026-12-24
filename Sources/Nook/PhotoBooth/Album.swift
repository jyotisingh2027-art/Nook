import AppKit
import SwiftUI

struct AlbumPage: Codable, Identifiable {
    var id = UUID()
    var items: [DecorItem] = []
    var strokes: [DecorStroke] = []
}

struct AlbumBook: Codable {
    var title = "Our Little Moments"
    var name = ""
    var color = 0
    var theme = AlbumTheme.sweetheart
    var cover = AlbumPage()
    var pages: [AlbumPage] = []
}

/// How the album's paper and cover look.
enum AlbumTheme: String, Codable, CaseIterable, Identifiable {
    case sweetheart, scrapbook, garden, starry, winter, party
    var id: String { rawValue }
    var title: String {
        switch self {
        case .sweetheart: return "Sweetheart"
        case .scrapbook: return "Scrapbook"
        case .garden: return "Garden"
        case .starry: return "Starry night"
        case .winter: return "Winter"
        case .party: return "Party"
        }
    }
    var dark: Bool { self == .starry }

    /// The paper of page n.
    func paper(_ c: CGContext, _ n: Int) {
        let W = AlbumArt.size.width, H = AlbumArt.size.height
        let p = BackdropPainter(c, seed: UInt64(n * 7 + 3))
        func fill(_ a: UInt32, _ b: UInt32) { c.gradient(CGRect(x: 0, y: 0, width: W, height: H), [Paint.hex(a), Paint.hex(b)]) }
        switch self {
        case .sweetheart:
            fill(0xFFF4F6, 0xFFE6EC)
            if n.isMultiple(of: 2) { for x in stride(from: CGFloat(0), to: W, by: 80) { c.box(CGRect(x: x, y: 0, width: 40, height: H), Paint.hex(0xFFC4D4, 0.28)) }; for y in stride(from: CGFloat(0), to: H, by: 80) { c.box(CGRect(x: 0, y: y, width: W, height: 40), Paint.hex(0xFFC4D4, 0.28)) } }
            else { for _ in 0..<60 { c.heart(p.r(0, W), p.r(0, H), p.r(18, 40), Paint.hex(0xFFB4C8, 0.45)) } }
            c.bow(W - 110, 96, 120, Paint.hex(0xFF8FB1))
        case .scrapbook:
            fill(0xD9B98F, 0xCDA97B)
            for _ in 0..<1500 { let x = p.r(0, W), y = p.r(0, H); c.line([CGPoint(x: x, y: y), CGPoint(x: x + p.r(-9, 9), y: y + p.r(-9, 9))], Paint.hex(p.pick([0x8A6238, 0xF4E1C2]), 0.35), 1.4) }
            c.setLineDash(phase: 0, lengths: [22, 14]); c.setStrokeColor(Paint.hex(0xFFFFFF, 0.75)); c.setLineWidth(4); c.stroke(CGRect(x: 40, y: 40, width: W - 80, height: H - 80)); c.setLineDash(phase: 0, lengths: [])
            for (x, y, a, col) in [(CGFloat(150), CGFloat(66), CGFloat(-0.5), UInt32(0x8FC1B5)), (W - 150, 66, 0.5, 0xF2A7B5)] { c.saveGState(); c.translateBy(x: x, y: y); c.rotate(by: a); c.box(CGRect(x: -110, y: -24, width: 220, height: 48), Paint.hex(col, 0.85)); for k in 0..<7 { c.circle(-90 + CGFloat(k) * 30, 0, 7, Paint.hex(0xFFFFFF, 0.7)) }; c.restoreGState() }
        case .garden:
            fill(0xFDFBF2, 0xF3F1DF)
            let cols: [UInt32] = [0xF2A7B5, 0xF7D9C8, 0xFFFFFF, 0xE8837A]
            var one: [CGPoint] = [], two: [CGPoint] = []
            for i in 0..<9 {
                let d = CGFloat(i) * 38
                one.append(CGPoint(x: 30 + d, y: i.isMultiple(of: 2) ? 40 : 58)); one.append(CGPoint(x: 34, y: 80 + d))
                two.append(CGPoint(x: W - 30 - d, y: H - 40)); two.append(CGPoint(x: W - 34, y: H - 80 - d))
            }
            p.garland(one, cols, size: 30, leaves: 0x7FA071)
            p.garland(two, cols, size: 30, leaves: 0x7FA071)
        case .starry:
            fill(0x1D1840, 0x3A2A66)
            for _ in 0..<240 { c.circle(p.r(0, W), p.r(0, H), p.r(1, 3.4), Paint.hex(0xFFFFFF, p.r(0.3, 0.95))) }
            for _ in 0..<16 { c.star(p.r(0, W), p.r(0, H), p.r(12, 26), Paint.hex(0xFFE08A, 0.85), points: 4, inner: 0.25) }
            p.crescent(W - 120, 130, 62, 0xFFE3A3)
        case .winter:
            fill(0xE3EFFB, 0xF8FBFF)
            for _ in 0..<130 { c.circle(p.r(0, W), p.r(0, H * 0.85), p.r(3, 10), Paint.hex(0xFFFFFF)) }
            c.setFillColor(Paint.hex(0xFFFFFF)); c.fillEllipse(in: CGRect(x: -200, y: H - 130, width: W + 400, height: 320))
            for (x, h) in [(CGFloat(90), CGFloat(210)), (220, 150), (W - 90, 220), (W - 215, 140)] { p.pine(x, H - 40, h, 0x4F8A86, snow: true) }
        case .party:
            fill(0xFFFDF6, 0xFFF3E4)
            let cols: [UInt32] = [0xFF8FB1, 0xFFD36B, 0x8FD0F5, 0xB79AF0, 0x8EDBB0]
            for i in 0..<150 { c.saveGState(); c.translateBy(x: p.r(0, W), y: p.r(0, H)); c.rotate(by: p.r(0, 3)); c.box(CGRect(x: -12, y: -5, width: 24, height: 10), Paint.hex(cols[i % 5], 0.75), radius: 4); c.restoreGState() }
            for i in 0..<10 { let x = CGFloat(i) * 104 + 32, y = sin(CGFloat(i) / 9 * .pi) * 46; c.poly([CGPoint(x: x - 42, y: y), CGPoint(x: x + 42, y: y), CGPoint(x: x, y: y + 88)], Paint.hex(cols[i % 5])) }
        }
    }
}

enum AlbumArt {
    static let size = CGSize(width: 1000, height: 1300)
    static let colors: [(name: String, hex: UInt32)] = [("Rose", 0xD65C86), ("Plum", 0x5A2347), ("Lilac", 0x9C82CC), ("Cream", 0xEBD9BC), ("Forest", 0x2F5D4C), ("Navy", 0x25355F), ("Sky", 0x7FB0DB), ("Cocoa", 0x6E4630), ("Red", 0xA92B3A), ("Black", 0x26222A)]

    static func paper(_ book: AlbumBook, _ n: Int, _ c: CGContext) {
        c.saveGState(); c.clip(to: CGRect(origin: .zero, size: size))
        book.theme.paper(c, n)
        c.text("\(n + 1)", size.width / 2, size.height - 34, StripRenderer.roundedFont(size: 26, weight: .bold), book.theme.dark ? Paint.hex(0xFFFFFF, 0.6) : Paint.hex(0x4B1528, 0.45))
        c.restoreGState()
    }

    static func cover(_ book: AlbumBook, _ c: CGContext) {
        let W = size.width, H = size.height, base = Paint.hex(colors[min(book.color, colors.count - 1)].hex)
        let light = book.color == 3, foil = Paint.hex(light ? 0x9B6B35 : 0xF6DDA4)
        var g = PaintRandom(5)
        c.box(CGRect(x: 0, y: 0, width: W, height: H), base)
        for _ in 0..<5200 { let x = CGFloat.random(in: 0...W, using: &g), y = CGFloat.random(in: 0...H, using: &g); c.box(CGRect(x: x, y: y, width: 7, height: 1.6), Paint.shade(base, .random(in: -0.22...0.2, using: &g), alpha: 0.5)) }
        c.gradient(CGRect(x: 0, y: 0, width: 96, height: H), [Paint.shade(base, -0.38), Paint.shade(base, -0.1), Paint.shade(base, -0.3)], horizontal: true)
        c.setStrokeColor(foil); c.setLineWidth(5); c.addPath(CGPath(roundedRect: CGRect(x: 146, y: 56, width: W - 202, height: H - 112), cornerWidth: 34, cornerHeight: 34, transform: nil)); c.strokePath()
        c.setLineWidth(2); c.addPath(CGPath(roundedRect: CGRect(x: 162, y: 72, width: W - 234, height: H - 144), cornerWidth: 26, cornerHeight: 26, transform: nil)); c.strokePath()
        let mid = (W + 96) / 2 - 4
        // A little emblem for the theme
        switch book.theme {
        case .sweetheart: c.bow(mid, 262, 230, foil)
        case .scrapbook: c.picture(DecorArt.sticker("camera"), in: CGRect(x: mid - 130, y: 140, width: 260, height: 260))
        case .garden: let p = BackdropPainter(c, seed: 2); p.garland((0..<9).map { let a = CGFloat($0) / 8 * .pi; return CGPoint(x: mid - cos(a) * 200, y: 330 - sin(a) * 110) }, [0xF2A7B5, 0xFFFFFF, 0xF7D9C8], size: 32, leaves: 0x86A877)
        case .starry: BackdropPainter(c, seed: 2).crescent(mid - 20, 260, 86, light ? 0x9B6B35 : 0xF6DDA4); for (x, y, r) in [(CGFloat(110), CGFloat(-60), CGFloat(24)), (150, 30, 16), (-150, -40, 18)] { c.star(mid + x, 260 + y, r, foil, points: 4, inner: 0.25) }
        case .winter: for k in 0..<6 { let a = CGFloat(k) / 6 * .pi * 2, u = CGPoint(x: cos(a), y: sin(a)); c.line([CGPoint(x: mid, y: 262), CGPoint(x: mid + u.x * 112, y: 262 + u.y * 112)], foil, 11); for d in [CGFloat(-0.7), 0.7] { c.line([CGPoint(x: mid + u.x * 64, y: 262 + u.y * 64), CGPoint(x: mid + u.x * 64 + cos(a + d) * 42, y: 262 + u.y * 64 + sin(a + d) * 42)], foil, 9) } }
        case .party: for (dx, col) in [(CGFloat(-86), UInt32(0xFFB7CB)), (86, 0xA9DDF5), (0, 0xFFD36B)] { BackdropPainter(c, seed: 1).balloon(mid + dx, 220 + abs(dx) * 0.4, 70, col, string: true) }
        }
        // Title, wrapped and shrunk to fit
        func words(_ s: String, _ font: NSFont, _ r: CGRect) -> CGFloat {
            let para = NSMutableParagraphStyle(); para.alignment = .center
            var f = font
            func str() -> NSAttributedString { NSAttributedString(string: s, attributes: [.font: f, .foregroundColor: NSColor(cgColor: foil)!, .paragraphStyle: para]) }
            var h = str().boundingRect(with: CGSize(width: r.width, height: 4000), options: .usesLineFragmentOrigin).height
            while h > r.height && f.pointSize > 24 { f = NSFont(descriptor: f.fontDescriptor, size: f.pointSize - 4) ?? f; h = str().boundingRect(with: CGSize(width: r.width, height: 4000), options: .usesLineFragmentOrigin).height }
            str().draw(with: CGRect(x: r.minX, y: r.minY + (r.height - h) / 2, width: r.width, height: h + 8), options: .usesLineFragmentOrigin)
            return h
        }
        _ = words(book.title, Paint.script(150), CGRect(x: 200, y: 430, width: W - 310, height: 420))
        c.line([CGPoint(x: mid - 130, y: 902), CGPoint(x: mid - 26, y: 902)], foil, 3); c.line([CGPoint(x: mid + 26, y: 902), CGPoint(x: mid + 130, y: 902)], foil, 3); c.heart(mid, 902, 30, foil)
        if !book.name.isEmpty { _ = words(book.name, StripRenderer.roundedFont(size: 58, weight: .semibold), CGRect(x: 200, y: 930, width: W - 310, height: 150)) }
        StripRenderer.drawLogo(ctx: c, centerX: mid, centerY: H - 128, height: 44, color: foil)
    }
}

/// The one album on this Mac: ~/Library/Application Support/Nook/Album.
final class AlbumStore: ObservableObject {
    static let shared = AlbumStore()

    @Published var book = AlbumBook() { didSet { cache = [:]; scheduleSave() } }
    /// 0 is the closed cover. After that, each step shows two pages.
    @Published private(set) var spread = 0
    @Published private(set) var left: DecorBoard?
    @Published private(set) var right: DecorBoard?
    @Published private(set) var active: DecorBoard?
    @Published private(set) var saveFailed = false

    let folder: URL
    private var cache: [Int: CGImage] = [:]
    private var pending: DispatchWorkItem?
    private var loading = false
    /// The saved file exists but couldn't be read, so never write over it.
    private var locked = false

    init(folder: URL = WallpaperLibrary.supportFolder.appendingPathComponent("Album", isDirectory: true)) {
        self.folder = folder
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let file = folder.appendingPathComponent("album.json")
        loading = true
        if let data = try? Data(contentsOf: file) {
            if let b = try? JSONDecoder().decode(AlbumBook.self, from: data) { book = b }
            else {
                // Keep the unreadable album safe and start a fresh one.
                let keep = folder.appendingPathComponent("album-unreadable-\(Int(Date().timeIntervalSince1970)).json")
                locked = (try? FileManager.default.moveItem(at: file, to: keep)) == nil
            }
        } else if FileManager.default.fileExists(atPath: file.path) { locked = true }
        loading = false
        show(0)
    }

    var lastSpread: Int { (book.pages.count + 1) / 2 }
    func pages(at s: Int) -> (Int, Int) { (s * 2 - 2, s * 2 - 1) }
    /// The page number being edited, or nil for the cover.
    var activePage: Int? {
        guard spread > 0 else { return nil }
        let (l, r) = pages(at: spread)
        return active === right ? r : l
    }

    func show(_ s: Int) {
        flush()
        spread = max(0, min(s, lastSpread))
        if spread == 0 {
            left = nil
            right = board(book.cover)
            active = right
        } else {
            let (l, r) = pages(at: spread)
            left = board(book.pages[l])
            right = r < book.pages.count ? board(book.pages[r]) : nil
            active = left
        }
    }

    private func board(_ p: AlbumPage) -> DecorBoard {
        let b = DecorBoard(size: AlbumArt.size)
        b.folder = folder
        b.items = p.items; b.strokes = p.strokes
        b.onChange = { [weak self, weak b] in
            guard let self, let b else { return }
            self.focus(b)
            self.scheduleSave()
        }
        return b
    }

    func focus(_ b: DecorBoard) {
        guard active !== b else { return }
        if let old = active { b.penOn = old.penOn; b.penColor = old.penColor; b.penWidth = old.penWidth; old.penOn = false; old.selected = nil }
        active = b
    }

    /// Copies what's on the open pages back into the book.
    private func flush() {
        guard !loading else { return }
        var b = book
        if spread == 0 {
            if let r = right { b.cover.items = r.items; b.cover.strokes = r.strokes }
        } else {
            let (l, r) = pages(at: spread)
            if let x = left, l < b.pages.count { b.pages[l].items = x.items; b.pages[l].strokes = x.strokes }
            if let x = right, r < b.pages.count { b.pages[r].items = x.items; b.pages[r].strokes = x.strokes }
        }
        let papers = cache
        loading = true; book = b; loading = false
        cache = papers          // the paper itself hasn't changed
    }

    private func scheduleSave() {
        guard !loading else { return }
        pending?.cancel()
        let w = DispatchWorkItem { [weak self] in self?.save() }
        pending = w
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.8, execute: w)
    }
    @discardableResult func save() -> Bool {
        pending?.cancel(); pending = nil
        guard !locked else { saveFailed = true; return false }
        flush()
        let ok = (try? JSONEncoder().encode(book).write(to: folder.appendingPathComponent("album.json"), options: .atomic)) != nil
        saveFailed = !ok
        return ok
    }

    // MARK: Pages

    private func keep(_ image: CGImage) -> String? {
        let name = UUID().uuidString + ".png"
        return BoothSaver.writePNG(image, to: folder.appendingPathComponent(name)) ? name : nil
    }

    /// "Add to album": the strip becomes a new page, with the date written underneath.
    func addPage(with image: CGImage) -> Bool {
        guard let file = keep(image) else { return false }
        let a = CGFloat(image.width) / CGFloat(image.height), h = min(1010, 760 / a)
        let f = DateFormatter(); f.dateStyle = .long
        var page = AlbumPage()
        page.items = [DecorItem(kind: .photo, value: file, x: 500, y: 590, size: h, rotation: book.pages.count.isMultiple(of: 2) ? -2 : 2),
                      DecorItem(kind: .text, value: f.string(from: Date()), x: 500, y: 1185, size: 64, font: 1, color: book.theme.dark ? 1 : 0)]
        flush()
        book.pages.append(page)
        show(lastSpread)
        focusLast()
        return save()
    }
    func addEmptyPage() {
        flush()
        book.pages.append(AlbumPage())
        show(lastSpread)
        focusLast()
        save()
    }
    private func focusLast() { if let r = right, book.pages.count.isMultiple(of: 2) { focus(r) } }

    func addPhotoFromMac() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.image]
        panel.prompt = "Add to page"
        guard panel.runModal() == .OK, let url = panel.url, let b = active,
              let src = CGImageSourceCreateWithURL(url as CFURL, nil),
              let img = CGImageSourceCreateThumbnailAtIndex(src, 0, [kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceCreateThumbnailWithTransform: true, kCGImageSourceThumbnailMaxPixelSize: 1600] as CFDictionary),
              let file = keep(img) else { return }
        let a = CGFloat(img.width) / CGFloat(img.height)
        let item = DecorItem(kind: .photo, value: file, x: 500, y: 600, size: min(560, 620 / a), rotation: .random(in: -4...4))
        b.items.append(item); b.selected = item.id
    }

    func deleteActivePage() {
        guard let n = activePage, n < book.pages.count else { return }
        flush()
        let gone = Set(book.pages[n].items.filter { $0.kind == .photo }.map(\.value))
        let here = spread
        left = nil; right = nil; active = nil
        book.pages.remove(at: n)
        show(min(here, lastSpread))
        guard save() else { return }
        let used = Set((book.pages + [book.cover]).flatMap(\.items).filter { $0.kind == .photo }.map(\.value))
        for f in gone.subtracting(used) { try? FileManager.default.removeItem(at: folder.appendingPathComponent(f)) }
    }

    // MARK: Pictures of pages

    /// The empty paper (or cover, for -1) that the stickers sit on.
    func paper(_ n: Int) -> CGImage {
        if let c = cache[n] { return c }
        let img = Paint.image(AlbumArt.size.width, AlbumArt.size.height, scale: 0.8) { n < 0 ? AlbumArt.cover(book, $0) : AlbumArt.paper(book, n, $0) }
        cache[n] = img
        return img
    }
    private func paint(_ n: Int, _ c: CGContext) {
        let p = n < 0 ? book.cover : book.pages[n]
        if n < 0 { AlbumArt.cover(book, c) } else { AlbumArt.paper(book, n, c) }
        c.saveGState(); c.clip(to: CGRect(origin: .zero, size: AlbumArt.size))
        DecorArt.draw(p.items, p.strokes, folder: folder, c)
        c.restoreGState()
    }
    func picture(_ n: Int, scale: CGFloat = 0.8) -> CGImage? {
        guard n < book.pages.count else { return nil }
        flush()
        return Paint.image(AlbumArt.size.width, AlbumArt.size.height, scale: scale) { paint(n, $0) }
    }

    /// The whole book as a PDF: the cover, then every page.
    func writePDF(to url: URL) -> Bool {
        flush()
        var box = CGRect(origin: .zero, size: AlbumArt.size)
        guard let c = CGContext(url as CFURL, mediaBox: &box, [kCGPDFContextTitle: book.title] as CFDictionary) else { return false }
        for n in -1..<book.pages.count {
            c.beginPDFPage(nil)
            c.translateBy(x: 0, y: AlbumArt.size.height); c.scaleBy(x: 1, y: -1)
            Paint.withText(c) { paint(n, c) }
            c.endPDFPage()
        }
        c.closePDF()
        return FileManager.default.fileExists(atPath: url.path)
    }
}

// MARK: - The album on the table

struct AlbumView: View {
    @ObservedObject var album: AlbumStore
    let close: () -> Void
    @State var tab = 0
    @State private var flip: Flip?
    @State private var angle: Double = 0
    @State private var note: String?
    @State private var saved: URL?
    @State private var askDelete = false

    struct Flip { let front, back: CGImage; let under: (CGImage?, CGImage?); let forward: Bool; let target: Int }

    static let table: CGImage = Paint.image(1400, 900) { c in
        c.saveGState(); c.scaleBy(x: 1400 / 960, y: 900 / 720)
        let p = BackdropPainter(c, seed: 11); p.planks(0xA8754C, count: 7, gap: 0x4A2E1B); p.c.glow(430, 300, 620, Paint.hex(0xFFD9A0, 0.35)); p.vignette(0.45)
        c.restoreGState()
        c.picture(DecorArt.sticker("☕️"), in: CGRect(x: 20, y: 20, width: 130, height: 130))
        for (x, y) in [(CGFloat(60), CGFloat(760)), (130, 820), (40, 850)] { BackdropPainter(c, seed: 3).rose(x, y, 34, 0xE8837A) }
    }

    var body: some View {
        HStack(spacing: 0) {
            VStack(spacing: 10) {
                HStack {
                    BoothButton(title: "Photo booth", symbol: "chevron.left", small: true) { close() }
                    Spacer()
                    if album.saveFailed { Text("Your last change isn't saved. Is the disk full?").font(BoothTheme.rounded(12, .bold)).foregroundColor(.white).padding(6).background(Capsule().fill(Color.red)) }
                }
                book
                pager
            }
            .padding(18)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Image(decorative: AlbumView.table, scale: 1).resizable().scaledToFill())
            .clipped()
            panel.frame(width: 292)
        }
    }

    // MARK: Book

    private var book: some View {
        GeometryReader { geo in
            let s = min(geo.size.width / 2080, geo.size.height / 1330)
            let w = AlbumArt.size.width * s, h = AlbumArt.size.height * s
            ZStack {
                if let f = flip {
                    HStack(spacing: 0) { still(f.under.0, w, h); still(f.under.1, w, h) }
                    FlipPage(angle: angle, front: f.front, back: f.back, width: w, height: h).offset(x: w / 2)
                } else if album.spread == 0 {
                    if let b = album.right { page(b, -1, w, h, s).background(edge(w, h)) }
                } else {
                    let (l, r) = album.pages(at: album.spread)
                    HStack(spacing: 0) {
                        if let b = album.left { page(b, l, w, h, s) }
                        if let b = album.right { page(b, r, w, h, s) } else {
                            Button { album.addEmptyPage() } label: {
                                ZStack {
                                    Image(decorative: album.paper(max(0, r)), scale: 1).resizable().opacity(0.55)
                                    VStack(spacing: 8) { Image(systemName: "plus.circle.fill").font(.system(size: 34)); Text("Add a page").font(BoothTheme.rounded(16, .bold)) }
                                        .foregroundColor(BoothTheme.pink).padding(18).background(RoundedRectangle(cornerRadius: 16).fill(Color.white.opacity(0.9)))
                                }.frame(width: w, height: h).background(Color.white)
                            }.buttonStyle(.plain)
                        }
                    }
                    .overlay(LinearGradient(colors: [.clear, .black.opacity(0.28), .clear], startPoint: .leading, endPoint: .trailing).frame(width: w * 0.14).allowsHitTesting(false))
                    .background(RoundedRectangle(cornerRadius: 8).fill(Color(cgColor: Paint.hex(AlbumArt.colors[album.book.color].hex))).padding(-9).shadow(color: .black.opacity(0.5), radius: 18, y: 12))
                }
            }
            // The closed book sits in the middle and slides over as it opens.
            .offset(x: flip.map { min($0.target, album.spread) == 0 ? -w / 2 * (1 - angle / 180) : 0 } ?? 0)
            .frame(width: geo.size.width, height: geo.size.height)
        }
    }
    private func edge(_ w: CGFloat, _ h: CGFloat) -> some View {
        ZStack {
            ForEach(1..<5) { i in RoundedRectangle(cornerRadius: 6).fill(i == 4 ? Color(cgColor: Paint.hex(AlbumArt.colors[album.book.color].hex)) : Color(white: 0.96 - Double(i % 2) * 0.1)).frame(width: w, height: h).offset(x: CGFloat(i) * 2, y: CGFloat(i) * 2) }
        }.shadow(color: .black.opacity(0.5), radius: 18, y: 12)
    }
    @ViewBuilder private func still(_ i: CGImage?, _ w: CGFloat, _ h: CGFloat) -> some View {
        if let i { Image(decorative: i, scale: 1).resizable().frame(width: w, height: h) } else { Color.clear.frame(width: w, height: h) }
    }
    private func page(_ b: DecorBoard, _ n: Int, _ w: CGFloat, _ h: CGFloat, _ s: CGFloat) -> some View {
        DecorCanvas(board: b, base: album.paper(n), scale: s)
            .id(ObjectIdentifier(b))
            .overlay(Rectangle().stroke(album.active === b && album.spread > 0 ? BoothTheme.pink : .clear, lineWidth: 2).allowsHitTesting(false))
            .simultaneousGesture(TapGesture().onEnded { album.focus(b) })
    }

    private func turn(_ d: Int) {
        let from = album.spread, to = from + d
        guard flip == nil, to >= 0, to <= album.lastSpread else { return }
        func pics(_ s: Int) -> (CGImage?, CGImage?) { if s == 0 { return (nil, album.picture(-1)) }; let (l, r) = album.pages(at: s); return (album.picture(l), album.picture(r) ?? album.paper(r)) }
        let a = pics(min(from, to)), b = pics(max(from, to))
        guard let front = a.1, let back = b.0 else { album.show(to); return }
        flip = Flip(front: front, back: back, under: (a.0, b.1), forward: d > 0, target: to)
        angle = d > 0 ? 0 : 180
        DispatchQueue.main.async { withAnimation(.easeInOut(duration: 0.65)) { angle = d > 0 ? 180 : 0 } }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.72) { album.show(to); flip = nil }
    }

    private var pager: some View {
        HStack(spacing: 14) {
            BoothButton(title: "Back", symbol: "arrow.left", small: true) { turn(-1) }.opacity(album.spread > 0 ? 1 : 0.35)
            Text(album.spread == 0 ? "Cover" : "Pages \(album.spread * 2 - 1)–\(min(album.spread * 2, album.book.pages.count)) of \(album.book.pages.count)")
                .font(BoothTheme.rounded(13, .bold)).foregroundColor(.white).frame(width: 150)
            BoothButton(title: album.spread == 0 ? "Open" : "Next", symbol: "arrow.right", small: true) { turn(1) }.opacity(album.spread < album.lastSpread ? 1 : 0.35)
        }
    }

    // MARK: Tools

    private var panel: some View {
        VStack(alignment: .leading, spacing: 12) {
            BoothTabs(titles: ["Decorate", "Book"], selected: tab) { tab = $0 }
            ScrollView {
                VStack(alignment: .leading, spacing: 14) { if tab == 0 { decorate } else { bookSettings } }.padding(.trailing, 4)
            }
            Divider()
            if let note { Text(note).font(BoothTheme.rounded(12, .medium)).foregroundColor(BoothTheme.ink).fixedSize(horizontal: false, vertical: true) }
            if saved != nil { Button("Show in Finder") { if let saved { NSWorkspace.shared.activateFileViewerSelecting([saved]) } }.buttonStyle(.link) }
            BoothButton(title: "Download album (PDF)", symbol: "arrow.down.circle.fill", primary: true, small: true) { download(pdf: true) }
            BoothButton(title: album.spread == 0 ? "Download the cover" : "Download this page", symbol: "photo", small: true) { download(pdf: false) }
        }
        .padding(16)
        .frame(maxHeight: .infinity, alignment: .top)
        .background(LinearGradient(colors: [BoothTheme.blush, BoothTheme.blushDeep], startPoint: .top, endPoint: .bottom))
    }

    @ViewBuilder private var decorate: some View {
        if let b = album.active { DecorTools(board: b, tab: b.penOn ? .draw : .stickers).id(ObjectIdentifier(b)) }
        Divider()
        HStack {
            BoothButton(title: "Add photo", symbol: "photo.badge.plus", small: true) { album.addPhotoFromMac() }
            BoothButton(title: "New page", symbol: "plus", small: true) { album.addEmptyPage() }
        }
        if let n = album.activePage {
            BoothButton(title: "Delete page \(n + 1)", symbol: "trash", small: true) { askDelete = true }
                .alert("Delete page \(n + 1)?", isPresented: $askDelete) {
                    Button("Delete", role: .destructive) { album.deleteActivePage() }
                    Button("Keep it", role: .cancel) {}
                } message: { Text("The page and its photos are removed from the album. This can't be undone.") }
        }
    }

    @ViewBuilder private var bookSettings: some View {
        label("TITLE")
        field("Our Little Moments", $album.book.title)
        label("NAME")
        field("Who is this album for?", $album.book.name)
        label("COLOUR")
        LazyVGrid(columns: Array(repeating: GridItem(.fixed(34), spacing: 12), count: 5), alignment: .leading, spacing: 11) {
            ForEach(0..<AlbumArt.colors.count, id: \.self) { i in
                Button { album.book.color = i } label: {
                    Circle().fill(Color(cgColor: Paint.hex(AlbumArt.colors[i].hex))).frame(width: 30, height: 30)
                        .overlay(Circle().stroke(album.book.color == i ? BoothTheme.pink : .white, lineWidth: 3).padding(-3)).contentShape(Circle())
                }.buttonStyle(.plain).help(AlbumArt.colors[i].name)
            }
        }
        label("THEME")
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 3), spacing: 8) {
            ForEach(AlbumTheme.allCases) { t in
                Button { album.book.theme = t } label: {
                    VStack(spacing: 4) {
                        Image(decorative: AlbumView.sample(t), scale: 1).resizable().aspectRatio(1 / 1.3, contentMode: .fit).clipShape(RoundedRectangle(cornerRadius: 7))
                            .overlay(RoundedRectangle(cornerRadius: 7).stroke(album.book.theme == t ? BoothTheme.pink : .white, lineWidth: 3))
                        Text(t.title).font(BoothTheme.rounded(11, .bold)).foregroundColor(BoothTheme.ink).lineLimit(1).minimumScaleFactor(0.8)
                    }.contentShape(Rectangle())
                }.buttonStyle(.plain)
            }
        }
    }
    private static var samples: [AlbumTheme: CGImage] = [:]
    static func sample(_ t: AlbumTheme) -> CGImage {
        if let s = samples[t] { return s }
        let img = Paint.image(1000, 1300, scale: 0.16) { t.paper($0, 1) }
        samples[t] = img
        return img
    }
    private func label(_ s: String) -> some View { Text(s).font(BoothTheme.rounded(11, .heavy)).kerning(1.2).foregroundColor(BoothTheme.ink.opacity(0.7)) }
    private func field(_ hint: String, _ text: Binding<String>) -> some View {
        TextField(hint, text: text).textFieldStyle(.plain).font(BoothTheme.rounded(14, .medium)).foregroundColor(BoothTheme.ink).padding(9).background(RoundedRectangle(cornerRadius: 9).fill(Color.white))
    }

    private func download(pdf: Bool) {
        let url = BoothSaver.nextURL(ext: pdf ? "pdf" : "png", name: "Nook Album")
        let ok = pdf ? album.writePDF(to: url) : (album.picture(album.activePage ?? -1, scale: 1.6).map { BoothSaver.writePNG($0, to: url) } ?? false)
        saved = ok ? url : nil
        note = ok ? "Saved in your Downloads folder." : "Couldn't save to Downloads. Allow Nook under System Settings → Privacy & Security → Files and Folders."
        if ok { Analytics.shared.send("Album.saved", ["kind": pdf ? "album" : "page"]) }
    }
}

/// A page turning over around the spine.
struct FlipPage: View, Animatable {
    var angle: Double
    let front, back: CGImage
    let width, height: CGFloat
    var animatableData: Double { get { angle } set { angle = newValue } }
    var body: some View {
        Image(decorative: angle < 90 ? front : back, scale: 1).resizable()
            .scaleEffect(x: angle < 90 ? 1 : -1)
            .overlay(Color.black.opacity(0.25 * sin(angle * .pi / 180)))
            .frame(width: width, height: height)
            .rotation3DEffect(.degrees(-angle), axis: (x: 0, y: 1, z: 0), anchor: .leading, perspective: 0.35)
    }
}
