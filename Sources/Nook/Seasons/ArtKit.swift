import AppKit
import SpriteKit

/// Short drawing helpers shared by the seasons' art.
protocol ArtKit {}
extension ArtKit {
    static func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x, y: y) }
    static func rgb(_ hex: UInt32, _ a: CGFloat = 1) -> CGColor { VisitorArt.rgb(hex, a) }
    static func oval(_ c: CGContext, _ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ color: CGColor, _ turn: CGFloat = 0) {
        VisitorArt.ellipse(c, p(x, y), w, h, color, rotate: turn)
    }
    static func shape(_ c: CGContext, _ color: CGColor, _ build: (CGMutablePath) -> Void) {
        let path = CGMutablePath(); build(path); path.closeSubpath()
        c.setFillColor(color); c.addPath(path); c.fillPath()
    }
    static func gradient(_ colors: [CGColor], _ stops: [CGFloat]) -> CGGradient {
        CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors as CFArray, locations: stops)!
    }
    /// A texture at a chosen sharpness, for big soft pictures that don't need fine detail.
    static func picture(_ w: CGFloat, _ h: CGFloat, scale: CGFloat = 1, _ draw: (CGContext) -> Void) -> SKTexture {
        let c = CGContext(data: nil, width: max(1, Int(w * scale)), height: max(1, Int(h * scale)), bitsPerComponent: 8, bytesPerRow: 0,
                          space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        c.scaleBy(x: scale, y: scale); c.setLineCap(.round); c.setLineJoin(.round)
        draw(c)
        return SKTexture(cgImage: c.makeImage()!)
    }
}
