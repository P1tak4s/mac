import SwiftUI

// MARK: - Donut chart (hand-drawn, no SectorMark)

struct DonutSegment: Identifiable {
    let id = UUID()
    let value: Double
    let color: Color
    let label: String
}

struct DonutChart<Center: View>: View {
    let segments: [DonutSegment]
    var thickness: CGFloat = 22
    var gapDegrees: Double = 2
    @ViewBuilder var center: () -> Center

    @State private var appear: CGFloat = 0

    private var total: Double { max(segments.reduce(0) { $0 + $1.value }, 0.0001) }

    var body: some View {
        ZStack {
            Canvas { ctx, size in
                let inset = thickness / 2 + 1
                let radius = min(size.width, size.height) / 2 - inset
                let c = CGPoint(x: size.width / 2, y: size.height / 2)

                // Track
                var track = Path()
                track.addArc(center: c, radius: radius, startAngle: .degrees(0), endAngle: .degrees(360), clockwise: false)
                ctx.stroke(track, with: .color(Palette.hairline), style: StrokeStyle(lineWidth: thickness))

                // Segments
                var start = Angle.degrees(-90)
                for seg in segments {
                    let frac = seg.value / total
                    let sweep = 360 * frac * Double(appear)
                    guard sweep > gapDegrees else { start = .degrees(start.degrees + sweep); continue }
                    var p = Path()
                    p.addArc(center: c, radius: radius,
                             startAngle: .degrees(start.degrees + gapDegrees / 2),
                             endAngle: .degrees(start.degrees + sweep - gapDegrees / 2),
                             clockwise: false)
                    ctx.stroke(p, with: .color(seg.color), style: StrokeStyle(lineWidth: thickness, lineCap: .butt))
                    start = .degrees(start.degrees + sweep)
                }
            }
            center()
        }
        .onAppear { withAnimation(.spring(response: 0.7, dampingFraction: 0.85)) { appear = 1 } }
        .onChange(of: total) { _ in
            appear = 0
            withAnimation(.spring(response: 0.6, dampingFraction: 0.85)) { appear = 1 }
        }
    }
}

// MARK: - Live line chart (area + stroke + last dot)

struct LiveLineChart: View {
    let values: [Double]          // raw, normalized internally by max
    var tint: Color = Palette.teal
    var showDot: Bool = true

    var body: some View {
        Canvas { ctx, size in
            guard values.count > 1 else { return }
            let maxV = max(values.max() ?? 1, 0.0001)
            let stepX = size.width / CGFloat(values.count - 1)
            func point(_ i: Int) -> CGPoint {
                let v = values[i] / maxV
                return CGPoint(x: CGFloat(i) * stepX, y: size.height - CGFloat(v) * (size.height - 6) - 3)
            }

            // gridlines
            for g in 1...3 {
                let y = size.height * CGFloat(g) / 4
                var line = Path(); line.move(to: CGPoint(x: 0, y: y)); line.addLine(to: CGPoint(x: size.width, y: y))
                ctx.stroke(line, with: .color(Palette.hairline.opacity(0.5)), lineWidth: 0.5)
            }

            // area fill
            var area = Path()
            area.move(to: CGPoint(x: 0, y: size.height))
            area.addLine(to: point(0))
            for i in 1..<values.count { area.addLine(to: point(i)) }
            area.addLine(to: CGPoint(x: size.width, y: size.height))
            area.closeSubpath()
            ctx.fill(area, with: .linearGradient(
                Gradient(colors: [tint.opacity(0.20), tint.opacity(0)]),
                startPoint: CGPoint(x: 0, y: 0), endPoint: CGPoint(x: 0, y: size.height)))

            // line
            var line = Path()
            line.move(to: point(0))
            for i in 1..<values.count { line.addLine(to: point(i)) }
            ctx.stroke(line, with: .color(tint), style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))

            // last dot
            if showDot {
                let last = point(values.count - 1)
                ctx.fill(Path(ellipseIn: CGRect(x: last.x - 3, y: last.y - 3, width: 6, height: 6)), with: .color(tint))
                ctx.fill(Path(ellipseIn: CGRect(x: last.x - 6, y: last.y - 6, width: 12, height: 12)), with: .color(tint.opacity(0.25)))
            }
        }
    }
}

// MARK: - Sparkline (tiny, for stat cards)

