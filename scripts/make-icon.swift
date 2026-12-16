// Ferah simgesini üretir: swift scripts/make-icon.swift <çıktı-klasörü>
// Çıktı: icon-1024.png (macOS ızgarasında, gölgeli) ve logo-1024.png (kenar boşluksuz, site için)
import AppKit
import CoreGraphics

let out = URL(fileURLWithPath: CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : ".")
try? FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)

func color(_ hex: UInt32, _ alpha: CGFloat = 1) -> CGColor {
    CGColor(srgbRed: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255, blue: CGFloat(hex & 0xFF) / 255, alpha: alpha)
}

/// SwiftUI'daki BreezeGlyph ile aynı geometri (0-1 koordinatları, y aşağı doğru).
func breezePath(in rect: CGRect) -> CGPath {
    func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
        // CoreGraphics'te y yukarı doğru: çevir
        CGPoint(x: rect.minX + x * rect.width, y: rect.maxY - y * rect.height)
    }
    let path = CGMutablePath()
    path.move(to: p(0.04, 0.34))
    path.addLine(to: p(0.60, 0.34))
    path.addCurve(to: p(0.78, 0.12), control1: p(0.78, 0.34), control2: p(0.85, 0.21))
    path.addCurve(to: p(0.61, 0.16), control1: p(0.73, 0.05), control2: p(0.62, 0.06))
    path.move(to: p(0.04, 0.55))
    path.addLine(to: p(0.82, 0.55))
    path.addCurve(to: p(0.95, 0.41), control1: p(0.92, 0.55), control2: p(0.97, 0.48))
    path.move(to: p(0.18, 0.76))
    path.addLine(to: p(0.58, 0.76))
    path.addCurve(to: p(0.76, 0.97), control1: p(0.76, 0.76), control2: p(0.83, 0.89))
    path.addCurve(to: p(0.60, 0.92), control1: p(0.71, 1.03), control2: p(0.60, 1.01))
    return path
}

func draw(size: Int, inset: CGFloat, shadow: Bool) -> NSBitmapImageRep {
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: size, pixelsHigh: size, bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    let ctx = NSGraphicsContext(bitmapImageRep: rep)!
    let cg = ctx.cgContext
    let s = CGFloat(size)
    let tile = CGRect(x: inset * s, y: inset * s, width: s * (1 - 2 * inset), height: s * (1 - 2 * inset))
    let radius = tile.width * 0.2237
    let shape = CGPath(roundedRect: tile, cornerWidth: radius, cornerHeight: radius, transform: nil)

    if shadow {
        cg.saveGState()
        cg.setShadow(offset: CGSize(width: 0, height: -s * 0.012), blur: s * 0.03, color: color(0x000000, 0.30))
        cg.addPath(shape)
        cg.setFillColor(color(0x0B6F78))
        cg.fillPath()
        cg.restoreGState()
    }

    // Arka plan: nane -> okyanus -> derin mavi
    cg.saveGState()
    cg.addPath(shape)
    cg.clip()
    let gradient = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB), colors: [color(0x63EDC4), color(0x0E8E95), color(0x07475E)] as CFArray, locations: [0, 0.55, 1])!
    cg.drawLinearGradient(gradient, start: CGPoint(x: tile.minX, y: tile.maxY), end: CGPoint(x: tile.maxX, y: tile.minY), options: [])

    // Üstte yumuşak ışık
    let glow = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB), colors: [color(0xFFFFFF, 0.28), color(0xFFFFFF, 0)] as CFArray, locations: [0, 1])!
    cg.drawRadialGradient(glow, startCenter: CGPoint(x: tile.minX + tile.width * 0.25, y: tile.maxY - tile.height * 0.12), startRadius: 0, endCenter: CGPoint(x: tile.minX + tile.width * 0.25, y: tile.maxY - tile.height * 0.12), endRadius: tile.width * 0.75, options: [])

    // Rüzgâr çizgileri
    let glyphRect = tile.insetBy(dx: tile.width * 0.2, dy: tile.height * 0.2)
    let glyph = breezePath(in: glyphRect)
    cg.setLineCap(.round)
    cg.setLineJoin(.round)
    cg.setLineWidth(tile.width * 0.064)
    cg.saveGState()
    cg.setShadow(offset: CGSize(width: 0, height: -tile.width * 0.012), blur: tile.width * 0.025, color: color(0x032C3A, 0.35))
    cg.addPath(glyph)
    cg.setStrokeColor(color(0xFFFFFF))
    cg.strokePath()
    cg.restoreGState()

    // İnce iç kenar çizgisi
    cg.addPath(shape)
    cg.setLineWidth(s * 0.004)
    cg.setStrokeColor(color(0xFFFFFF, 0.18))
    cg.strokePath()
    cg.restoreGState()

    ctx.flushGraphics()
    return rep
}

func save(_ rep: NSBitmapImageRep, _ name: String) {
    let data = rep.representation(using: .png, properties: [:])!
    try! data.write(to: out.appendingPathComponent(name))
}

// macOS simge ızgarası: 1024 tuvalde 824'lük döşeme (her kenarda ~%9,8 boşluk)
save(draw(size: 1024, inset: 0.0977, shadow: true), "icon-1024.png")
// Site ve README için kenar boşluksuz logo
save(draw(size: 512, inset: 0.0, shadow: false), "logo-512.png")
save(draw(size: 1200, inset: 0.0, shadow: false), "logo-1200.png")
print("Simgeler yazıldı: \(out.path)")
