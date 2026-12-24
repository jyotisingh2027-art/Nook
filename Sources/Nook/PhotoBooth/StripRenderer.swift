import AppKit
import ImageIO
import UniformTypeIdentifiers

/// Draws the finished photo strip: frame, photos, stickers, doodles, the Nook logo and the date.
/// Everything is laid out with the top-left corner as (0, 0), the same as on screen.
enum StripRenderer {
    struct Spec {
        let cols: Int, rows: Int
        let cell: CGSize
        let margin: CGFloat, gap: CGFloat, footer: CGFloat
    }

    static func spec(for layout: BoothLayout) -> Spec {
        switch layout {
        case .single:
            return Spec(cols: 1, rows: 1, cell: CGSize(width: 960, height: 720), margin: 48, gap: 0, footer: 170)
        default:
            return Spec(cols: layout.columns, rows: layout.rows, cell: CGSize(width: 600, height: 450),
                        margin: 36, gap: 20, footer: 150)
        }
    }

    static func size(for s: Spec) -> CGSize {
        CGSize(width: s.margin * 2 + CGFloat(s.cols) * s.cell.width + CGFloat(s.cols - 1) * s.gap,
               height: s.margin + CGFloat(s.rows) * s.cell.height + CGFloat(s.rows - 1) * s.gap + s.footer)
    }

    static func cellRect(_ i: Int, _ s: Spec) -> CGRect {
        let col = i % s.cols, row = i / s.cols
        return CGRect(x: s.margin + CGFloat(col) * (s.cell.width + s.gap),
                      y: s.margin + CGFloat(row) * (s.cell.height + s.gap),
                      width: s.cell.width, height: s.cell.height)
    }

    static func render(layout: BoothLayout, photos: [CGImage], style: FrameStyle, frame: FrameColor, date: Date?,
                       decor: DecorBoard? = nil) -> CGImage? {
        let s = spec(for: layout)
        let size = size(for: s)
        return Paint.image(size.width, size.height) { ctx in
            ctx.box(CGRect(origin: .zero, size: size), frame.cgColor)
            style.pattern(ctx, size, frame)
            for i in 0..<(s.cols * s.rows) {
                let r = cellRect(i, s)
                ctx.saveGState()
                if style.corner > 0 { ctx.addPath(CGPath(roundedRect: r, cornerWidth: style.corner, cornerHeight: style.corner, transform: nil)); ctx.clip() }
                if i < photos.count {
                    drawImage(photos[i], in: r, ctx: ctx)
                } else {
                    // An empty slot waiting for a photo.
                    ctx.box(r, frame.isDark ? Paint.hex(0xFFFFFF, 0.12) : Paint.hex(0x4B1528, 0.09))
                }
                ctx.restoreGState()
            }
            style.trim(ctx, size, s, frame)
            drawFooter(ctx: ctx, frame: frame, date: date, rect: CGRect(x: 0, y: size.height - s.footer, width: size.width, height: s.footer))
            decor?.draw(ctx)
        }
    }

    /// One frame of the moving GIF: a single photo in a small frame.
    static func gifFrame(photo: CGImage, style: FrameStyle, frame: FrameColor, date: Date?) -> CGImage? {
        let cell = CGSize(width: 480, height: 360), m: CGFloat = 22, footer: CGFloat = 78
        let size = CGSize(width: cell.width + m * 2, height: cell.height + m + footer)
        return Paint.image(size.width, size.height) { ctx in
            ctx.box(CGRect(origin: .zero, size: size), frame.cgColor)
            style.pattern(ctx, size, frame)
            drawImage(photo, in: CGRect(x: m, y: m, width: cell.width, height: cell.height), ctx: ctx)
            drawFooter(ctx: ctx, frame: frame, date: date, rect: CGRect(x: 0, y: size.height - footer, width: size.width, height: footer))
        }
    }

    // MARK: Pieces

    /// Draws a picture filling the rectangle (cropping the edges if the shape differs).
    private static func drawImage(_ image: CGImage, in r: CGRect, ctx: CGContext) {
        let iw = CGFloat(image.width), ih = CGFloat(image.height)
        let scale = max(r.width / iw, r.height / ih)
        let w = iw * scale, h = ih * scale
        let target = CGRect(x: r.midX - w / 2, y: r.midY - h / 2, width: w, height: h)
        ctx.saveGState()
        ctx.clip(to: r)
        ctx.translateBy(x: target.minX, y: target.maxY)
        ctx.scaleBy(x: 1, y: -1)
        ctx.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
        ctx.restoreGState()
    }

