import SwiftUI
import AppKit

struct OverviewPage: View {
    @ObservedObject var scanner: ScannerViewModel
    @ObservedObject var overview: OverviewViewModel
    @ObservedObject var metrics: MetricsViewModel
    @Binding var route: AppRoute
    @Environment(\.routeAccent) private var accent

    private let cleanupKinds = ScannerViewModel.cleanupKinds

    private var segments: [DonutSegment] {
        overview.slices.enumerated().map { i, s in
            DonutSegment(value: Double(s.bytes), color: Palette.category(i), label: s.name)
        }
    }
    private var reclaimable: Int64 { scanner.foundBytes(in: cleanupKinds) }

    var body: some View {
        PageScroll {
            heroBand
            statRow
            HStack(alignment: .top, spacing: Space.lg) {
                storageCard.frame(maxWidth: .infinity)
                treemapCard.frame(maxWidth: .infinity)
            }
            HStack(alignment: .top, spacing: Space.lg) {
                widget("Largest Folders", icon: "folder.fill") { largestFolders }
                widget("Largest Applications", icon: "app.fill") { largestApps }
            }
            HStack(alignment: .top, spacing: Space.lg) {
                widget("Cleanup Opportunities", icon: "sparkles") { opportunities }
                widget("Recent Activity", icon: "clock.arrow.circlepath") { recentActivity }
            }
        }
        .task { if !overview.loaded { await overview.load() } }
    }

    // MARK: Greeting + quick actions

    private var heroBand: some View {
        HStack(alignment: .center, spacing: Space.lg) {
            MacBookHeroView(accent: accent,
                            screenIcon: "internaldrive.fill",
                            screenGradient: AppRoute.overview.gradientColors,
                            progress: overview.disk.usedFraction,
                            size: 230)
                .frame(width: 230, height: 200)

            VStack(alignment: .leading, spacing: Space.sm) {
                Text("\(timeGreeting), \(firstName)")
                    .font(.auraLargeTitle).tracking(-0.4).foregroundStyle(Palette.textPrimary)
                Text("System Health Summary · \(overview.disk.summary)")
                    .font(.auraBody).foregroundStyle(Palette.textSecondary)
                HStack(spacing: Space.sm) {
                    AuraButton(title: "Review Clutter", icon: "internaldrive", style: .secondary) { route = .storage }
                    AuraButton(title: "Manage Apps", icon: "square.grid.2x2", style: .secondary) { route = .applications }
                }
                .padding(.top, 4)
            }

            Spacer(minLength: 0)

            VStack(spacing: Space.sm) {
                ScanRoundButton(accent: accent, isScanning: scanner.isScanning, enabled: !scanner.isScanning) {
                    route = .cleanup
                    Task { await scanner.startScan(kinds: cleanupKinds) }
                }
                Text(scanner.isScanning ? "Scanning…" : "Smart Scan")
                    .font(.auraCallout).foregroundStyle(Palette.textSecondary)
            }
        }
        .padding(Space.lg)
        .glassCard(cornerRadius: Radius.hero)
    }

    // MARK: Stat row

    private var statRow: some View {
        let cards = [GridItem(.adaptive(minimum: 200), spacing: Space.md)]
        return LazyVGrid(columns: cards, spacing: Space.md) {
            StatCard(label: "Reclaimable", value: reclaimable > 0 ? scanner.display(reclaimable) : "Scan",
                     accent: Palette.teal)
            StatCard(label: "Total Storage", value: overview.disk.totalDisplay)
            StatCard(label: "Free Space", value: overview.disk.freeDisplay, accent: Palette.success)
            StatCard(label: "Installed Apps", value: overview.loaded ? "\(overview.appCount)" : "—")
        }
    }

    // MARK: Storage donut

    private var storageCard: some View {
        VStack(alignment: .leading, spacing: Space.md) {
            Eyebrow("Storage")
            if overview.loaded {
                DonutChart(segments: segments) {
                    VStack(spacing: 0) {
                        Text(overview.disk.freeDisplay).font(.auraDisplay).foregroundStyle(Palette.textPrimary)
                        Text("free of \(overview.disk.totalDisplay)")
                            .font(.auraCaption).foregroundStyle(Palette.textTertiary)
                    }
                }
                .frame(height: 200)
                DonutLegend(slices: segments)
            } else {
                SkeletonBlock(cornerRadius: 100).frame(width: 200, height: 200).frame(maxWidth: .infinity)
            }
        }
        .padding(Space.md)
        .glassCard(cornerRadius: Radius.hero)
    }

    private var treemapCard: some View {
        VStack(alignment: .leading, spacing: Space.md) {
            Eyebrow("Storage by Category")
            if overview.loaded {
                TreemapView(items: overview.slices.enumerated().map { i, s in
                    TreemapItem(label: s.name, value: Double(s.bytes), color: Palette.category(i), sizeText: s.displaySize)
                })
                .frame(height: 234)
            } else {
                SkeletonBlock().frame(height: 234)
            }
        }
        .padding(Space.md)
        .glassCard(cornerRadius: Radius.hero)
    }

    // MARK: Widgets

