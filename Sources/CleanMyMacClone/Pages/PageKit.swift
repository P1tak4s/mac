import SwiftUI

// MARK: - Page scaffold

/// Standard scrollable page body with the locked content insets.
struct PageScroll<Content: View>: View {
    @ViewBuilder var content: () -> Content
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Space.lg) {
                content()
            }
            .padding(.horizontal, Space.xl)
            .padding(.vertical, Space.lg)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

struct SectionTitle<Trailing: View>: View {
    let title: String
    let trailing: Trailing
    init(_ title: String, @ViewBuilder trailing: () -> Trailing) {
        self.title = title
        self.trailing = trailing()
    }
    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title).font(.auraTitle).tracking(-0.3).foregroundStyle(Palette.textPrimary)
            Spacer()
            trailing
        }
    }
}
extension SectionTitle where Trailing == EmptyView {
    init(_ title: String) { self.init(title) { EmptyView() } }
}

// MARK: - Stat (KPI) card

struct StatCard: View {
    let label: String
    let value: String
    var unit: String? = nil
    var trend: (text: String, up: Bool)? = nil
    var sparkline: [Double]? = nil
    var accent: Color = Palette.teal

    var body: some View {
        VStack(alignment: .leading, spacing: Space.sm) {
            HStack {
                Eyebrow(label)
                Spacer()
                if let trend {
                    HStack(spacing: 3) {
                        Image(systemName: trend.up ? "arrow.up.right" : "arrow.down.right")
                            .font(.system(size: 8, weight: .bold))
                        Text(trend.text).font(.auraMonoSm)
                    }
                    .foregroundStyle(trend.up ? Palette.success : Palette.textTertiary)
                }
            }
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(value).font(.auraStat).foregroundStyle(Palette.textPrimary)
                    .contentTransition(.numericText())
                if let unit { Text(unit).font(.auraStatUnit).foregroundStyle(Palette.textSecondary) }
            }
            if let sparkline {
                Sparkline(values: sparkline, tint: accent).frame(height: 22)
            }
        }
        .padding(Space.md)
        .frame(maxWidth: .infinity, minHeight: 104, alignment: .leading)
        .glassCard()
    }
}

// MARK: - Metric ring (CPU / RAM)

struct MetricRing: View {
    let fraction: Double
    let centerValue: String
    let centerCaption: String
    var tint: Color = Palette.teal
    var size: CGFloat = 110

    var body: some View {
        ZStack {
            Circle().stroke(Palette.hairline, lineWidth: 10)
            Circle()
                .trim(from: 0, to: max(0, min(1, fraction)))
                .stroke(AngularGradient(colors: [tint.opacity(0.7), tint], center: .center),
                        style: StrokeStyle(lineWidth: 10, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .animation(.easeOut(duration: 0.5), value: fraction)
            VStack(spacing: 0) {
                Text(centerValue).font(.auraStat).foregroundStyle(Palette.textPrimary)
                    .contentTransition(.numericText())
                Text(centerCaption).font(.auraCaption).foregroundStyle(Palette.textTertiary)
            }
        }
        .frame(width: size, height: size)
    }
}

// MARK: - Process / usage row (Performance, Activity)

struct ProcessRow: View {
    let name: String
    let valueText: String
    let fraction: Double
    var tint: Color = Palette.teal

    var body: some View {
        HStack(spacing: Space.sm) {
            Text(name).font(.auraBody).foregroundStyle(Palette.textPrimary)
                .lineLimit(1).truncationMode(.middle).frame(width: 150, alignment: .leading)
            UsageBar(fraction: fraction, tint: tint, height: 5)
            Text(valueText).font(.auraMono).foregroundStyle(Palette.textSecondary)
                .frame(width: 64, alignment: .trailing)
        }
        .frame(height: 28)
    }
}

// MARK: - Key/value fact row

struct FactRow: View {
    let label: String
    let value: String
    var body: some View {
        HStack {
            Text(label).font(.auraBody).foregroundStyle(Palette.textSecondary)
            Spacer()
            Text(value).font(.auraMono).foregroundStyle(Palette.textPrimary)
        }
        .frame(height: 30)
    }
}

// MARK: - Empty / all-clear state

struct InfoState: View {
    let icon: String
    let title: String
    let message: String
    var tint: Color = Palette.success
    var body: some View {
        VStack(spacing: Space.sm) {
            Image(systemName: icon).font(.system(size: 38)).foregroundStyle(tint)
            Text(title).font(.auraTitle).foregroundStyle(Palette.textPrimary)
            Text(message).font(.auraBody).foregroundStyle(Palette.textSecondary)
                .multilineTextAlignment(.center).frame(maxWidth: 360)
        }
        .frame(maxWidth: .infinity).padding(.vertical, Space.xxl)
        .glassCard()
    }
}

// MARK: - Donut legend

struct DonutLegend: View {
    let slices: [DonutSegment]
    var body: some View {
        let columns = [GridItem(.adaptive(minimum: 150), spacing: Space.sm)]
        LazyVGrid(columns: columns, alignment: .leading, spacing: Space.xs) {
            ForEach(slices) { s in
                HStack(spacing: 7) {
                    Circle().fill(s.color).frame(width: 8, height: 8)
                    Text(s.label).font(.auraCallout).foregroundStyle(Palette.textSecondary).lineLimit(1)
                    Spacer(minLength: 4)
                    Text(ByteCountFormatter.string(fromByteCount: Int64(s.value), countStyle: .file))
                        .font(.auraMonoSm).foregroundStyle(Palette.textTertiary)
                }
            }
        }
    }
}
