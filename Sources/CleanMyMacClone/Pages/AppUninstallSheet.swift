import SwiftUI
import AppKit

/// Shows everything an app would leave behind, grouped by type, before removal.
struct AppUninstallSheet: View {
    let app: AppEntry
    @ObservedObject var apps: AppsViewModel
    @ObservedObject var scanner: ScannerViewModel
    let onClose: () -> Void

    @State private var plan: UninstallPlan?
    @State private var loading = true
    @State private var working = false
    @State private var icon: NSImage?

    var body: some View {
        VStack(spacing: 0) {
            headerBar
            Divider().overlay(Palette.hairline)
            content
            Divider().overlay(Palette.hairline)
            footer
        }
        .frame(width: 560, height: 600)
        .background(AuraBackground())
        .task {
            icon = NSWorkspace.shared.icon(forFile: app.url.path)
            plan = await apps.plan(for: app)
            loading = false
        }
    }

    private var headerBar: some View {
        HStack(spacing: Space.md) {
            iconView.frame(width: 48, height: 48)
            VStack(alignment: .leading, spacing: 2) {
                Text(app.name).font(.auraTitle).foregroundStyle(Palette.textPrimary)
                Text(app.bundleID ?? "Unknown bundle id").font(.auraMonoSm).foregroundStyle(Palette.textTertiary)
            }
            Spacer()
            StatusBadge(text: "Review", tint: Palette.warning)
        }
        .padding(Space.lg)
    }

    @ViewBuilder private var content: some View {
        if loading {
            VStack(alignment: .leading, spacing: Space.sm) {
                Text("Finding related files…").font(.auraCaption).foregroundStyle(Palette.textTertiary)
                ForEach(0..<5, id: \.self) { _ in SkeletonBlock().frame(height: 40) }
            }
            .padding(Space.lg).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        } else if let plan {
            ScrollView {
                VStack(alignment: .leading, spacing: Space.md) {
                    Text("These items move to the Trash. Untick anything you want to keep.")
                        .font(.auraCaption).foregroundStyle(Palette.textSecondary)
                    ForEach(plan.grouped, id: \.group) { group, items in
                        groupSection(group, items)
                    }
                }
                .padding(Space.lg)
            }
        }
    }

    private func groupSection(_ group: AppLeftover.Group, _ items: [AppLeftover]) -> some View {
        VStack(alignment: .leading, spacing: Space.xs) {
            HStack(spacing: 7) {
                Image(systemName: group.symbol).font(.system(size: 11, weight: .bold)).foregroundStyle(Palette.teal)
                Eyebrow(group.rawValue)
                Spacer()
                Text(groupSize(items)).font(.auraMonoSm).foregroundStyle(Palette.textTertiary)
            }
            VStack(spacing: 0) {
                ForEach(items) { item in
                    leftoverRow(item, isApp: group == .app)
                    if item.id != items.last?.id { Divider().overlay(Palette.hairline.opacity(0.5)) }
                }
            }
            .padding(.vertical, Space.xxs).glassCard(cornerRadius: Radius.chip)
        }
    }

    private func leftoverRow(_ item: AppLeftover, isApp: Bool) -> some View {
        HStack(spacing: Space.sm) {
            Button { toggle(item) } label: {
                Image(systemName: item.selected ? "checkmark.square.fill" : "square")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(item.selected ? Palette.teal : Palette.textTertiary)
            }
            .buttonStyle(.plain).disabled(isApp).opacity(isApp ? 0.6 : 1)
            VStack(alignment: .leading, spacing: 1) {
                Text(item.url.lastPathComponent).font(.auraBody).foregroundStyle(Palette.textPrimary).lineLimit(1).truncationMode(.middle)
                Text(prettyParent(item.url)).font(.auraMonoSm).foregroundStyle(Palette.textTertiary).lineLimit(1).truncationMode(.middle)
            }
            Spacer()
            Text(item.displaySize).font(.auraMono).foregroundStyle(Palette.textSecondary)
        }
        .padding(.horizontal, Space.sm).padding(.vertical, 7)
    }

    private var footer: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Eyebrow("Removable")
                Text(plan?.displayTotalSize ?? "—").font(.auraStat).foregroundStyle(Palette.teal)
            }
            Spacer()
            AuraButton(title: "Cancel", style: .secondary, action: onClose)
            Button(action: run) {
                HStack(spacing: 7) {
                    if working { ProgressView().controlSize(.small).tint(Palette.bgBase) }
                    else { Image(systemName: "trash.fill").font(.system(size: 12, weight: .bold)) }
                    Text(working ? "Removing…" : "Uninstall").font(.auraCallout).fontWeight(.semibold)
                }
                .padding(.horizontal, Space.md).padding(.vertical, 9)
                .background(Gradients.accentTeal, in: Capsule()).foregroundStyle(Palette.bgBase)
            }
            .buttonStyle(.plain).disabled(working || loading || plan == nil)
        }
        .padding(Space.lg)
    }

    @ViewBuilder private var iconView: some View {
        if let icon { Image(nsImage: icon).resizable().interpolation(.high).aspectRatio(contentMode: .fit) }
        else { RoundedRectangle(cornerRadius: 10).fill(Palette.surfaceHi) }
    }

    private func toggle(_ item: AppLeftover) {
        guard let idx = plan?.leftovers.firstIndex(where: { $0.id == item.id }) else { return }
        plan?.leftovers[idx].selected.toggle()
    }
    private func run() {
        guard let plan else { return }
        working = true
        Task {
            let before = DiskInfo.current()
            let result = await apps.uninstall(plan, appURL: app.url)
            let after = DiskInfo.current()
            await MainActor.run {
                scanner.recordUninstall(result, appURL: app.url, appName: plan.appName, before: before, after: after)
                working = false
                onClose()
                if scanner.hasPendingOutcome {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) { scanner.showCleanSummary = true }
                }
            }
        }
    }
    private func groupSize(_ items: [AppLeftover]) -> String {
        ByteCountFormatter.string(fromByteCount: items.reduce(0) { $0 + $1.size }, countStyle: .file)
    }
    private func prettyParent(_ url: URL) -> String {
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        return url.deletingLastPathComponent().path.replacingOccurrences(of: home, with: "~")
    }
}
