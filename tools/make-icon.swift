#!/usr/bin/env swift
// Generates AppIcon.iconset/ at the repo root by drawing the Mac CleanUP icon
// at every size macOS expects. Run with:  swift tools/make-icon.swift
// Then:  iconutil -c icns AppIcon.iconset -o AppIcon.icns
//
// The icon is a silver MacBook (front view) with a glowing accent screen +
// health ring, sitting on the brand dark-green squircle — matching the in-app
// MacBookHeroView.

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

    let accent = CGColor(red: 0.45, green: 0.95, blue: 0.62, alpha: 1) // brand green

    func silverGrad() -> CGGradient {
        CGGradient(colorsSpace: cs, colors: [
            CGColor(red: 0.93, green: 0.95, blue: 0.97, alpha: 1),
            CGColor(red: 0.75, green: 0.78, blue: 0.82, alpha: 1),
            CGColor(red: 0.55, green: 0.58, blue: 0.63, alpha: 1)
        ] as CFArray, locations: [0, 0.55, 1])!
    }

    // --- Drop shadow for the squircle ---
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -size * 0.012),
                  blur: size * 0.035,
                  color: CGColor(red: 0, green: 0, blue: 0, alpha: 0.45))
    ctx.setFillColor(CGColor(red: 0.07, green: 0.18, blue: 0.10, alpha: 1))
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
            CGColor(red: 0.13, green: 0.33, blue: 0.18, alpha: 1),
            CGColor(red: 0.05, green: 0.13, blue: 0.09, alpha: 1)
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
            CGColor(red: 0.55, green: 0.95, blue: 0.62, alpha: 0.30),
            CGColor(red: 0.55, green: 0.95, blue: 0.62, alpha: 0.0)
        ] as CFArray,
        locations: [0, 1]
    )!
    ctx.drawRadialGradient(
        hi,
        startCenter: CGPoint(x: bounds.minX + bounds.width * 0.30,
                             y: bounds.maxY - bounds.height * 0.22),
        startRadius: 0,
        endCenter:   CGPoint(x: bounds.minX + bounds.width * 0.30,
                             y: bounds.maxY - bounds.height * 0.22),
        endRadius:   bounds.width * 0.60,
        options: []
    )

    // ---- MacBook geometry (y-up coordinate space) ----
    let deviceW = bounds.width * 0.62
    let lidW    = deviceW * 0.86
    let lidH    = lidW * 0.64
    let baseW   = deviceW
    let baseH   = deviceW * 0.05
    let gap     = deviceW * 0.018
    let totalH  = lidH + gap + baseH
    let originY = bounds.midY - totalH / 2 + bounds.height * 0.02
    let baseRect = CGRect(x: bounds.midX - baseW / 2, y: originY, width: baseW, height: baseH)
    let lidRect  = CGRect(x: bounds.midX - lidW / 2, y: baseRect.maxY + gap, width: lidW, height: lidH)
    let lidCorner = lidH * 0.13

    // --- Base / keyboard deck ---
    let basePath = CGPath(roundedRect: baseRect, cornerWidth: baseH * 0.5, cornerHeight: baseH * 0.5, transform: nil)
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -size * 0.008), blur: size * 0.028,
                  color: CGColor(red: 0, green: 0, blue: 0, alpha: 0.45))
    ctx.addPath(basePath)
    ctx.setFillColor(CGColor(red: 0.72, green: 0.75, blue: 0.79, alpha: 1))
    ctx.fillPath()
    ctx.restoreGState()

    ctx.saveGState()
    ctx.addPath(basePath); ctx.clip()
    ctx.drawLinearGradient(silverGrad(),
                           start: CGPoint(x: baseRect.minX, y: baseRect.maxY),
                           end:   CGPoint(x: baseRect.minX, y: baseRect.minY),
                           options: [])
    ctx.restoreGState()

    // Front-edge recess (the dip you open the lid from)
    let notchW = baseW * 0.16, notchH = baseH * 0.46
    let notch = CGRect(x: bounds.midX - notchW / 2, y: baseRect.minY + (baseH - notchH) / 2,
                       width: notchW, height: notchH)
    ctx.setFillColor(CGColor(red: 0.34, green: 0.37, blue: 0.41, alpha: 0.9))
    ctx.addPath(CGPath(roundedRect: notch, cornerWidth: notchH / 2, cornerHeight: notchH / 2, transform: nil))
    ctx.fillPath()

    // --- Lid / screen frame ---
    let lidPath = CGPath(roundedRect: lidRect, cornerWidth: lidCorner, cornerHeight: lidCorner, transform: nil)
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -size * 0.01), blur: size * 0.03,
                  color: CGColor(red: 0, green: 0, blue: 0, alpha: 0.4))
    ctx.addPath(lidPath)
    ctx.setFillColor(CGColor(red: 0.74, green: 0.77, blue: 0.81, alpha: 1))
    ctx.fillPath()
    ctx.restoreGState()

    ctx.saveGState()
    ctx.addPath(lidPath); ctx.clip()
    ctx.drawLinearGradient(silverGrad(),
                           start: CGPoint(x: lidRect.minX, y: lidRect.maxY),
                           end:   CGPoint(x: lidRect.maxX, y: lidRect.minY),
                           options: [])
    // aluminium sheen across the bezel
    let sheen = CGGradient(colorsSpace: cs, colors: [
        CGColor(red: 1, green: 1, blue: 1, alpha: 0.35),
        CGColor(red: 1, green: 1, blue: 1, alpha: 0.0)
    ] as CFArray, locations: [0, 1])!
    ctx.drawLinearGradient(sheen,
                           start: CGPoint(x: lidRect.minX, y: lidRect.maxY),
                           end:   CGPoint(x: lidRect.minX, y: lidRect.midY),
                           options: [])
    ctx.restoreGState()

    // --- Screen (inner glass) ---
    let bezel = lidW * 0.06
    let screenRect = lidRect.insetBy(dx: bezel, dy: bezel)
    let screenCorner = lidCorner * 0.7
    let screenPath = CGPath(roundedRect: screenRect, cornerWidth: screenCorner, cornerHeight: screenCorner, transform: nil)
    ctx.saveGState()
    ctx.addPath(screenPath); ctx.clip()
    let screenGrad = CGGradient(colorsSpace: cs, colors: [
        CGColor(red: 0.06, green: 0.13, blue: 0.11, alpha: 1),
        CGColor(red: 0.02, green: 0.05, blue: 0.05, alpha: 1)
    ] as CFArray, locations: [0, 1])!
    ctx.drawLinearGradient(screenGrad,
                           start: CGPoint(x: screenRect.minX, y: screenRect.maxY),
                           end:   CGPoint(x: screenRect.maxX, y: screenRect.minY),
                           options: [])
    // accent glow blooming from the screen centre
    let glow = CGGradient(colorsSpace: cs, colors: [
        CGColor(red: 0.45, green: 0.95, blue: 0.62, alpha: 0.55),
        CGColor(red: 0.45, green: 0.95, blue: 0.62, alpha: 0.0)
    ] as CFArray, locations: [0, 1])!
    ctx.drawRadialGradient(glow,
                           startCenter: CGPoint(x: screenRect.midX, y: screenRect.midY),
                           startRadius: 0,
                           endCenter: CGPoint(x: screenRect.midX, y: screenRect.midY),
                           endRadius: screenRect.width * 0.6,
                           options: [])
    ctx.restoreGState()

    // --- Health ring on screen (skip tiny sizes for clarity) ---
    if size >= 64 {
        let ringR = min(screenRect.width, screenRect.height) * 0.30
        let ringW = ringR * 0.24
        let center = CGPoint(x: screenRect.midX, y: screenRect.midY)

        ctx.saveGState()
        ctx.setLineWidth(ringW)
        ctx.setStrokeColor(CGColor(red: 1, green: 1, blue: 1, alpha: 0.16))
        ctx.addArc(center: center, radius: ringR, startAngle: 0, endAngle: .pi * 2, clockwise: false)
        ctx.strokePath()

        ctx.setShadow(offset: .zero, blur: size * 0.018,
                      color: CGColor(red: 0.45, green: 0.95, blue: 0.62, alpha: 0.9))
        ctx.setStrokeColor(accent)
        ctx.setLineCap(.round)
        let start = CGFloat.pi / 2 // top
        ctx.addArc(center: center, radius: ringR, startAngle: start,
                   endAngle: start - .pi * 2 * 0.78, clockwise: true)
        ctx.strokePath()
        ctx.restoreGState()
    }

    // Inner top-edge highlight (glossy squircle rim)
    ctx.saveGState()
    let rim = CGPath(roundedRect: bounds, cornerWidth: radius, cornerHeight: radius, transform: nil)
    ctx.addPath(rim)
    ctx.setStrokeColor(CGColor(red: 1, green: 1, blue: 1, alpha: 0.18))
    ctx.setLineWidth(size * 0.006)
    ctx.strokePath()
    ctx.restoreGState()

    ctx.restoreGState() // pop squircle clip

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