    private func widget<Content: View>(_ title: String, icon: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: Space.sm) {
            HStack(spacing: 7) {
                Image(systemName: icon).font(.system(size: 12)).foregroundStyle(Palette.textTertiary)
                Eyebrow(title)
            }
            content()
        }
        .padding(Space.md)
        .frame(maxWidth: .infinity, minHeight: 160, alignment: .topLeading)
        .glassCard()
    }

    @ViewBuilder private var largestFolders: some View {
        if overview.loaded {
            if overview.largestFolders.isEmpty {
                Text("No large folders found.").font(.auraBody).foregroundStyle(Palette.textTertiary)
            } else {
                ForEach(overview.largestFolders) { item in
                    miniRow(icon: "folder.fill", name: item.url.lastPathComponent, value: item.displaySize, url: item.url)
                }
            }
        } else { skeletonRows }
    }

    @ViewBuilder private var largestApps: some View {
        if overview.loaded {
            if overview.largestApps.isEmpty {
                Text("No applications found.").font(.auraBody).foregroundStyle(Palette.textTertiary)
            } else {
                ForEach(overview.largestApps) { app in
                    miniRow(icon: "app.fill", name: app.name, value: app.displaySize, url: app.url)
                }
            }
        } else { skeletonRows }
    }

    @ViewBuilder private var opportunities: some View {
        if scanner.hasResults(in: cleanupKinds) {
            let tops = scanner.categories(in: cleanupKinds).filter { $0.totalSize > 0 }
                .sorted { $0.totalSize > $1.totalSize }.prefix(5)
            if tops.isEmpty {
                Text("No junk found — nicely kept.").font(.auraBody).foregroundStyle(Palette.textTertiary)
            } else {
                ForEach(Array(tops), id: \.kind) { cat in
                    HStack {
                        Circle().fill(cat.kind.tint).frame(width: 7, height: 7)
                        Text(cat.kind.rawValue).font(.auraBody).foregroundStyle(Palette.textPrimary)
                        Spacer()
                        Text(cat.displayTotalSize).font(.auraMono).foregroundStyle(Palette.textSecondary)
                    }
                    .frame(height: 26)
                }
            }
        } else {
            VStack(alignment: .leading, spacing: Space.sm) {
                Text("Run a Smart Scan to surface reclaimable junk across caches, logs and developer files.")
                    .font(.auraBody).foregroundStyle(Palette.textSecondary).fixedSize(horizontal: false, vertical: true)
                AuraButton(title: "Start Smart Scan", icon: "sparkles", style: .primary) {
                    route = .cleanup
                    Task { await scanner.startScan(kinds: cleanupKinds) }
                }
            }
        }
    }

    @ViewBuilder private var recentActivity: some View {
        if let o = scanner.lastOutcome {
            HStack {
                Circle().fill(Palette.success).frame(width: 7, height: 7)
                Text(o.title).font(.auraBody).foregroundStyle(Palette.textPrimary)
                Spacer()
                Text(o.result.displayReclaimed).font(.auraMono).foregroundStyle(Palette.success)
            }.frame(height: 26)
            Text("\(o.result.removedCount) items removed").font(.auraCaption).foregroundStyle(Palette.textTertiary)
        } else {
            Text("No recent cleanups yet. Your activity will appear here.")
                .font(.auraBody).foregroundStyle(Palette.textTertiary).fixedSize(horizontal: false, vertical: true)
        }
    }

    private func miniRow(icon: String, name: String, value: String, url: URL) -> some View {
        Button { NSWorkspace.shared.activateFileViewerSelecting([url]) } label: {
            HStack(spacing: 8) {
                Image(systemName: icon).font(.system(size: 11)).foregroundStyle(Palette.textTertiary).frame(width: 14)
                Text(name).font(.auraBody).foregroundStyle(Palette.textPrimary).lineLimit(1).truncationMode(.middle)
                Spacer(minLength: 4)
                Text(value).font(.auraMono).foregroundStyle(Palette.textSecondary)
            }
            .frame(height: 26).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private var skeletonRows: some View {
        VStack(spacing: Space.xs) { ForEach(0..<4, id: \.self) { _ in SkeletonBlock().frame(height: 20) } }
    }

    private var timeGreeting: String {
        let h = Calendar.current.component(.hour, from: Date())
        switch h { case 5..<12: return "Good morning"; case 12..<18: return "Good afternoon"; default: return "Good evening" }
    }
    private var firstName: String {
        let full = NSFullUserName().split(separator: " ").first.map(String.init) ?? ""
        return full.isEmpty ? "Petras" : full
    }
}

// MARK: - Big round Scan button (the hero affordance from the old UI)

struct ScanRoundButton: View {
    let accent: Color
    let isScanning: Bool
    let enabled: Bool
    let onTap: () -> Void
    @State private var pulse = false

    var body: some View {
        Button(action: onTap) {
            ZStack {
                Circle().fill(RadialGradient(
                    colors: enabled ? [accent, accent.opacity(0.55)] : [Color.white.opacity(0.10), Color.white.opacity(0.04)],
                    center: .center, startRadius: 6, endRadius: 80))
                Circle().strokeBorder(LinearGradient(colors: [.white.opacity(0.55), .white.opacity(0.08)],
                                                     startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 1.2)
                if isScanning {
                    ProgressView().controlSize(.large).tint(.white)
                } else {
                    VStack(spacing: 2) {
                        Image(systemName: "sparkles").font(.system(size: 22, weight: .bold))
                        Text("Scan").font(.system(size: 14, weight: .bold))
                    }
                    .foregroundStyle(.white)
                }
            }
            .frame(width: 120, height: 120)
            .shadow(color: enabled ? accent.opacity(0.55) : .clear, radius: pulse ? 34 : 20, y: 4)
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
        .onAppear { withAnimation(.easeInOut(duration: 1.8).repeatForever(autoreverses: true)) { pulse = true } }
    }
}
