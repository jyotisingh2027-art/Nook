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

    static func render(layout: BoothLayout, photos: [CGImage], frame: FrameColor, date: Date?,
                       stickers: [BoothSticker], strokes: [BoothStroke]) -> CGImage? {
        let s = spec(for: layout)
        let size = size(for: s)
        return draw(size: size) { ctx in
            ctx.setFillColor(frame.cgColor)
            ctx.fill(CGRect(origin: .zero, size: size))
            for i in 0..<(s.cols * s.rows) {
                let r = cellRect(i, s)
                if i < photos.count {
                    drawImage(photos[i], in: r, ctx: ctx)
                } else {
                    // An empty slot waiting for a photo.
                    ctx.setFillColor(frame.isDark ? CGColor(gray: 1, alpha: 0.10) : CGColor(gray: 0, alpha: 0.07))
                    ctx.fill(r)
                }
            }
            let footerTop = size.height - s.footer
            drawFooter(ctx: ctx, frame: frame, date: date, rect: CGRect(x: 0, y: footerTop, width: size.width, height: s.footer))
            drawStrokes(strokes, ctx: ctx)
            drawStickers(stickers)
        }
    }

    /// One frame of the moving GIF: a single photo in a small frame.
    static func gifFrame(photo: CGImage, frame: FrameColor, date: Date?) -> CGImage? {
        let cell = CGSize(width: 480, height: 360)
        let m: CGFloat = 22, footer: CGFloat = 78
        let size = CGSize(width: cell.width + m * 2, height: cell.height + m + footer)
        return draw(size: size) { ctx in
            ctx.setFillColor(frame.cgColor)
            ctx.fill(CGRect(origin: .zero, size: size))
            drawImage(photo, in: CGRect(x: m, y: m, width: cell.width, height: cell.height), ctx: ctx)
            drawFooter(ctx: ctx, frame: frame, date: date,
                       rect: CGRect(x: 0, y: size.height - footer, width: size.width, height: footer))
        }
    }

    // MARK: Pieces

    private static func draw(size: CGSize, _ body: (CGContext) -> Void) -> CGImage? {
        guard let ctx = CGContext(data: nil, width: Int(size.width), height: Int(size.height),
                                  bitsPerComponent: 8, bytesPerRow: 0,
                                  space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        // Flip so (0, 0) is the top-left corner.
        ctx.translateBy(x: 0, y: size.height)
        ctx.scaleBy(x: 1, y: -1)
        let ns = NSGraphicsContext(cgContext: ctx, flipped: true)
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = ns
        ctx.interpolationQuality = .high
        body(ctx)
        NSGraphicsContext.restoreGraphicsState()
        return ctx.makeImage()
    }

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

    private static func drawStrokes(_ strokes: [BoothStroke], ctx: CGContext) {
        ctx.saveGState()
        ctx.setLineCap(.round)
        ctx.setLineJoin(.round)
        for s in strokes {
            guard let first = s.points.first else { continue }
            ctx.setStrokeColor(s.color)
            ctx.setLineWidth(s.width)
            ctx.beginPath()
            ctx.move(to: first)
            if s.points.count == 1 {
                ctx.addLine(to: CGPoint(x: first.x + 0.1, y: first.y))
            } else {
                for p in s.points.dropFirst() { ctx.addLine(to: p) }
            }
            ctx.strokePath()
        }
        ctx.restoreGState()
    }

    private static func drawStickers(_ stickers: [BoothSticker]) {
        guard let ctx = NSGraphicsContext.current?.cgContext else { return }
        for s in stickers {
            let str = NSAttributedString(string: s.emoji, attributes: [.font: NSFont.systemFont(ofSize: s.size)])
            let sz = str.size()
            ctx.saveGState()
            ctx.translateBy(x: s.x, y: s.y)
            ctx.rotate(by: CGFloat(s.rotation) * .pi / 180)
            str.draw(at: CGPoint(x: -sz.width / 2, y: -sz.height / 2))
            ctx.restoreGState()
        }
    }
}

/// Saves photos and GIFs into the Downloads folder.
enum BoothSaver {
    static func nextURL(ext: String) -> URL {
        let downloads = FileManager.default.urls(for: .downloadsDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSHomeDirectory()).appendingPathComponent("Downloads")
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd 'at' HH.mm.ss"
        let base = "Nook Photo Booth \(f.string(from: Date()))"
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

    static func writeGIF(_ frames: [CGImage], to url: URL) -> Bool {
        guard let dest = CGImageDestinationCreateWithURL(url as CFURL, UTType.gif.identifier as CFString, frames.count, nil)
        else { return false }
        let fileProps = [kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFLoopCount: 0]] as CFDictionary
        CGImageDestinationSetProperties(dest, fileProps)
        let frameProps = [kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFDelayTime: 0.6]] as CFDictionary
        for f in frames { CGImageDestinationAddImage(dest, f, frameProps) }
        return CGImageDestinationFinalize(dest)
    }
}
