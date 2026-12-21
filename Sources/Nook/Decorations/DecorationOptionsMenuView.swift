import AppKit

/// The side panel that opens when you hover over a decoration in the Decorations menu:
/// a preview, every choice for it as little pictures (colours, hats, scarves, toppers, bulbs,
/// droop…), and an Add to Desktop button. Everything happens inside the menu; no window opens.
///
/// Built with plain AppKit drawing (not SwiftUI) because clicks inside menus are most reliable that way.
final class DecorationOptionsMenuView: NSView {

    /// Called with the finished decoration when Add to Desktop is clicked.
    var onAdd: ((PlacedDecoration) -> Void)?

    static let width: CGFloat = 470
    private let scroll = NSScrollView()
    private let content: OptionsContent

    init(kind: DecorationKind, maxHeight: CGFloat) {
        content = OptionsContent(kind: kind, width: Self.width - 16)
        super.init(frame: .zero)
        content.onAdd = { [weak self] d in
            var menu = self?.enclosingMenuItem?.menu
            while let parent = menu?.supermenu { menu = parent }
            menu?.cancelTracking()
            let add = self?.onAdd
            DispatchQueue.main.async { add?(d) }
        }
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
}

private final class OptionsContent: NSView {

    /// One choice: its label, how it changes the decoration, whether it's the current one, and its picture.
    private typealias Choice = (label: String, apply: (inout PlacedDecoration) -> Void,
                                isChosen: (PlacedDecoration) -> Bool, picture: (PlacedDecoration) -> NSImage)

    private struct Tile {
        let rect: NSRect
        let label: String
        let apply: (inout PlacedDecoration) -> Void
        let isChosen: (PlacedDecoration) -> Bool
        let picture: (PlacedDecoration) -> NSImage
    }

    var onAdd: ((PlacedDecoration) -> Void)?

    private let kind: DecorationKind
    private var draft: PlacedDecoration
    private var tiles: [Tile] = []
    private var headings: [(String, NSRect)] = []
    private var previewRect = NSRect.zero
    private var addButton = NSRect.zero
    private var hovered: Int?
    private var addHovered = false

    private static let tileSize = NSSize(width: 70, height: 84)
    private static let gap: CGFloat = 6

    override var isFlipped: Bool { true }