    private static func drawFooter(ctx: CGContext, frame: FrameColor, date: Date?, rect: CGRect) {
        let ink = frame.inkColor
        let logoHeight = min(56, rect.height * 0.4)
        let logoCenterY = date == nil ? rect.midY - 6 : rect.minY + rect.height * 0.40
        drawLogo(ctx: ctx, centerX: rect.midX, centerY: logoCenterY, height: logoHeight, color: ink)
        if let date {
            let f = DateFormatter()
            f.dateFormat = "yyyy.MM.dd"
            let text = f.string(from: date)
            let font = roundedFont(size: logoHeight * 0.36, weight: .semibold)
            let attrs: [NSAttributedString.Key: Any] = [
                .font: font, .foregroundColor: NSColor(cgColor: ink)?.withAlphaComponent(0.75) ?? .black,
                .kern: logoHeight * 0.06]
            let str = NSAttributedString(string: text, attributes: attrs)
            let sz = str.size()
            str.draw(at: CGPoint(x: rect.midX - sz.width / 2, y: logoCenterY + logoHeight * 0.62))
        }
    }

    static func roundedFont(size: CGFloat, weight: NSFont.Weight) -> NSFont {
        let base = NSFont.systemFont(ofSize: size, weight: weight)
        if let d = base.fontDescriptor.withDesign(.rounded), let f = NSFont(descriptor: d, size: size) { return f }
        return base
    }

    /// "N OO K", where the two O's are the Nook eyes.
    static func drawLogo(ctx: CGContext, centerX: CGFloat, centerY: CGFloat, height: CGFloat, color: CGColor) {
        let font = roundedFont(size: height, weight: .black)
        let attrs: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: NSColor(cgColor: color) ?? .black]
        let n = NSAttributedString(string: "N", attributes: attrs)
        let k = NSAttributedString(string: "K", attributes: attrs)
        let eye = height * 0.74
        let gap = height * 0.07
        let total = n.size().width + gap + eye * 2 + gap * 0.8 + gap + k.size().width
        var x = centerX - total / 2
        let textTop = centerY - n.size().height / 2
        n.draw(at: CGPoint(x: x, y: textTop))
        x += n.size().width + gap
        for _ in 0..<2 {
            drawEye(ctx: ctx, center: CGPoint(x: x + eye / 2, y: centerY + height * 0.04), diameter: eye, color: color)
            x += eye + gap * 0.8
        }
        x += gap * 0.2
        k.draw(at: CGPoint(x: x, y: textTop))
    }

    /// One Nook eye: a thick ring, heavier at the bottom-left, with a little shine.
    static func drawEye(ctx: CGContext, center c: CGPoint, diameter d: CGFloat, color: CGColor) {
        let path = CGMutablePath()
        path.addEllipse(in: CGRect(x: c.x - d / 2, y: c.y - d / 2, width: d, height: d))
        let hole = d * 0.6
        // Top-left origin: up is smaller y, so the hole sits up and to the right.
        path.addEllipse(in: CGRect(x: c.x - hole / 2 + d * 0.05, y: c.y - hole / 2 - d * 0.05, width: hole, height: hole))
        ctx.saveGState()
        ctx.addPath(path)
        ctx.setFillColor(color)
        ctx.fillPath(using: .evenOdd)
        let dot = d * 0.2
        ctx.fillEllipse(in: CGRect(x: c.x + d * 0.08, y: c.y - d * 0.2, width: dot, height: dot))
        ctx.restoreGState()
    }
}

/// The pattern printed on the strip's frame.
enum FrameStyle: String, CaseIterable, Identifiable {
    case plain, film, gingham, hearts, stars, bows, confetti, snowy
    var id: String { rawValue }
    var title: String {
        switch self {
        case .plain: return "Plain"
        case .film: return "Rounded"
        case .gingham: return "Gingham"
        case .hearts: return "Hearts"
        case .stars: return "Stars"
        case .bows: return "Ribbon bows"
        case .confetti: return "Confetti"
        case .snowy: return "Snowy"
        }
    }
    var corner: CGFloat {
        switch self {
        case .plain, .gingham: return 0
        case .film: return 46
        default: return 20
        }
    }

