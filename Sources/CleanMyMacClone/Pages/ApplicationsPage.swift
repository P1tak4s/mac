import SwiftUI
import AppKit

struct ApplicationsPage: View {
    @ObservedObject var apps: AppsViewModel
    @ObservedObject var scanner: ScannerViewModel
    @Binding var search: String
    @State private var uninstallTarget: AppEntry?

    var body: some View {
        PageScroll {
            metrics
            controls
            if apps.isLoading && !apps.loaded {
                VStack(spacing: Space.xs) { ForEach(0..<8, id: \.self) { _ in SkeletonBlock().frame(height: 44) } }
                    .padding(Space.md).glassCard()
            } else {
                appTable
            }
            startupSection
        }
        .task { if !apps.loaded { await apps.load() } }
        .onChange(of: search) { apps.search = $0 }
        .sheet(item: $uninstallTarget) { app in
            AppUninstallSheet(app: app, apps: apps, scanner: scanner) { uninstallTarget = nil }
        }
    }

    private var metrics: some View {
        let cards = [GridItem(.adaptive(minimum: 200), spacing: Space.md)]
        return LazyVGrid(columns: cards, spacing: Space.md) {
            StatCard(label: "Installed Apps", value: apps.loaded ? "\(apps.apps.count)" : "—")
            StatCard(label: "Total Size", value: apps.loaded ? scanner.display(apps.totalAppBytes) : "—")
            StatCard(label: "Unused 90+ days", value: apps.loaded ? "\(apps.unusedCount)" : "—", accent: Palette.warning)
            StatCard(label: "Startup Items", value: apps.loaded ? "\(apps.startupItems.count)" : "—")
        }
    }

    private var controls: some View {
        HStack(spacing: Space.sm) {
            ForEach(AppFilter.allCases) { f in
                SegPill(title: f.label, active: apps.filter == f) { apps.filter = f }
            }
            Spacer()
            Menu {
                ForEach(AppSort.allCases) { s in
                    Button { apps.sort = s } label: {
                        Label(s.label, systemImage: apps.sort == s ? "checkmark" : "arrow.up.arrow.down")
                    }
                }
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: "arrow.up.arrow.down"); Text("Sort: \(apps.sort.label)")
                }
                .font(.auraCallout).foregroundStyle(Palette.textSecondary)
                .padding(.horizontal, Space.sm).padding(.vertical, 6)
                .background(Palette.glassFill, in: Capsule())
            }
            .menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize()
        }
    }

    private var appTable: some View {
        VStack(spacing: 0) {
            HStack(spacing: Space.sm) {
                Color.clear.frame(width: 18)
                Text("APP").font(.auraEyebrow).tracking(0.6).foregroundStyle(Palette.textTertiary).frame(maxWidth: .infinity, alignment: .leading)
                Text("SIZE").font(.auraEyebrow).tracking(0.6).foregroundStyle(Palette.textTertiary).frame(width: 80, alignment: .trailing)
                Text("LAST OPENED").font(.auraEyebrow).tracking(0.6).foregroundStyle(Palette.textTertiary).frame(width: 120, alignment: .trailing)
                Text("CPU").font(.auraEyebrow).tracking(0.6).foregroundStyle(Palette.textTertiary).frame(width: 56, alignment: .trailing)
                Text("VERSION").font(.auraEyebrow).tracking(0.6).foregroundStyle(Palette.textTertiary).frame(width: 80, alignment: .trailing)
                Color.clear.frame(width: 96)
            }
            .padding(.horizontal, Space.md).padding(.vertical, Space.sm)
            Divider().overlay(Palette.hairline)
            LazyVStack(spacing: 0) {
                ForEach(apps.filtered) { app in
                    AppRow(app: app) { uninstallTarget = app }
                    Divider().overlay(Palette.hairline.opacity(0.5))
                }
                if apps.filtered.isEmpty {
                    Text("No applications match this view.").font(.auraBody).foregroundStyle(Palette.textTertiary)
                        .frame(maxWidth: .infinity).padding(.vertical, Space.xl)
                }
            }
        }
        .padding(.vertical, Space.xs).glassCard()
    }

    private var startupSection: some View {
        VStack(alignment: .leading, spacing: Space.sm) {
            HStack(spacing: 7) {
                Image(systemName: "power.circle.fill").font(.system(size: 12)).foregroundStyle(Palette.textTertiary)
                Eyebrow("Startup Items")
                Spacer()
                AuraButton(title: "Open Login Items", icon: "gear", style: .secondary) {
                    if let url = URL(string: "x-apple.systempreferences:com.apple.LoginItems-Settings.extension") {
                        NSWorkspace.shared.open(url)
                    }
                }
            }
            if apps.startupItems.isEmpty {
                Text(apps.loaded ? "No login items launch automatically." : "Loading…")
                    .font(.auraBody).foregroundStyle(Palette.textTertiary)
            } else {
                ForEach(apps.startupItems) { item in
                    HStack(spacing: 8) {
                        Image(systemName: "arrow.right.circle").font(.system(size: 11)).foregroundStyle(Palette.textTertiary)
                        Text(item.url.lastPathComponent).font(.auraBody).foregroundStyle(Palette.textPrimary).lineLimit(1)
                        Spacer()
                        Text("launches at login").font(.auraCaption).foregroundStyle(Palette.textTertiary)
                    }
                    .frame(height: 28)
                }
            }
        }
        .padding(Space.md).frame(maxWidth: .infinity, alignment: .leading).glassCard()
    }
}

