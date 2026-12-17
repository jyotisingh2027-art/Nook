import AppKit

/// A picture gallery of every decoration and its varieties, shown right inside the Decorations
/// menu, so hovering over "Decorations" shows them all at once in one scroll. Clicking a picture
/// puts that decoration on the desktop.
///
/// Built with plain AppKit drawing (not SwiftUI) because clicks inside menus are most reliable that way.
final class DecorationMenuGallery: NSView {

    /// Called with the decoration and its starting options when a picture is clicked.
    var onPick: ((DecorationKind, [String: String]) -> Void)?

    private let scroll = NSScrollView()
    private let content = GalleryContent()
    static let width: CGFloat = 470

    init(maxHeight: CGFloat) {
        super.init(frame: .zero)
        content.layoutTiles(width: Self.width - 16)
        content.onPick = { [weak self] kind, options in self?.pick(kind, options) }
        let height = min(content.frame.height, maxHeight)
        frame = NSRect(x: 0, y: 0, width: Self.width, height: height)

        scroll.frame = bounds
        scroll.autoresizingMask = [.width, .height]
        scroll.drawsBackground = false
        scroll.hasVerticalScroller = content.frame.height > height
        scroll.autohidesScrollers = true
        scroll.documentView = content
        addSubview(scroll)
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    private func pick(_ kind: DecorationKind, _ options: [String: String]) {
        // Close the whole menu, then add the decoration.
        var menu = enclosingMenuItem?.menu
        while let parent = menu?.supermenu { menu = parent }
        menu?.cancelTracking()
        let handler = onPick
        DispatchQueue.main.async { handler?(kind, options) }
    }
}

/// The scrolling sheet of headings and picture tiles inside the gallery.
private final class GalleryContent: NSView {

    private struct Tile {
        let rect: NSRect
        let kind: DecorationKind
        let options: [String: String]
        let label: String
        let locked: Bool
    }

    private enum Line {
        case heading(String, NSRect)
        case kindTitle(String, NSRect)
    }

    var onPick: ((DecorationKind, [String: String]) -> Void)?

    private var tiles: [Tile] = []
    private var lines: [Line] = []
    private var hovered: Int?

    private static let tileSize = NSSize(width: 70, height: 84)
    private static let gap: CGFloat = 6

    override var isFlipped: Bool { true }

    func layoutTiles(width: CGFloat) {
        tiles.removeAll()
        lines.removeAll()
        let store = DecorationStore.shared
        let columns = max(1, Int((width - 16 + Self.gap) / (Self.tileSize.width + Self.gap)))
        var y: CGFloat = 8

        for group in DecorationKind.Group.allCases {
            lines.append(.heading(group.rawValue, NSRect(x: 14, y: y, width: width - 28, height: 22)))
            y += 26
            for kind in DecorationKind.allCases where kind.group == group {
                lines.append(.kindTitle(kind.title, NSRect(x: 16, y: y, width: width - 32, height: 16)))
                y += 18
                let locked = !store.isUnlocked(kind)
                let variants = locked ? [[:]] : kind.baseVariants
                for (i, options) in variants.enumerated() {
                    let col = i % columns, row = i / columns
                    let rect = NSRect(x: 12 + CGFloat(col) * (Self.tileSize.width + Self.gap),
                                      y: y + CGFloat(row) * (Self.tileSize.height + Self.gap),
                                      width: Self.tileSize.width, height: Self.tileSize.height)
                    let label = locked ? "Locked" : (kind.baseOptions.isEmpty ? kind.title : kind.variantName(options))
                    tiles.append(Tile(rect: rect, kind: kind, options: options, label: label, locked: locked))
                }
                let rows = (variants.count + columns - 1) / columns
                y += CGFloat(rows) * (Self.tileSize.height + Self.gap) + 4
            }
            if group == .extras {
                lines.append(.kindTitle("Catch gifts in Catch the Gift to unlock the locked ones.", NSRect(x: 16, y: y, width: width - 32, height: 16)))
                y += 20
            }
            y += 6
        }
        frame = NSRect(x: 0, y: 0, width: width, height: y + 4)
        needsDisplay = true
    }

    // MARK: Drawing

