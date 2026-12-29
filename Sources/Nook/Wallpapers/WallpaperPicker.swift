import AppKit
import SwiftUI
import AVFoundation
import ImageIO
import UniformTypeIdentifiers

/// The "Choose Wallpaper" window.
final class WallpaperPickerController: NSObject, NSWindowDelegate {
    static let shared = WallpaperPickerController()
    private var window: NSWindow?

    /// Closing the window without clicking Apply puts your previous wallpaper back.
    func windowWillClose(_ notification: Notification) { WallpaperManager.shared.endPreview() }

    func show() {
        if window == nil {
            let host = NSHostingController(rootView: WallpaperPickerView())
            let w = NSWindow(contentViewController: host)
            w.title = "Nook Wallpapers"
            w.styleMask = [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView]
            w.setContentSize(NSSize(width: 820, height: 560))
            w.minSize = NSSize(width: 560, height: 400)
            w.isReleasedWhenClosed = false
            w.center()
            w.delegate = self
            window = w
        }
        NSApp.activate(ignoringOtherApps: true)
        window?.makeKeyAndOrderFront(nil)
    }

    static let didAddWallpaper = Notification.Name("NookDidAddWallpaper")

    func close() {
        window?.orderOut(nil)
        WallpaperManager.shared.endPreview()
    }

    /// Applies a wallpaper and closes the window.
    func apply(_ w: Wallpaper) {
        WallpaperManager.shared.apply(w)
        close()
    }

    /// Opens the picker and lets the user choose a photo or video from their Mac.
    /// It's added to "Mine" and selected, ready to apply.
    func showAndAddOwn() {
        show()
        DispatchQueue.main.async { WallpaperPickerController.addOwn() }
    }

    /// Lets the user pick a photo or video from their Mac and selects it in the picker.
    static func addOwn() {
        let panel = NSOpenPanel()
        panel.title = "Choose a photo or video for your wallpaper"
        panel.allowedContentTypes = [.image, .movie]
        panel.allowsMultipleSelection = false
        NSApp.activate(ignoringOtherApps: true)
        guard panel.runModal() == .OK, let url = panel.url,
              let w = WallpaperLibrary.shared.addCustom(from: url) else { return }
        Analytics.shared.send("Wallpaper.uploaded", ["kind": w.kind.rawValue])
        NotificationCenter.default.post(name: didAddWallpaper, object: w.id)
    }
}

/// Loads small preview images off the main thread and caches them.
final class ThumbnailCache: ObservableObject {
    static let shared = ThumbnailCache()
    @Published private(set) var images: [String: NSImage] = [:]
    private var loading = Set<String>()

    func image(for w: Wallpaper) -> NSImage? {
        if let img = images[w.id] { return img }
        guard !loading.contains(w.id) else { return nil }
        loading.insert(w.id)
        DispatchQueue.global(qos: .userInitiated).async {
            let cg = ThumbnailCache.makeThumbnail(w)
            DispatchQueue.main.async {
                if let cg { self.images[w.id] = NSImage(cgImage: cg, size: NSSize(width: cg.width, height: cg.height)) }
            }
        }
        return nil
    }

    private static func makeThumbnail(_ w: Wallpaper) -> CGImage? {
        if w.kind == .video {
            let gen = AVAssetImageGenerator(asset: AVURLAsset(url: w.url))
            gen.appliesPreferredTrackTransform = true
            gen.maximumSize = CGSize(width: 520, height: 520)
            return try? gen.copyCGImage(at: CMTime(seconds: 0.5, preferredTimescale: 600), actualTime: nil)
        }
        guard let src = CGImageSourceCreateWithURL(w.url as CFURL, nil) else { return nil }
        let opts: [CFString: Any] = [kCGImageSourceCreateThumbnailFromImageAlways: true,
                                     kCGImageSourceThumbnailMaxPixelSize: 520,
                                     kCGImageSourceCreateThumbnailWithTransform: true]
        return CGImageSourceCreateThumbnailAtIndex(src, 0, opts as CFDictionary)
    }
}

struct WallpaperPickerView: View {
    @ObservedObject private var thumbs = ThumbnailCache.shared
    @State private var currentID = WallpaperManager.shared.currentID
    @State private var selectedID = WallpaperManager.shared.currentID
    @State private var library = WallpaperLibrary.shared.all

    private let columns = [GridItem(.adaptive(minimum: 220, maximum: 320), spacing: 16)]

    /// Finished pictures, ready to use as they are.
    private var scenes: [Wallpaper] { library.filter { !$0.isCustom && $0.category != WallpaperLibrary.plainCategory } }
    /// Calm backdrops with lots of open space, for decorating yourself.
    private var plain: [Wallpaper] { library.filter { $0.category == WallpaperLibrary.plainCategory } }
    /// Photos and videos you've added.
    private var mine: [Wallpaper] { library.filter { $0.isCustom } }

    private var selected: Wallpaper? { selectedID.flatMap { id in library.first { $0.id == id } } }