    init(kind: DecorationKind, width: CGFloat) {
        self.kind = kind
        draft = PlacedDecoration(kind: kind, x: 0, y: 0)
        super.init(frame: .zero)
        layoutTiles(width: width)
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    private func layoutTiles(width: CGFloat) {
        let columns = max(1, Int((width - 16 + Self.gap) / (Self.tileSize.width + Self.gap)))
        var y: CGFloat = 10
        previewRect = NSRect(x: 12, y: y, width: width - 24, height: 120)
        y += 130

        func addRow(_ title: String, _ items: [Choice]) {
            headings.append((title, NSRect(x: 16, y: y, width: width - 32, height: 16)))
            y += 20
            for (i, item) in items.enumerated() {
                let col = i % columns, row = i / columns
                let rect = NSRect(x: 12 + CGFloat(col) * (Self.tileSize.width + Self.gap),
                                  y: y + CGFloat(row) * (Self.tileSize.height + Self.gap),
                                  width: Self.tileSize.width, height: Self.tileSize.height)
                tiles.append(Tile(rect: rect, label: item.label, apply: item.apply, isChosen: item.isChosen, picture: item.picture))
            }
            y += CGFloat((items.count + columns - 1) / columns) * (Self.tileSize.height + Self.gap) + 6
        }

        let k = kind
        for opt in kind.options {
            var items: [Choice] = []
            for choice in opt.choices {
                let key = opt.key, value = choice.value
                let apply: (inout PlacedDecoration) -> Void = { d in d.options[key] = value }
                let isChosen: (PlacedDecoration) -> Bool = { d in d.option(key) == value }
                let picture: (PlacedDecoration) -> NSImage = { d in
                     var options = d.options
                     options[key] = value
                     // Colour choices are shown on the part they change.
                     let focusKey = opt.key == "topperColor" ? "topper" : opt.key == "hatColor" ? "hat" : opt.key
                     if opt.key == "topperColor", d.option("topper") == "none" { options["topper"] = "star" }
                     if opt.key == "hatColor", d.option("hat") == "none" { options["hat"] = "beanie" }
                     return DecorationThumbnails.image(kind: k, options: options, sag: d.sag,
                                                       focus: DecorationThumbnails.focus(kind: k, option: focusKey))
                }
                items.append((choice.label, apply, isChosen, picture))
            }
            addRow(opt.title, items)
        }
        if kind == .lights {
            let droops: [(String, Double)] = [("Tight", 0.08), ("Gentle", 0.3), ("Deep", 0.6)]
            var items: [Choice] = []
            for (name, sag) in droops {
                let apply: (inout PlacedDecoration) -> Void = { d in d.sag = sag; d.bends = nil }
                let isChosen: (PlacedDecoration) -> Bool = { d in abs(d.sag - sag) < 0.12 }
                let picture: (PlacedDecoration) -> NSImage = { d in DecorationThumbnails.image(kind: .lights, options: d.options, sag: sag) }
                items.append((name, apply, isChosen, picture))
            }
            addRow("Droop", items)
        }

        y += 4
        addButton = NSRect(x: 12, y: y, width: width - 24, height: 36)
        y += 36 + 12
        frame = NSRect(x: 0, y: 0, width: width, height: y)
    }

    // MARK: Drawing

    override func draw(_ dirtyRect: NSRect) {
        // The preview of what you're about to add.
        if previewRect.intersects(dirtyRect) {
            NSColor(red: 0.16, green: 0.2, blue: 0.36, alpha: 1).setFill()
            NSBezierPath(roundedRect: previewRect, xRadius: 12, yRadius: 12).fill()
            let img = DecorationThumbnails.image(kind: kind, options: draft.options, sag: draft.sag)
            draw(img, in: previewRect.insetBy(dx: 12, dy: 10), faded: false)
            let titleAttrs: [NSAttributedString.Key: Any] = [.font: NSFont.systemFont(ofSize: 13, weight: .bold),
                                                             .foregroundColor: NSColor.white]
            (kind.title as NSString).draw(at: NSPoint(x: previewRect.minX + 12, y: previewRect.minY + 8), withAttributes: titleAttrs)
        }

        let headAttrs: [NSAttributedString.Key: Any] = [.font: NSFont.systemFont(ofSize: 12, weight: .semibold),
                                                        .foregroundColor: NSColor.labelColor]
        for (text, r) in headings where r.intersects(dirtyRect) {
            (text as NSString).draw(in: r, withAttributes: headAttrs)
        }

        let para = NSMutableParagraphStyle()
        para.alignment = .center
        para.lineBreakMode = .byTruncatingTail
        for (i, t) in tiles.enumerated() where t.rect.intersects(dirtyRect) {
            let chosen = t.isChosen(draft)
            let bg = NSBezierPath(roundedRect: t.rect, xRadius: 9, yRadius: 9)
            (chosen ? NSColor.controlAccentColor.withAlphaComponent(0.25)
                    : i == hovered ? NSColor.controlAccentColor.withAlphaComponent(0.14)
                    : NSColor.labelColor.withAlphaComponent(0.05)).setFill()
            bg.fill()
            if chosen {
                NSColor.controlAccentColor.setStroke()
                bg.lineWidth = 2
                bg.stroke()
            }
            draw(t.picture(draft), in: NSRect(x: t.rect.minX + 5, y: t.rect.minY + 5, width: t.rect.width - 10, height: t.rect.height - 24), faded: false)
            let attrs: [NSAttributedString.Key: Any] = [
                .font: NSFont.systemFont(ofSize: 9.5, weight: chosen ? .semibold : .regular),
                .foregroundColor: chosen ? NSColor.labelColor : NSColor.secondaryLabelColor,
                .paragraphStyle: para
            ]
            (t.label as NSString).draw(in: NSRect(x: t.rect.minX + 3, y: t.rect.maxY - 17, width: t.rect.width - 6, height: 14), withAttributes: attrs)
        }

        if addButton.intersects(dirtyRect) {
            NSColor.controlAccentColor.withAlphaComponent(addHovered ? 1 : 0.88).setFill()
            NSBezierPath(roundedRect: addButton, xRadius: 9, yRadius: 9).fill()
            let attrs: [NSAttributedString.Key: Any] = [.font: NSFont.systemFont(ofSize: 13, weight: .semibold),
                                                        .foregroundColor: NSColor.white, .paragraphStyle: para]
            ("Add to Desktop" as NSString).draw(in: NSRect(x: addButton.minX, y: addButton.midY - 9, width: addButton.width, height: 18),
                                                withAttributes: attrs)
        }
    }

    private func draw(_ img: NSImage, in area: NSRect, faded: Bool) {
        let k = min(area.width / max(1, img.size.width), area.height / max(1, img.size.height))
        let size = NSSize(width: img.size.width * k, height: img.size.height * k)
        let r = NSRect(x: area.midX - size.width / 2, y: area.midY - size.height / 2, width: size.width, height: size.height)
        img.draw(in: r, from: .zero, operation: .sourceOver, fraction: faded ? 0.2 : 1, respectFlipped: true, hints: nil)
    }

    // MARK: Hover and clicks

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        trackingAreas.forEach { removeTrackingArea($0) }
        addTrackingArea(NSTrackingArea(rect: .zero, options: [.mouseMoved, .mouseEnteredAndExited, .activeAlways, .inVisibleRect],
                                       owner: self, userInfo: nil))
    }