    /// Drawn under the photos.
    func pattern(_ c: CGContext, _ size: CGSize, _ f: FrameColor) {
        var g = PaintRandom(42)
        let tone = f.isDark ? Paint.shade(f.cgColor, 0.3) : Paint.shade(f.cgColor, f.id == "white" || f.id == "cream" ? -0.13 : -0.17)
        let area = size.width * size.height
        func spot() -> CGPoint { CGPoint(x: .random(in: 0...size.width, using: &g), y: .random(in: 0...size.height, using: &g)) }
        switch self {
        case .plain, .film, .bows: break
        case .gingham:
            c.saveGState(); c.setAlpha(0.45)
            for x in stride(from: CGFloat(0), to: size.width, by: 36) { c.box(CGRect(x: x, y: 0, width: 18, height: size.height), tone) }
            for y in stride(from: CGFloat(0), to: size.height, by: 36) { c.box(CGRect(x: 0, y: y, width: size.width, height: 18), tone) }
            c.restoreGState()
        case .hearts: for _ in 0..<Int(area / 3600) { let p = spot(); c.heart(p.x, p.y, .random(in: 15...28, using: &g), tone) }
        case .stars: for _ in 0..<Int(area / 3600) { let p = spot(); c.star(p.x, p.y, .random(in: 8...17, using: &g), tone, turn: .random(in: 0...1, using: &g)) }
        case .confetti:
            let colors: [UInt32] = [0xFF6F9F, 0xFFD23F, 0x6CC5F0, 0x9A7BE0, 0x6CCB8E]
            for i in 0..<Int(area / 2200) {
                let p = spot(); c.saveGState(); c.translateBy(x: p.x, y: p.y); c.rotate(by: .random(in: 0...3, using: &g))
                c.box(CGRect(x: -9, y: -3.5, width: 18, height: 7), Paint.hex(colors[i % 5]), radius: 3); c.restoreGState()
            }
        case .snowy: for _ in 0..<Int(area / 1500) { let p = spot(); c.circle(p.x, p.y, .random(in: 2...8, using: &g), f.isDark ? Paint.hex(0xFFFFFF, 0.8) : (f.id == "white" ? Paint.hex(0xCFE2F4) : Paint.hex(0xFFFFFF, 0.95))) }
        }
    }

    /// Drawn over the photos.
    func trim(_ c: CGContext, _ size: CGSize, _ s: StripRenderer.Spec, _ f: FrameColor) {
        if self == .bows {
            let col = Paint.hex(f.id == "pink" ? 0xE8437F : 0xFF7FA8)
            c.bow(size.width - s.margin - 6, s.margin + 2, 128, col); c.bow(s.margin + 4, size.height - s.footer - 26, 100, col)
        }
        if self == .snowy {
            // A little snow lying along the top of every photo.
            var g = PaintRandom(9)
            for i in 0..<(s.cols * s.rows) {
                let r = StripRenderer.cellRect(i, s)
                for x in stride(from: r.minX + 8, through: r.maxX - 8, by: 24) { c.circle(x, r.minY + 1, .random(in: 11...20, using: &g), Paint.hex(0xFFFFFF)) }
            }
        }
        if self == .film {
            for i in 0..<(s.cols * s.rows) { let r = StripRenderer.cellRect(i, s); c.star(r.maxX - 18, r.maxY - 14, 23, Paint.hex(0xFFD23F), turn: 0.2); c.heart(r.minX + 18, r.minY + 14, 32, Paint.hex(0xFF5C9A)) }
        }
    }
}

/// Saves photos and GIFs into the Downloads folder.
enum BoothSaver {
    static func nextURL(ext: String, name: String = "Nook Photo Booth") -> URL {
        let downloads = FileManager.default.urls(for: .downloadsDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSHomeDirectory()).appendingPathComponent("Downloads")
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd 'at' HH.mm.ss"
        let base = "\(name) \(f.string(from: Date()))"
        var url = downloads.appendingPathComponent("\(base).\(ext)")
        var n = 2
        while FileManager.default.fileExists(atPath: url.path) {
            url = downloads.appendingPathComponent("\(base) (\(n)).\(ext)")
            n += 1
        }
        return url
    }

    static func writePNG(_ image: CGImage, to url: URL) -> Bool {
        guard let dest = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil)
        else { return false }
        CGImageDestinationAddImage(dest, image, nil)
        return CGImageDestinationFinalize(dest)
    }

    static func writeGIF(_ frames: [CGImage], delay: Double, to url: URL) -> Bool {
        guard let dest = CGImageDestinationCreateWithURL(url as CFURL, UTType.gif.identifier as CFString, frames.count, nil)
        else { return false }
        let fileProps = [kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFLoopCount: 0]] as CFDictionary
        CGImageDestinationSetProperties(dest, fileProps)
        let frameProps = [kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFDelayTime: delay]] as CFDictionary
        for f in frames { CGImageDestinationAddImage(dest, f, frameProps) }
        return CGImageDestinationFinalize(dest)
    }
}
