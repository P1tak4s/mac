#!/usr/bin/env swift
// Generates AppIcon.iconset/ — the Mac CleanUP app icon — at every size macOS expects.
//   swift tools/make-icon.swift && iconutil -c icns AppIcon.iconset -o AppIcon.icns
//
// The mark: a vibrant glossy squircle (indigo → violet → teal) carrying a bright
// "clean shine" sparkle (a big 4-point star + a small companion), echoing the
// in-app Smart-Scan sparkles. Premium, energetic, original — and not a laptop.

import Foundation
import CoreGraphics
import ImageIO
import UniformTypeIdentifiers
import AppKit

let outDir = URL(fileURLWithPath: "AppIcon.iconset")
try? FileManager.default.removeItem(at: outDir)
try FileManager.default.createDirectory(at: outDir, withIntermediateDirectories: true)

/// 4-point sparkle (needle-armed star) centered at `c`.
func sparkle(_ c: CGPoint, outer: CGFloat, inner: CGFloat, rotation: CGFloat = .pi / 2) -> CGPath {
    let path = CGMutablePath()
    let points = 4, total = 8
    for i in 0..<total {
        let r = (i % 2 == 0) ? outer : inner
        let a = rotation + CGFloat(i) * .pi / CGFloat(points)
        let p = CGPoint(x: c.x + cos(a) * r, y: c.y + sin(a) * r)
        if i == 0 { path.move(to: p) } else { path.addLine(to: p) }
    }
    path.closeSubpath()
    return path
}

func drawIcon(size: CGFloat) -> CGImage {
    let s = Int(size)
    let cs = CGColorSpace(name: CGColorSpace.sRGB)!
    guard let ctx = CGContext(data: nil, width: s, height: s, bitsPerComponent: 8,
                              bytesPerRow: 0, space: cs,
                              bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { fatalError("ctx") }

    let rect = CGRect(x: 0, y: 0, width: size, height: size)
    let bounds = rect.insetBy(dx: size * 0.08, dy: size * 0.08)
    let radius = bounds.width * 0.225

    // Squircle drop shadow
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -size * 0.012), blur: size * 0.045,
                  color: CGColor(red: 0, green: 0, blue: 0, alpha: 0.5))
    ctx.setFillColor(CGColor(red: 0.15, green: 0.10, blue: 0.30, alpha: 1))
    ctx.addPath(CGPath(roundedRect: bounds, cornerWidth: radius, cornerHeight: radius, transform: nil))
    ctx.fillPath()
    ctx.restoreGState()

    ctx.saveGState()
    ctx.addPath(CGPath(roundedRect: bounds, cornerWidth: radius, cornerHeight: radius, transform: nil))
    ctx.clip()

    // Vibrant diagonal gradient: indigo → violet → teal
    let bg = CGGradient(colorsSpace: cs, colors: [
        CGColor(red: 0.33, green: 0.18, blue: 0.74, alpha: 1),  // indigo (top-left)
        CGColor(red: 0.55, green: 0.30, blue: 0.93, alpha: 1),  // violet
        CGColor(red: 0.20, green: 0.78, blue: 0.74, alpha: 1)   // teal (bottom-right)
    ] as CFArray, locations: [0, 0.55, 1])!
    ctx.drawLinearGradient(bg, start: CGPoint(x: bounds.minX, y: bounds.maxY),
                           end: CGPoint(x: bounds.maxX, y: bounds.minY), options: [])

    // Top-left gloss highlight
    let gloss = CGGradient(colorsSpace: cs, colors: [
        CGColor(red: 1, green: 1, blue: 1, alpha: 0.22), CGColor(red: 1, green: 1, blue: 1, alpha: 0)
    ] as CFArray, locations: [0, 1])!
    ctx.drawRadialGradient(gloss,
                           startCenter: CGPoint(x: bounds.minX + bounds.width * 0.28, y: bounds.maxY - bounds.height * 0.22),
                           startRadius: 0,
                           endCenter: CGPoint(x: bounds.minX + bounds.width * 0.28, y: bounds.maxY - bounds.height * 0.22),
                           endRadius: bounds.width * 0.7, options: [])

    let center = CGPoint(x: bounds.midX - bounds.width * 0.04, y: bounds.midY - bounds.height * 0.03)
    let bigOuter = bounds.width * 0.30
    let bigInner = bigOuter * 0.14

    // Sparkle glow
    ctx.saveGState()
    ctx.setShadow(offset: .zero, blur: size * 0.05, color: CGColor(red: 0.7, green: 0.95, blue: 1.0, alpha: 0.9))
    ctx.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 1))
    ctx.addPath(sparkle(center, outer: bigOuter, inner: bigInner))
    ctx.fillPath()
    ctx.restoreGState()

    // Big sparkle with white→light gradient (gloss)
    ctx.saveGState()
    ctx.addPath(sparkle(center, outer: bigOuter, inner: bigInner))
    ctx.clip()
    let shine = CGGradient(colorsSpace: cs, colors: [
        CGColor(red: 1, green: 1, blue: 1, alpha: 1),
        CGColor(red: 0.86, green: 0.95, blue: 1.0, alpha: 1)
    ] as CFArray, locations: [0, 1])!
    ctx.drawLinearGradient(shine,
                           start: CGPoint(x: center.x, y: center.y + bigOuter),
                           end: CGPoint(x: center.x, y: center.y - bigOuter), options: [])
    ctx.restoreGState()

    // Small companion sparkle (upper-right)
    let small = CGPoint(x: bounds.midX + bounds.width * 0.20, y: bounds.midY + bounds.height * 0.20)
    let smOuter = bounds.width * 0.10
    ctx.saveGState()
    ctx.setShadow(offset: .zero, blur: size * 0.025, color: CGColor(red: 0.7, green: 0.95, blue: 1.0, alpha: 0.8))
    ctx.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 0.96))
    ctx.addPath(sparkle(small, outer: smOuter, inner: smOuter * 0.16))
    ctx.fillPath()
    ctx.restoreGState()

    // Glossy rim
    ctx.addPath(CGPath(roundedRect: bounds, cornerWidth: radius, cornerHeight: radius, transform: nil))
    ctx.setStrokeColor(CGColor(red: 1, green: 1, blue: 1, alpha: 0.18))
    ctx.setLineWidth(size * 0.006)
    ctx.strokePath()

    ctx.restoreGState()
    return ctx.makeImage()!
}

func save(_ img: CGImage, to url: URL) {
    let type = UTType.png.identifier as CFString
    guard let dest = CGImageDestinationCreateWithURL(url as CFURL, type, 1, nil) else { return }
    CGImageDestinationAddImage(dest, img, nil)
    CGImageDestinationFinalize(dest)
}

let sizes: [(Int, String)] = [
    (16, "icon_16x16.png"), (32, "icon_16x16@2x.png"), (32, "icon_32x32.png"),
    (64, "icon_32x32@2x.png"), (128, "icon_128x128.png"), (256, "icon_128x128@2x.png"),
    (256, "icon_256x256.png"), (512, "icon_256x256@2x.png"), (512, "icon_512x512.png"),
    (1024, "icon_512x512@2x.png")
]
for (sz, name) in sizes {
    save(drawIcon(size: CGFloat(sz)), to: outDir.appendingPathComponent(name))
    print("✓ \(name) (\(sz)px)")
}
print("\nNext: iconutil -c icns AppIcon.iconset -o AppIcon.icns")
