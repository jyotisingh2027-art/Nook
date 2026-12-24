import AppKit
import ImageIO

/// A picture that goes behind you in the photos. They live in Resources/Backdrops, described by catalog.json.
struct Backdrop: Identifiable {
    enum Group: String, CaseIterable, Identifiable {
        case party, winter, festivals, love, nature, travel, life, fun
        var id: String { rawValue }
        var title: String {
            switch self {
            case .party: return "Birthday & Parties"
            case .winter: return "Christmas & Winter"
            case .festivals: return "Cultural Festivals"
            case .love: return "Romance & Weddings"
            case .nature: return "Seasonal & Nature"
            case .travel: return "Travel & Outdoors"
            case .life: return "Everyday Lifestyle"
            case .fun: return "Playful & Retro"
            }
        }
        var emoji: String {
            switch self {
            case .party: return "🎉"
            case .winter: return "🎄"
            case .festivals: return "🪔"
            case .love: return "❤️"
            case .nature: return "🌿"
            case .travel: return "✈️"
            case .life: return "☕️"
            case .fun: return "🙂"
            }
        }
    }
    let id: String
    let title: String
    let group: Group
    let url: URL

    static let all: [Backdrop] = {
        guard let folder = Bundle.main.resourceURL?.appendingPathComponent("Backdrops"),
              let data = try? Data(contentsOf: folder.appendingPathComponent("catalog.json")),
              let entries = try? JSONSerialization.jsonObject(with: data) as? [[String: String]] else { return [] }
        return entries.compactMap { e in
            guard let id = e["id"], let file = e["file"], let group = Group(rawValue: e["group"] ?? "") else { return nil }
            return Backdrop(id: id, title: e["title"] ?? id, group: group, url: folder.appendingPathComponent(file))
        }
    }()

    static func find(_ id: String?) -> Backdrop? { all.first { $0.id == id } }

    private static let pictures: NSCache<NSString, CGImage> = { let c = NSCache<NSString, CGImage>(); c.countLimit = 4; return c }()
    private static let thumbs = NSCache<NSString, CGImage>()

    /// The full picture (4:3), kept ready for the live camera.
    var picture: CGImage? { load(1200, Backdrop.pictures) }
    var thumbnail: CGImage? { load(320, Backdrop.thumbs) }

    private func load(_ size: Int, _ cache: NSCache<NSString, CGImage>) -> CGImage? {
        if let c = cache.object(forKey: id as NSString) { return c }
        let options: [CFString: Any] = [kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceThumbnailMaxPixelSize: size,
                                        kCGImageSourceShouldCacheImmediately: true]
        guard let src = CGImageSourceCreateWithURL(url as CFURL, nil),
              let img = CGImageSourceCreateThumbnailAtIndex(src, 0, options as CFDictionary) else { return nil }
        cache.setObject(img, forKey: id as NSString)
        return img
    }
}
