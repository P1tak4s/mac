#!/usr/bin/env swift
// Generates AppIcon.iconset/ — the DiskAura app icon — at every size macOS expects.
//   swift tools/make-icon.swift && iconutil -c icns AppIcon.iconset -o AppIcon.icns
//
// The mark: a graphite-navy squircle carrying the same teal→purple "aura", with a
// glowing storage ring (teal sweeping into purple) and a soft core bloom. Original,
// data-driven, and unmistakably not a laptop / not CleanMyMac.

import Foundation
import CoreGraphics
import ImageIO
import UniformTypeIdentifiers
import AppKit

let outDir = URL(fileURLWithPath: "AppIcon.iconset")
try? FileManager.default.removeItem(at: outDir)
try FileManager.default.createDirectory(at: outDir, withIntermediateDirectories: true)

let teal   = CGColor(red: 0.176, green: 0.831, blue: 0.749, alpha: 1)
let purple = CGColor(red: 0.545, green: 0.498, blue: 0.961, alpha: 1)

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
    ctx.setShadow(offset: CGSize(width: 0, height: -size * 0.012), blur: size * 0.04,
                  color: CGColor(red: 0, green: 0, blue: 0, alpha: 0.5))
    ctx.setFillColor(CGColor(red: 0.039, green: 0.047, blue: 0.071, alpha: 1))
    ctx.addPath(CGPath(roundedRect: bounds, cornerWidth: radius, cornerHeight: radius, transform: nil))
    ctx.fillPath()
    ctx.restoreGState()

    ctx.saveGState()
    ctx.addPath(CGPath(roundedRect: bounds, cornerWidth: radius, cornerHeight: radius, transform: nil))
    ctx.clip()

    // Graphite-navy base gradient
    let bg = CGGradient(colorsSpace: cs, colors: [
        CGColor(red: 0.071, green: 0.082, blue: 0.122, alpha: 1),
        CGColor(red: 0.027, green: 0.031, blue: 0.051, alpha: 1)
    ] as CFArray, locations: [0, 1])!
    ctx.drawLinearGradient(bg, start: CGPoint(x: bounds.minX, y: bounds.maxY),
                           end: CGPoint(x: bounds.maxX, y: bounds.minY), options: [])

    // Teal bloom (top-left) + purple bloom (bottom-right) — the aura
    func bloom(_ c: CGColor, _ p: CGPoint, _ r: CGFloat, _ a: CGFloat) {
        let g = CGGradient(colorsSpace: cs, colors: [
            c.copy(alpha: a)!, c.copy(alpha: 0)!] as CFArray, locations: [0, 1])!
        ctx.drawRadialGradient(g, startCenter: p, startRadius: 0, endCenter: p, endRadius: r, options: [])
    }
    bloom(teal, CGPoint(x: bounds.minX + bounds.width * 0.22, y: bounds.maxY - bounds.height * 0.20), bounds.width * 0.7, 0.30)
    bloom(purple, CGPoint(x: bounds.maxX - bounds.width * 0.18, y: bounds.minY + bounds.height * 0.18), bounds.width * 0.7, 0.28)

    // The aura ring
    let center = CGPoint(x: bounds.midX, y: bounds.midY)
    let ringR = bounds.width * 0.27
    let ringW = ringR * 0.36

    // track
    ctx.setLineWidth(ringW)
    ctx.setLineCap(.round)
    ctx.setStrokeColor(CGColor(red: 1, green: 1, blue: 1, alpha: 0.10))
    ctx.addArc(center: center, radius: ringR, startAngle: 0, endAngle: .pi * 2, clockwise: false)
    ctx.strokePath()

    // teal sweep (top, clockwise ~0.60 turn) with glow
    let top = CGFloat.pi / 2
    ctx.saveGState()
    ctx.setShadow(offset: .zero, blur: size * 0.02, color: teal.copy(alpha: 0.9)!)
    ctx.setStrokeColor(teal)
    ctx.addArc(center: center, radius: ringR, startAngle: top, endAngle: top - .pi * 2 * 0.60, clockwise: true)
    ctx.strokePath()
    ctx.restoreGState()

    // purple continuation (~0.20 turn) with glow
    ctx.saveGState()
    ctx.setShadow(offset: .zero, blur: size * 0.02, color: purple.copy(alpha: 0.9)!)
    ctx.setStrokeColor(purple)
    ctx.addArc(center: center, radius: ringR,
               startAngle: top - .pi * 2 * 0.60, endAngle: top - .pi * 2 * 0.80, clockwise: true)
    ctx.strokePath()
    ctx.restoreGState()

    // core bloom
    if size >= 64 {
        bloom(teal, center, ringR * 0.9, 0.22)
        ctx.setFillColor(teal.copy(alpha: 0.9)!)
        let dot = ringR * 0.16
        ctx.addEllipse(in: CGRect(x: center.x - dot, y: center.y - dot, width: dot * 2, height: dot * 2))
        ctx.fillPath()
    }

    // glossy rim
    ctx.addPath(CGPath(roundedRect: bounds, cornerWidth: radius, cornerHeight: radius, transform: nil))
    ctx.setStrokeColor(CGColor(red: 1, green: 1, blue: 1, alpha: 0.16))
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