struct Sparkline: View {
    let values: [Double]
    var tint: Color = Palette.teal
    var body: some View {
        Canvas { ctx, size in
            guard values.count > 1 else { return }
            let maxV = max(values.max() ?? 1, 0.0001)
            let minV = values.min() ?? 0
            let range = max(maxV - minV, 0.0001)
            let stepX = size.width / CGFloat(values.count - 1)
            var line = Path()
            for i in values.indices {
                let v = (values[i] - minV) / range
                let pt = CGPoint(x: CGFloat(i) * stepX, y: size.height - CGFloat(v) * (size.height - 2) - 1)
                if i == 0 { line.move(to: pt) } else { line.addLine(to: pt) }
            }
            ctx.stroke(line, with: .color(tint), style: StrokeStyle(lineWidth: 1.5, lineCap: .round, lineJoin: .round))
        }
    }
}

// MARK: - Treemap (squarified, hand-drawn)

struct TreemapItem: Identifiable {
    let id = UUID()
    let label: String
    let value: Double
    let color: Color
    let sizeText: String
}

struct TreemapView: View {
    let items: [TreemapItem]
    var gutter: CGFloat = 3

    var body: some View {
        GeometryReader { geo in
            let sorted = items.filter { $0.value > 0 }.sorted { $0.value > $1.value }
            let rects = Treemap.layout(values: sorted.map { $0.value },
                                       in: CGRect(origin: .zero, size: geo.size))
            Canvas { ctx, _ in
                for (i, item) in sorted.enumerated() {
                    guard i < rects.count else { break }
                    let cell = rects[i].insetBy(dx: gutter / 2, dy: gutter / 2)
                    guard cell.width > 1, cell.height > 1 else { continue }
                    let path = Path(roundedRect: cell, cornerRadius: Radius.chip, style: .continuous)
                    ctx.fill(path, with: .color(item.color.opacity(0.22)))
                    ctx.stroke(path, with: .color(item.color.opacity(0.55)), lineWidth: 1)
                    if cell.width >= 64, cell.height >= 40 {
                        ctx.draw(Text(item.label).font(.auraCaption).foregroundColor(Palette.textPrimary),
                                 at: CGPoint(x: cell.minX + 8, y: cell.minY + 8), anchor: .topLeading)
                        ctx.draw(Text(item.sizeText).font(.auraMonoSm).foregroundColor(Palette.textSecondary),
                                 at: CGPoint(x: cell.minX + 8, y: cell.minY + 24), anchor: .topLeading)
                    }
                }
            }
        }
    }
}

/// Squarified treemap layout (Bruls, Huizing, van Wijk).
enum Treemap {
    static func layout(values: [Double], in rect: CGRect) -> [CGRect] {
        guard !values.isEmpty, rect.width > 0, rect.height > 0 else { return [] }
        let total = values.reduce(0, +)
        guard total > 0 else { return [] }
        let scale = Double(rect.width * rect.height) / total
        var remaining = values.map { $0 * scale }   // already sorted desc by caller
        var rects: [CGRect] = []
        var r = rect

        func worst(_ row: [Double], _ side: Double) -> Double {
            guard let mx = row.max(), let mn = row.min(), let _ = row.first else { return .infinity }
            let sum = row.reduce(0, +)
            let s2 = side * side
            let sum2 = sum * sum
            return Swift.max(s2 * mx / sum2, sum2 / (s2 * mn))
        }

        while !remaining.isEmpty {
            let side = Double(min(r.width, r.height))
            var row: [Double] = []
            var idx = 0
            while idx < remaining.count {
                let candidate = row + [remaining[idx]]
                if row.isEmpty || worst(candidate, side) <= worst(row, side) {
                    row = candidate; idx += 1
                } else { break }
            }
            let rowSum = row.reduce(0, +)
            if r.width >= r.height {
                let w = CGFloat(rowSum) / r.height
                var y = r.minY
                for a in row {
                    let h = CGFloat(a / rowSum) * r.height
                    rects.append(CGRect(x: r.minX, y: y, width: w, height: h)); y += h
                }
                r = CGRect(x: r.minX + w, y: r.minY, width: r.width - w, height: r.height)
            } else {
                let h = CGFloat(rowSum) / r.width
                var x = r.minX
                for a in row {
                    let w = CGFloat(a / rowSum) * r.width
                    rects.append(CGRect(x: x, y: r.minY, width: w, height: h)); x += w
                }
                r = CGRect(x: r.minX, y: r.minY + h, width: r.width, height: r.height - h)
            }
            remaining.removeFirst(row.count)
        }
        return rects
    }
}
