import SwiftUI

struct PerformancePage: View {
    @ObservedObject var metrics: MetricsViewModel

    private var totalMB: Double { Double(metrics.memory.total) / (1024 * 1024) }

    var body: some View {
        PageScroll {
            ringRow
            chartRow
            processRow
        }
        .task { metrics.start() }
    }

    // MARK: Rings

    private var ringRow: some View {
        HStack(spacing: Space.lg) {
            ringCard("Processor", MetricRing(fraction: metrics.cpu,
                                             centerValue: "\(Int(metrics.cpu * 100))%",
                                             centerCaption: "load", tint: Palette.teal),
                     detail: "\(metrics.systemInfo.cores) cores")
            ringCard("Memory", MetricRing(fraction: metrics.memory.usedFraction,
                                          centerValue: metrics.memory.percentString,
                                          centerCaption: "used", tint: Palette.purple),
                     detail: "\(metrics.memory.usedDisplay) of \(metrics.memory.totalDisplay)")
            if let battery = metrics.battery {
                batteryCard(battery)
            } else {
                ringCard("Disk", MetricRing(fraction: metrics.disk.usedFraction,
                                            centerValue: metrics.disk.percentString,
                                            centerCaption: "used", tint: Palette.category(2)),
                         detail: "\(metrics.disk.freeDisplay) free")
            }
        }
    }

    private func ringCard<R: View>(_ title: String, _ ring: R, detail: String) -> some View {
        VStack(spacing: Space.sm) {
            HStack { Eyebrow(title); Spacer() }
            ring
            Text(detail).font(.auraMonoSm).foregroundStyle(Palette.textSecondary)
        }
        .padding(Space.md).frame(maxWidth: .infinity).glassCard()
    }

    private func batteryCard(_ b: BatteryInfo) -> some View {
        VStack(spacing: Space.sm) {
            HStack { Eyebrow("Battery"); Spacer()
                StatusBadge(text: b.isCharging ? "Charging" : b.conditionLabel,
                            tint: b.conditionLabel == "Normal" ? Palette.success : Palette.warning)
            }
            MetricRing(fraction: Double(b.charge) / 100,
                       centerValue: "\(b.charge)%",
                       centerCaption: b.isCharging ? "charging" : "charge", tint: Palette.success)
            HStack(spacing: Space.md) {
                if let h = b.healthPercent { miniStat("Health", "\(h)%") }
                if let c = b.cycleCount { miniStat("Cycles", "\(c)") }
            }
        }
        .padding(Space.md).frame(maxWidth: .infinity).glassCard()
    }

    private func miniStat(_ label: String, _ value: String) -> some View {
        VStack(spacing: 2) {
            Text(value).font(.auraMono).foregroundStyle(Palette.textPrimary)
            Eyebrow(label)
        }
    }

    // MARK: Live charts

    private var chartRow: some View {
        HStack(spacing: Space.lg) {
            liveCard("CPU Load", history: metrics.cpuHistory, tint: Palette.teal,
                     current: "\(Int(metrics.cpu * 100))%")
            liveCard("Memory Pressure", history: metrics.memHistory, tint: Palette.purple,
                     current: metrics.memory.percentString)
        }
    }

    private func liveCard(_ title: String, history: [Double], tint: Color, current: String) -> some View {
        VStack(alignment: .leading, spacing: Space.sm) {
            HStack {
                Eyebrow(title); Spacer()
                Text(current).font(.auraMono).foregroundStyle(tint)
            }
            if history.count > 1 {
                LiveLineChart(values: history, tint: tint).frame(height: 110)
            } else {
                HStack { Spacer(); Text("Sampling…").font(.auraCaption).foregroundStyle(Palette.textTertiary); Spacer() }
                    .frame(height: 110)
            }
        }
        .padding(Space.md).frame(maxWidth: .infinity).glassCard()
    }

    // MARK: Processes

    private var processRow: some View {
        HStack(alignment: .top, spacing: Space.lg) {
            processCard("Top by CPU", metrics.topByCPU, valueText: { String(format: "%.1f%%", $0.cpu) },
                        fraction: { min($0.cpu / 100, 1) }, tint: Palette.teal)
            processCard("Top by Memory", metrics.topByMemory, valueText: { "\(Int($0.memoryMB)) MB" },
                        fraction: { min($0.memoryMB / max(totalMB, 1), 1) }, tint: Palette.purple)
        }
    }

    private func processCard(_ title: String, _ procs: [ProcessSample],
                             valueText: @escaping (ProcessSample) -> String,
                             fraction: @escaping (ProcessSample) -> Double, tint: Color) -> some View {
        VStack(alignment: .leading, spacing: Space.xs) {
            HStack(spacing: 7) {
                Image(systemName: "list.bullet").font(.system(size: 11)).foregroundStyle(Palette.textTertiary)
                Eyebrow(title)
            }
            if procs.isEmpty {
                Text("Sampling processes…").font(.auraBody).foregroundStyle(Palette.textTertiary).padding(.vertical, Space.md)
            } else {
                ForEach(procs) { p in
                    ProcessRow(name: p.name, valueText: valueText(p), fraction: fraction(p), tint: tint)
                }
            }
        }
        .padding(Space.md).frame(maxWidth: .infinity, alignment: .leading).glassCard()
    }
}