    override func draw(_ dirtyRect: NSRect) {
        let headingAttrs: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: 12, weight: .bold),
            .foregroundColor: NSColor.secondaryLabelColor
        ]
        let titleAttrs: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: 12, weight: .semibold),
            .foregroundColor: NSColor.labelColor
        ]
        for line in lines {
            switch line {
            case .heading(let text, let r):
                guard r.intersects(dirtyRect) else { continue }
                (text.uppercased() as NSString).draw(in: r, withAttributes: headingAttrs)
            case .kindTitle(let text, let r):
                guard r.intersects(dirtyRect) else { continue }
                (text as NSString).draw(in: r, withAttributes: titleAttrs)
            }
        }

        let para = NSMutableParagraphStyle()
        para.alignment = .center
        para.lineBreakMode = .byTruncatingTail
        let labelAttrs: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: 9.5),
            .foregroundColor: NSColor.secondaryLabelColor,
            .paragraphStyle: para
        ]

        for (i, t) in tiles.enumerated() where t.rect.intersects(dirtyRect) {
            let bg = NSBezierPath(roundedRect: t.rect, xRadius: 9, yRadius: 9)
            (i == hovered && !t.locked ? NSColor.controlAccentColor.withAlphaComponent(0.22)
                                       : NSColor.labelColor.withAlphaComponent(0.05)).setFill()
            bg.fill()

            let picArea = NSRect(x: t.rect.minX + 5, y: t.rect.minY + 5, width: t.rect.width - 10, height: t.rect.height - 24)
            let img = DecorationThumbnails.image(kind: t.kind, options: t.options)
            let k = min(picArea.width / max(1, img.size.width), picArea.height / max(1, img.size.height))
            let size = NSSize(width: img.size.width * k, height: img.size.height * k)
            let r = NSRect(x: picArea.midX - size.width / 2, y: picArea.midY - size.height / 2, width: size.width, height: size.height)
            img.draw(in: r, from: .zero, operation: .sourceOver, fraction: t.locked ? 0.18 : 1, respectFlipped: true, hints: nil)
            if t.locked, let lock = NSImage(systemSymbolName: "lock.fill", accessibilityDescription: "Locked") {
                let lr = NSRect(x: picArea.midX - 9, y: picArea.midY - 10, width: 18, height: 20)
                lock.draw(in: lr, from: .zero, operation: .sourceOver, fraction: 0.7, respectFlipped: true, hints: nil)
            }
            (t.label as NSString).draw(in: NSRect(x: t.rect.minX + 3, y: t.rect.maxY - 17, width: t.rect.width - 6, height: 14),
                                       withAttributes: labelAttrs)
        }
    }

    // MARK: Hover and clicks

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        trackingAreas.forEach { removeTrackingArea($0) }
        addTrackingArea(NSTrackingArea(rect: .zero, options: [.mouseMoved, .mouseEnteredAndExited, .activeAlways, .inVisibleRect],
                                       owner: self, userInfo: nil))
    }

    private func tileIndex(at event: NSEvent) -> Int? {
        let p = convert(event.locationInWindow, from: nil)
        return tiles.firstIndex { $0.rect.contains(p) }
    }

    private func setHovered(_ i: Int?) {
        guard i != hovered else { return }
        if let old = hovered { setNeedsDisplay(tiles[old].rect.insetBy(dx: -2, dy: -2)) }
        hovered = i
        if let new = i { setNeedsDisplay(tiles[new].rect.insetBy(dx: -2, dy: -2)) }
        let t = i.map { tiles[$0] }
        toolTip = t.map { $0.locked ? "\($0.kind.title): catch gifts to unlock" : "Add \($0.kind.title) (\($0.label))" }
    }

    override func mouseMoved(with event: NSEvent) { setHovered(tileIndex(at: event)) }
    override func mouseExited(with event: NSEvent) { setHovered(nil) }
    override func mouseDown(with event: NSEvent) { setHovered(tileIndex(at: event)) }

    override func mouseUp(with event: NSEvent) {
        guard let i = tileIndex(at: event), !tiles[i].locked else { return }
        onPick?(tiles[i].kind, tiles[i].options)
    }
}