// MARK: - App row

private struct AppRow: View {
    let app: AppEntry
    let onUninstall: () -> Void
    @State private var icon: NSImage?
    @State private var hover = false

    var body: some View {
        HStack(spacing: Space.sm) {
            iconView.frame(width: 22, height: 22)
            VStack(alignment: .leading, spacing: 1) {
                Text(app.name).font(.auraBody).foregroundStyle(Palette.textPrimary).lineLimit(1)
                if let id = app.bundleID {
                    Text(id).font(.auraMonoSm).foregroundStyle(Palette.textTertiary).lineLimit(1).truncationMode(.middle)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Text(app.displaySize).font(.auraMono).foregroundStyle(Palette.textPrimary).frame(width: 80 - 18, alignment: .trailing)
            Text(lastOpened).font(.auraMonoSm).foregroundStyle(idleColor).frame(width: 120, alignment: .trailing)
            Text(app.cpu > 0.1 ? String(format: "%.1f%%", app.cpu) : "—")
                .font(.auraMono).foregroundStyle(app.cpu > 20 ? Palette.warning : Palette.textSecondary)
                .frame(width: 56, alignment: .trailing)
            Text(app.version).font(.auraMonoSm).foregroundStyle(Palette.textSecondary).frame(width: 80, alignment: .trailing).lineLimit(1)
            Button(action: onUninstall) {
                Text("Uninstall").font(.auraCallout).fontWeight(.semibold)
                    .padding(.horizontal, 12).padding(.vertical, 6)
                    .foregroundStyle(hover ? Palette.danger : Palette.textSecondary)
                    .overlay(Capsule().strokeBorder(hover ? Palette.danger.opacity(0.5) : Palette.hairline, lineWidth: 1))
            }
            .buttonStyle(.plain).frame(width: 96, alignment: .trailing)
        }
        .padding(.horizontal, Space.md)
        .frame(height: Layout.rowHeight)
        .background(hover ? AnyShapeStyle(Palette.surfaceHi) : AnyShapeStyle(Color.clear))
        .onHover { hover = $0 }
        .task(id: app.id) { icon = NSWorkspace.shared.icon(forFile: app.url.path) }
    }

    @ViewBuilder private var iconView: some View {
        if let icon { Image(nsImage: icon).resizable().interpolation(.high).aspectRatio(contentMode: .fit) }
        else { RoundedRectangle(cornerRadius: 5).fill(Palette.surfaceHi) }
    }
    private var lastOpened: String { app.lastUsed == nil ? "never" : app.lastUsedString }
    private var idleColor: Color {
        guard let d = app.daysSinceUsed else { return Palette.warning }
        return d >= 90 ? Palette.warning : Palette.textSecondary
    }
}

// MARK: - Segmented pill

struct SegPill: View {
    let title: String
    let active: Bool
    let action: () -> Void
    @State private var hover = false
    var body: some View {
        Button(action: action) {
            Text(title).font(.auraCallout).fontWeight(active ? .semibold : .medium)
                .foregroundStyle(active ? Palette.bgBase : (hover ? Palette.textPrimary : Palette.textSecondary))
                .padding(.horizontal, Space.sm).padding(.vertical, 6)
                .background(active ? AnyShapeStyle(Gradients.accentTeal) : AnyShapeStyle(hover ? Palette.glassFillHi : Palette.glassFill), in: Capsule())
        }
        .buttonStyle(.plain).onHover { hover = $0 }
    }
}
