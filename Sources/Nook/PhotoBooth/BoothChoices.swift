import AppKit
import CoreImage
import SwiftUI

// MARK: - Choices

enum BoothLayout: String, CaseIterable, Identifiable {
    case single, strip3, strip4, square4, grid6
    var id: String { rawValue }

    var count: Int {
        switch self {
        case .single: return 1
        case .strip3: return 3
        case .strip4, .square4: return 4
        case .grid6: return 6
        }
    }
    var columns: Int { (self == .square4 || self == .grid6) ? 2 : 1 }
    var rows: Int { count / columns }

    var title: String {
        switch self {
        case .single: return "1 photo"
        case .strip3: return "3 in a strip"
        case .strip4: return "4 in a strip"
        case .square4: return "4 in a square"
        case .grid6: return "6 in a grid"
        }
    }

    /// How many shots the booth takes: a few spares, so you can pick your favourites.
    var shots: Int {
        switch self {
        case .single: return 4
        case .strip3: return 5
        case .strip4, .square4: return 6
        case .grid6: return 8
        }
    }
}

enum BoothFilter: String, CaseIterable, Identifiable {
    case natural, softGlow, mono, warmFilm, coolWinter
    var id: String { rawValue }

    var title: String {
        switch self {
        case .natural: return "Natural"
        case .softGlow: return "Soft glow"
        case .mono: return "Black & white"
        case .warmFilm: return "Warm film"
        case .coolWinter: return "Cool winter"
        }
    }

    func apply(_ image: CIImage) -> CIImage {
        let extent = image.extent
        switch self {
        case .natural:
            return image
        case .softGlow:
            // The bright, smooth look of Korean photo booths.
            // Gamma brightens skin without turning blacks grey.
            let soft = image.applyingFilter("CIGammaAdjust", parameters: ["inputPower": 0.84])
                .applyingFilter("CIColorControls", parameters: [kCIInputSaturationKey: 0.97])
            return soft.applyingFilter("CIBloom", parameters: [
                kCIInputRadiusKey: 8, kCIInputIntensityKey: 0.25]).cropped(to: extent)
        case .mono:
            return image.applyingFilter("CIPhotoEffectMono")
                .applyingFilter("CIColorControls", parameters: [
                    kCIInputContrastKey: 1.12, kCIInputBrightnessKey: 0.02])
        case .warmFilm:
            let warm = image.applyingFilter("CIColorMatrix", parameters: [
                "inputRVector": CIVector(x: 1.08, y: 0, z: 0, w: 0),
                "inputGVector": CIVector(x: 0, y: 1.0, z: 0, w: 0),
                "inputBVector": CIVector(x: 0, y: 0, z: 0.84, w: 0),
                "inputBiasVector": CIVector(x: 0.03, y: 0.015, z: 0, w: 0)])
            return warm.applyingFilter("CIColorControls", parameters: [kCIInputSaturationKey: 0.88])
                .applyingFilter("CIVignette", parameters: [kCIInputIntensityKey: 0.7, kCIInputRadiusKey: 1.6])
                .cropped(to: extent)
        case .coolWinter:
            return image.applyingFilter("CIColorMatrix", parameters: [
                "inputRVector": CIVector(x: 0.93, y: 0, z: 0, w: 0),
                "inputGVector": CIVector(x: 0, y: 0.99, z: 0, w: 0),
                "inputBVector": CIVector(x: 0, y: 0, z: 1.1, w: 0),
                "inputBiasVector": CIVector(x: 0.0, y: 0.002, z: 0.012, w: 0)])
                .applyingFilter("CIGammaAdjust", parameters: ["inputPower": 0.93])
        }
    }
}

/// A photo as it was taken or uploaded. The backdrop, filter and snow are added when it's drawn, so they can be changed later.
struct BoothShot: Identifiable {
    let id = UUID()
    let raw: CGImage
    var backdrop: String?
    /// When it was taken, on the backdrop clock.
    var time: Double = 0
    var snow = false
}

struct FrameColor: Identifiable, Equatable {
    let id: String
    let name: String
    let r: CGFloat, g: CGFloat, b: CGFloat
    let isDark: Bool

    var cgColor: CGColor { CGColor(red: r, green: g, blue: b, alpha: 1) }
    var color: Color { Color(red: r, green: g, blue: b) }
    /// Colour for the logo and date on this frame.
    var inkColor: CGColor {
        isDark ? CGColor(red: 0.98, green: 0.93, blue: 0.85, alpha: 1)
               : CGColor(red: 0.29, green: 0.08, blue: 0.16, alpha: 1)
    }

    static let all: [FrameColor] = [
        FrameColor(id: "cream", name: "Cream", r: 0.953, g: 0.914, b: 0.855, isDark: false),
        FrameColor(id: "plum", name: "Plum", r: 0.17, g: 0.08, b: 0.16, isDark: true),
        FrameColor(id: "lilac", name: "Lilac", r: 0.80, g: 0.70, b: 0.87, isDark: false),
        FrameColor(id: "white", name: "White", r: 1, g: 1, b: 1, isDark: false),
        FrameColor(id: "black", name: "Black", r: 0.11, g: 0.11, b: 0.105, isDark: true),
        FrameColor(id: "pink", name: "Baby pink", r: 0.97, g: 0.83, b: 0.87, isDark: false),
        FrameColor(id: "sky", name: "Sky blue", r: 0.81, g: 0.89, b: 0.96, isDark: false),
        FrameColor(id: "mint", name: "Mint", r: 0.83, g: 0.93, b: 0.87, isDark: false)
    ]
    static var cream: FrameColor { all[0] }
}

/// Snowflakes drifting over the live camera. Where they are depends only on the time,
/// so the flakes you see are exactly the ones that end up in the photo.
struct BoothSnow {
    struct Flake { let x, y, r, speed, sway, phase: CGFloat }
    let flakes: [Flake]

    init(count: Int = 80, maxRadius: CGFloat = 0.011) {
        flakes = (0..<count).map { _ in
            Flake(x: .random(in: 0...1), y: .random(in: 0...1.1), r: .random(in: 0.0025...maxRadius),
                  speed: .random(in: 0.07...0.16), sway: .random(in: 0.004...0.018), phase: .random(in: 0...6.28))
        }
    }

    /// Each flake's centre (0...1 across and down the photo) and radius (as a share of the width).
    func positions(at t: Double) -> [(CGPoint, CGFloat)] {
        let time = CGFloat(t)
        return flakes.map { f in
            let y = (f.y + time * f.speed).truncatingRemainder(dividingBy: 1.1) - 0.05
            let x = f.x + sin(time * 1.3 + f.phase) * f.sway
            return (CGPoint(x: x, y: y), f.r)
        }
    }

    /// Draws the flakes onto a photo and returns the new picture.
    func bake(into image: CGImage, at t: Double) -> CGImage {
        let w = image.width, h = image.height
        guard let ctx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0,
                                  space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return image }
        ctx.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
        ctx.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 0.92))
        for (p, r) in positions(at: t) {
            let radius = r * CGFloat(w)
            let cx = p.x * CGFloat(w), cy = (1 - p.y) * CGFloat(h)
            ctx.fillEllipse(in: CGRect(x: cx - radius, y: cy - radius, width: radius * 2, height: radius * 2))
        }
        return ctx.makeImage() ?? image
    }
}