    var body: some View {
        VStack(spacing: 0) {
            ScrollViewReader { reader in
                ScrollView {
                    VStack(alignment: .leading, spacing: 26) {
                        section("Wallpapers", "Winter scenes, ready to go.", scenes)
                        section("Plain — decorate them yourself",
                                "Lots of open snow and empty walls. Add trees, snowmen, lights and more from Decorations.", plain)
                        VStack(alignment: .leading, spacing: 10) {
                            header("Your own", "Use any photo or video from your Mac.")
                            LazyVGrid(columns: columns, spacing: 18) {
                                ForEach(mine) { w in tile(w) }
                                uploadTile
                            }
                        }
                        .id("mine")
                    }
                    .padding(20)
                    .padding(.top, 16)
                }
                .onReceive(NotificationCenter.default.publisher(for: WallpaperPickerController.didAddWallpaper)) { note in
                    selectedID = note.object as? String
                    withAnimation { reader.scrollTo("mine", anchor: .top) }
                }
            }

            Divider()
            HStack(spacing: 12) {
                Button("Restore My Original Wallpaper") { WallpaperManager.shared.restoreOriginal() }
                    .disabled(currentID == nil && !WallpaperManager.shared.canRestore)
                Spacer()
                if let s = selected {
                    Text(s.id == currentID ? s.title : "Trying \(s.title) on your desktop. Click Apply to keep it.")
                        .foregroundStyle(.secondary).lineLimit(1)
                }
                Button(selectedID != nil && selectedID == currentID ? "Applied" : "Apply") {
                    if let s = selected { WallpaperPickerController.shared.apply(s) }
                }
                .keyboardShortcut(.defaultAction)
                .controlSize(.large)
                .disabled(selected == nil || selectedID == currentID)
            }
            .padding(16)
        }
        .onReceive(NotificationCenter.default.publisher(for: WallpaperManager.didChange)) { _ in
            currentID = WallpaperManager.shared.currentID
        }
        .onReceive(NotificationCenter.default.publisher(for: WallpaperLibrary.didChange)) { _ in
            library = WallpaperLibrary.shared.all
            if let id = selectedID, !library.contains(where: { $0.id == id }) { selectedID = nil }
        }
    }

    private func header(_ title: String, _ subtitle: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(.title3.weight(.semibold))
            Text(subtitle).font(.callout).foregroundStyle(.secondary)
        }
    }

    @ViewBuilder private func section(_ title: String, _ subtitle: String, _ items: [Wallpaper]) -> some View {
        if !items.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                header(title, subtitle)
                LazyVGrid(columns: columns, spacing: 18) {
                    ForEach(items) { w in tile(w) }
                }
            }
        }
    }

    /// The last tile: add a photo or video from your Mac.
    private var uploadTile: some View {
        VStack(alignment: .leading, spacing: 6) {
            VStack(spacing: 8) {
                Image(systemName: "square.and.arrow.up").font(.system(size: 26, weight: .medium))
                Text("Upload from your Mac").font(.callout.weight(.semibold))
                Text("Photo or video").font(.caption).foregroundStyle(.secondary)
            }
            .frame(height: 140)
            .frame(maxWidth: .infinity)
            .background(RoundedRectangle(cornerRadius: 10).fill(Color.accentColor.opacity(0.08)))
            .overlay(RoundedRectangle(cornerRadius: 10)
                .stroke(Color.accentColor.opacity(0.5), style: StrokeStyle(lineWidth: 1.5, dash: [6, 4])))
            Text(" ").font(.callout)
        }
        .contentShape(Rectangle())
        .onTapGesture { WallpaperPickerController.addOwn() }
        .help("Choose a photo or video from your Mac")
    }

    @ViewBuilder private func tile(_ w: Wallpaper) -> some View {
        let isSelected = w.id == selectedID
        let isApplied = w.id == currentID
        VStack(alignment: .leading, spacing: 6) {
            ZStack(alignment: .topTrailing) {
                Group {
                    if let img = thumbs.image(for: w) {
                        Image(nsImage: img).resizable().aspectRatio(contentMode: .fill)
                    } else {
                        Rectangle().fill(Color.secondary.opacity(0.15))
                    }
                }
                .frame(height: 140)
                .frame(maxWidth: .infinity)
                .clipped()
                .clipShape(RoundedRectangle(cornerRadius: 10))
                .overlay(RoundedRectangle(cornerRadius: 10)
                    .stroke(isSelected ? Color.accentColor : Color.primary.opacity(0.1), lineWidth: isSelected ? 3 : 1))

                HStack(spacing: 4) {
                    if w.kind == .video { badge("play.fill") }
                    if isApplied { badge("checkmark") }
                }
                .padding(8)
            }
            HStack {
                Text(w.title).font(.callout.weight(.medium)).lineLimit(1)
                Spacer()
                if w.isCustom {
                    Button {
                        if isApplied { WallpaperManager.shared.restoreOriginal() }
                        WallpaperLibrary.shared.removeCustom(w)
                    } label: { Image(systemName: "trash") }
                    .buttonStyle(.borderless)
                    .help("Remove from Nook")
                }
            }
        }
        .contentShape(Rectangle())
        // Click to select; double-click applies straight away.
        .onTapGesture(count: 2) { selectedID = w.id; WallpaperPickerController.shared.apply(w) }
        .onTapGesture {
            // One click shows it on your desktop so you can see it full size; Apply keeps it.
            selectedID = w.id
            WallpaperManager.shared.preview(w)
        }
    }

    private func badge(_ symbol: String) -> some View {
        Image(systemName: symbol)
            .font(.system(size: 11, weight: .bold))
            .foregroundStyle(.white)
            .padding(6)
            .background(Circle().fill(Color.black.opacity(0.55)))
    }
}
