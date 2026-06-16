import SwiftUI

struct ActivityPage: View {
    @ObservedObject var metrics: MetricsViewModel
    @ObservedObject var scanner: ScannerViewModel

    var body: some View {
        PageScroll {
            liveCharts
            HStack(alignment: .top, spacing: Space.lg) {
                timeline.frame(maxWidth: .infinity)
                systemInfo.frame(width: 320)
            }
        }
        .task { metrics.start() }
    }

    // MARK: Live charts

    private var liveCharts: some View {
        HStack(spacing: Space.lg) {
            chart("CPU", metrics.cpuHistory, Palette.teal, "\(Int(metrics.cpu * 100))%")
            chart("Memory", metrics.memHistory, Palette.purple, metrics.memory.percentString)
            storageChart
        }
    }

    private func chart(_ title: String, _ history: [Double], _ tint: Color, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: Space.sm) {
            HStack { Eyebrow(title); Spacer(); Text(value).font(.auraMono).foregroundStyle(tint) }
            if history.count > 1 {
                LiveLineChart(values: history, tint: tint).frame(height: 90)
            } else {
                Color.clear.frame(height: 90).overlay(Text("Sampling…").font(.auraCaption).foregroundStyle(Palette.textTertiary))
            }
        }
        .padding(Space.md).frame(maxWidth: .infinity).glassCard()
    }

    private var storageChart: some View {
        VStack(alignment: .leading, spacing: Space.sm) {
            HStack { Eyebrow("Storage"); Spacer(); Text(metrics.disk.percentString).font(.auraMono).foregroundStyle(Palette.category(2)) }
            VStack(alignment: .leading, spacing: 6) {
                Text(metrics.disk.usedDisplay).font(.auraStat).foregroundStyle(Palette.textPrimary)
                Text("of \(metrics.disk.totalDisplay)").font(.auraCaption).foregroundStyle(Palette.textTertiary)
                UsageBar(fraction: metrics.disk.usedFraction, tint: Palette.category(2), height: 8).padding(.top, 4)
                Text("\(metrics.disk.freeDisplay) free").font(.auraMonoSm).foregroundStyle(Palette.success)
            }
            .frame(height: 90, alignment: .top)
        }
        .padding(Space.md).frame(maxWidth: .infinity).glassCard()
    }

    // MARK: Timeline

    private var timeline: some View {
        VStack(alignment: .leading, spacing: Space.sm) {
            HStack(spacing: 7) { Image(systemName: "clock.arrow.circlepath").font(.system(size: 12)).foregroundStyle(Palette.textTertiary); Eyebrow("Timeline") }
            if scanner.activityLog.isEmpty {
                Text("No activity yet. Scans, cleanups and uninstalls will appear here.")
                    .font(.auraBody).foregroundStyle(Palette.textTertiary).padding(.vertical, Space.md)
            } else {
                ForEach(scanner.activityLog) { e in
                    HStack(alignment: .top, spacing: Space.sm) {
                        ZStack {
                            Circle().fill(e.tint.opacity(0.16)).frame(width: 26, height: 26)
                            Image(systemName: e.icon).font(.system(size: 11, weight: .bold)).foregroundStyle(e.tint)
                        }
                        VStack(alignment: .leading, spacing: 1) {
                            Text(e.title).font(.auraBodyEmph).foregroundStyle(Palette.textPrimary)
                            Text(e.detail).font(.auraCaption).foregroundStyle(Palette.textSecondary)
                        }
                        Spacer()
                        Text(relative(e.date)).font(.auraMonoSm).foregroundStyle(Palette.textTertiary)
                    }
                    .padding(.vertical, 6)
                    if e.id != scanner.activityLog.last?.id { Divider().overlay(Palette.hairline.opacity(0.5)) }
                }
            }
        }
        .padding(Space.md).frame(maxWidth: .infinity, alignment: .leading).glassCard()
    }

    // MARK: System info

    private var systemInfo: some View {
        VStack(alignment: .leading, spacing: Space.xs) {
            HStack(spacing: 7) { Image(systemName: "cpu").font(.system(size: 12)).foregroundStyle(Palette.textTertiary); Eyebrow("System") }
            FactRow(label: "Model", value: metrics.systemInfo.model)
            Divider().overlay(Palette.hairline.opacity(0.5))
            FactRow(label: "Chip", value: chipShort)
            Divider().overlay(Palette.hairline.opacity(0.5))
            FactRow(label: "Cores", value: "\(metrics.systemInfo.cores)")
            Divider().overlay(Palette.hairline.opacity(0.5))
            FactRow(label: "macOS", value: metrics.systemInfo.osVersion)
            Divider().overlay(Palette.hairline.opacity(0.5))
            FactRow(label: "Storage", value: metrics.disk.totalDisplay)
            Divider().overlay(Palette.hairline.opacity(0.5))
            FactRow(label: "Memory", value: metrics.memory.totalDisplay)
            if let b = metrics.battery {
                Divider().overlay(Palette.hairline.opacity(0.5))
                FactRow(label: "Battery Health", value: b.healthPercent.map { "\($0)%" } ?? b.conditionLabel)
            }
        }
        .padding(Space.md).frame(maxWidth: .infinity, alignment: .leading).glassCard()
    }

    private var chipShort: String {
        let c = metrics.systemInfo.chip
        return c.count > 24 ? String(c.prefix(24)) + "…" : c
    }
    private func relative(_ date: Date) -> String {
        let f = RelativeDateTimeFormatter(); f.unitsStyle = .abbreviated
        return f.localizedString(for: date, relativeTo: Date())
    }
}