    private func location(_ event: NSEvent) -> NSPoint { convert(event.locationInWindow, from: nil) }

    private func refreshHover(_ event: NSEvent?) {
        let p = event.map { location($0) }
        let tile = p.flatMap { pt in tiles.firstIndex { $0.rect.contains(pt) } }
        let overAdd = p.map { addButton.contains($0) } ?? false
        if tile != hovered || overAdd != addHovered {
            let tileChanged = tile != hovered
            hovered = tile
            addHovered = overAdd
            needsDisplay = true
            if tileChanged { updateDesktopPreview() }
        }
    }

    override func mouseMoved(with event: NSEvent) { refreshHover(event) }
    override func mouseExited(with event: NSEvent) { refreshHover(nil) }
    override func mouseDown(with event: NSEvent) { refreshHover(event) }

    override func mouseUp(with event: NSEvent) {
        let p = location(event)
        if addButton.contains(p) {
            // Add it exactly where the preview is showing.
            let d = DecorationStore.shared.preview ?? draft
            DecorationStore.shared.clearPreview()
            onAdd?(d)
            return
        }
        guard let i = tiles.firstIndex(where: { $0.rect.contains(p) }) else { return }
        tiles[i].apply(&draft)
        needsDisplay = true      // the menu stays open so you can keep choosing
        updateDesktopPreview()
    }

    // MARK: Live preview on the desktop

    /// As soon as the options appear, the decoration appears on the desktop too.
    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        // Wait a moment so this menu is on screen, then show the preview beside it.
        if window != nil { DispatchQueue.main.async { [weak self] in self?.updateDesktopPreview() } }
    }

    /// The desktop shows the choice under the mouse while hovering, and the chosen options otherwise.
    private func updateDesktopPreview() {
        var shown = draft
        if let i = hovered { tiles[i].apply(&shown) }
        DecorationStore.shared.showPreview(shown)
    }
}
