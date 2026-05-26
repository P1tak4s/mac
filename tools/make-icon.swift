#!/usr/bin/env swift
// Generates AppIcon.iconset/ at the repo root by drawing the icon at every
// size macOS expects. Run with:  swift tools/make-icon.swift
// Then:  iconutil -c icns AppIcon.iconset -o AppIcon.icns

import Foundation
import CoreGraphics
import ImageIO
import UniformTypeIdentifiers
import AppKit

let outDir = URL(fileURLWithPath: "AppIcon.iconset")
try? FileManager.default.removeItem(at: outDir)
try FileManager.default.createDirectory(at: outDir, withIntermediateDirectories: true)

func drawIcon(size: CGFloat) -> CGImage {
    let s = Int(size)
    let cs = CGColorSpace(name: CGColorSpace.sRGB)!
    guard let ctx = CGContext(
        data: nil, width: s, height: s, bitsPerComponent: 8,
        bytesPerRow: 0, space: cs,
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    ) else { fatalError("ctx") }

    let rect = CGRect(x: 0, y: 0, width: size, height: size)
    let inset = size * 0.08
    let bounds = rect.insetBy(dx: inset, dy: inset)
    let radius = bounds.width * 0.225

    // --- Drop shadow for the squircle ---
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -size * 0.012),
                  blur: size * 0.035,
                  color: CGColor(red: 0, green: 0, blue: 0, alpha: 0.45))
    ctx.setFillColor(CGColor(red: 0.10, green: 0.23, blue: 0.10, alpha: 1))
    ctx.addPath(CGPath(roundedRect: bounds, cornerWidth: radius, cornerHeight: radius, transform: nil))
    ctx.fillPath()
    ctx.restoreGState()

    // --- Background gradient inside the squircle ---
    ctx.saveGState()
    ctx.addPath(CGPath(roundedRect: bounds, cornerWidth: radius, cornerHeight: radius, transform: nil))
    ctx.clip()

    let bgGrad = CGGradient(
        colorsSpace: cs,
        colors: [
            CGColor(red: 0.13, green: 0.30, blue: 0.15, alpha: 1),
            CGColor(red: 0.06, green: 0.16, blue: 0.08, alpha: 1)
        ] as CFArray,
        locations: [0, 1]
    )!
    ctx.drawLinearGradient(
        bgGrad,
        start: CGPoint(x: bounds.minX, y: bounds.maxY),
        end:   CGPoint(x: bounds.maxX, y: bounds.minY),
        options: []
    )

    // Subtle radial highlight, top-left
    let hi = CGGradient(
        colorsSpace: cs,
        colors: [
            CGColor(red: 0.55, green: 0.95, blue: 0.55, alpha: 0.32),
            CGColor(red: 0.55, green: 0.95, blue: 0.55, alpha: 0.0)
        ] as CFArray,
        locations: [0, 1]
    )!
    ctx.drawRadialGradient(
        hi,
        startCenter: CGPoint(x: bounds.minX + bounds.width * 0.25,
                             y: bounds.maxY - bounds.height * 0.20),
        startRadius: 0,
        endCenter:   CGPoint(x: bounds.minX + bounds.width * 0.25,
                             y: bounds.maxY - bounds.height * 0.20),
        endRadius:   bounds.width * 0.55,
        options: []
    )

    // --- Glossy yellow 4-point sparkle (sweeping star) in the center ---
    let cx = bounds.midX
    let cy = bounds.midY
    let r1 = bounds.width * 0.36
    let r2 = bounds.width * 0.10

    func sparklePath(centerX: CGFloat, centerY: CGFloat, outer: CGFloat, inner: CGFloat) -> CGPath {
        let p = CGMutablePath()
        let points = 8
        for i in 0..<points {
            let angle = CGFloat(i) * (.pi * 2 / CGFloat(points)) - .pi / 2
            let r = (i % 2 == 0) ? outer : inner
            let x = centerX + cos(angle) * r
            let y = centerY + sin(angle) * r
            if i == 0 { p.move(to: CGPoint(x: x, y: y)) }
            else { p.addLine(to: CGPoint(x: x, y: y)) }
        }
        p.closeSubpath()
        return p
    }

    // Outer glow
    ctx.saveGState()
    ctx.setShadow(offset: .zero, blur: size * 0.06,
                  color: CGColor(red: 1, green: 0.85, blue: 0.2, alpha: 0.8))
    ctx.setFillColor(CGColor(red: 1, green: 0.84, blue: 0.20, alpha: 1))
    ctx.addPath(sparklePath(centerX: cx, centerY: cy, outer: r1, inner: r2))
    ctx.fillPath()
    ctx.restoreGState()

    // Sparkle gradient fill on top for shading
    ctx.saveGState()
    ctx.addPath(sparklePath(centerX: cx, centerY: cy, outer: r1, inner: r2))
    ctx.clip()
    let sparkleGrad = CGGradient(
        colorsSpace: cs,
        colors: [
            CGColor(red: 1.0, green: 0.96, blue: 0.55, alpha: 1.0),
            CGColor(red: 1.0, green: 0.78, blue: 0.10, alpha: 1.0)
        ] as CFArray,
        locations: [0, 1]
    )!
    ctx.drawLinearGradient(
        sparkleGrad,
        start: CGPoint(x: cx - r1, y: cy + r1),
        end:   CGPoint(x: cx + r1, y: cy - r1),
        options: []
    )
    ctx.restoreGState()

    // Tiny secondary sparkles for polish (only on larger sizes)
    if size >= 128 {
        ctx.saveGState()
        ctx.setFillColor(CGColor(red: 1, green: 0.95, blue: 0.6, alpha: 0.9))
        let mini1 = sparklePath(
            centerX: bounds.minX + bounds.width * 0.78,
            centerY: bounds.maxY - bounds.height * 0.22,
            outer: bounds.width * 0.07,
            inner: bounds.width * 0.022
        )
        ctx.addPath(mini1); ctx.fillPath()
        let mini2 = sparklePath(
            centerX: bounds.minX + bounds.width * 0.22,
            centerY: bounds.minY + bounds.height * 0.22,
            outer: bounds.width * 0.05,
            inner: bounds.width * 0.015
        )
        ctx.addPath(mini2); ctx.fillPath()
        ctx.restoreGState()
    }

    // Inner top-edge highlight (glossy rim)
    ctx.saveGState()
    let rim = CGPath(roundedRect: bounds, cornerWidth: radius, cornerHeight: radius, transform: nil)
    ctx.addPath(rim)
    ctx.setStrokeColor(CGColor(red: 1, green: 1, blue: 1, alpha: 0.18))
    ctx.setLineWidth(size * 0.006)
    ctx.strokePath()
    ctx.restoreGState()

    ctx.restoreGState() // pop clip

    return ctx.makeImage()!
}

func save(_ img: CGImage, to url: URL) {
    let type = UTType.png.identifier as CFString
    guard let dest = CGImageDestinationCreateWithURL(url as CFURL, type, 1, nil) else { return }
    CGImageDestinationAddImage(dest, img, nil)
    CGImageDestinationFinalize(dest)
}

let sizes: [(Int, String)] = [
    (16,   "icon_16x16.png"),
    (32,   "icon_16x16@2x.png"),
    (32,   "icon_32x32.png"),
    (64,   "icon_32x32@2x.png"),
    (128,  "icon_128x128.png"),
    (256,  "icon_128x128@2x.png"),
    (256,  "icon_256x256.png"),
    (512,  "icon_256x256@2x.png"),
    (512,  "icon_512x512.png"),
    (1024, "icon_512x512@2x.png")
]

for (sz, name) in sizes {
    let img = drawIcon(size: CGFloat(sz))
    save(img, to: outDir.appendingPathComponent(name))
    print("✓ \(name) (\(sz)px)")
}

print("\nNext: iconutil -c icns AppIcon.iconset -o AppIcon.icns")
