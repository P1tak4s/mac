import SwiftUI
import AppKit

/// Shows every file an app left behind, grouped by type, and removes the app plus
/// the user's selected leftovers together — always to the Trash.
struct AppUninstallSheet: View {
    let app: JunkItem
    @ObservedObject var vm: ScannerViewModel
    let onClose: () -> Void

    @State private var plan: UninstallPlan?
    @State private var loading = true
    @State private var working = false
    @State private var appIcon: NSImage?

    private let accent = Color(red: 0.42, green: 0.62, blue: 1.00)

    var body: some View {
        VStack(spacing: 0) {
            headerBar
            Divider().overlay(Color.white.opacity(0.1))

            if loading {
                loadingView
            } else if let plan, !plan.leftovers.isEmpty {
                content(plan)
            } else {
                emptyView
            }

            Divider().overlay(Color.white.opacity(0.1))
            footer
        }
        .frame(width: 560, height: 580)
        .background(uninstallBackground)
        .task {
            appIcon = NSWorkspace.shared.icon(forFile: app.url.path)
            plan = await AppUninstaller.shared.plan(forApp: app.url, bundleID: app.bundleID)
            loading = false
        }
    }

    // MARK: Header

    private var headerBar: some View {
        HStack(spacing: 14) {
            iconView.frame(width: 52, height: 52)
            VStack(alignment: .leading, spacing: 3) {
                Text(app.url.deletingPathExtension().lastPathComponent)
                    .font(.system(size: 19, weight: .bold))
                    .foregroundStyle(.white)
                Text(app.bundleID ?? "Unknown bundle identifier")
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundStyle(.white.opacity(0.55))
            }
            Spacer()
            SafetyPill(level: .review)
        }
        .padding(20)
    }

    @ViewBuilder
    private var iconView: some View {
        if let appIcon {
            Image(nsImage: appIcon).resizable().interpolation(.high).aspectRatio(contentMode: .fit)
        } else {
            RoundedRectangle(cornerRadius: 10).fill(Color.white.opacity(0.1))
        }
    }

    // MARK: States

    private var loadingView: some View {
        VStack(spacing: 14) {
            ProgressView().controlSize(.large).tint(.white)
            Text("Finding related files…")
                .font(.system(size: 13)).foregroundStyle(.white.opacity(0.7))
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var emptyView: some View {
        VStack(spacing: 12) {
            Image(systemName: "checkmark.seal.fill")
                .font(.system(size: 40)).foregroundStyle(accent)
            Text("No related files found.")
                .font(.system(size: 15, weight: .semibold)).foregroundStyle(.white)
            Text("Only the application bundle will be moved to the Trash.")
                .font(.system(size: 12)).foregroundStyle(.white.opacity(0.65))
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func content(_ plan: UninstallPlan) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Text("These items will move to the Trash. Untick anything you'd like to keep.")
                    .font(.system(size: 12))
                    .foregroundStyle(.white.opacity(0.7))
                    .padding(.top, 4)

                ForEach(plan.grouped, id: \.group) { group, items in
                    groupSection(group, items)
                }
            }
            .padding(20)
        }
    }

    private func groupSection(_ group: AppLeftover.Group, _ items: [AppLeftover]) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Image(systemName: group.symbol)
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(accent)
                Text(group.rawValue.uppercased())
                    .font(.system(size: 11, weight: .bold)).tracking(1)
                    .foregroundStyle(.white.opacity(0.6))
                Spacer()
                Text(groupSize(items))
                    .font(.system(size: 11, weight: .medium, design: .monospaced))
                    .foregroundStyle(.white.opacity(0.5))
            }

            VStack(spacing: 0) {
                ForEach(items) { item in
                    leftoverRow(item)
                    if item.id != items.last?.id {
                        Divider().overlay(Color.white.opacity(0.06))
                    }
                }
            }
            .background(GlassCardBackground(cornerRadius: 12))
        }
    }

    private func leftoverRow(_ item: AppLeftover) -> some View {
        let isAppBundle = item.group == .app
        return HStack(spacing: 10) {
            Button {
                toggle(item)
            } label: {
                Image(systemName: item.selected ? "checkmark.square.fill" : "square")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(item.selected ? accent : .white.opacity(0.45))
            }
            .buttonStyle(.plain)
            .disabled(isAppBundle)            // the app itself is always removed
            .opacity(isAppBundle ? 0.6 : 1)

            VStack(alignment: .leading, spacing: 1) {
                Text(item.url.lastPathComponent)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(.white)
                    .lineLimit(1).truncationMode(.middle)
                Text(prettyParent(item.url))
                    .font(.system(size: 10))
                    .foregroundStyle(.white.opacity(0.4))
                    .lineLimit(1).truncationMode(.middle)
            }
            Spacer()
            Text(item.displaySize)
                .font(.system(size: 11, weight: .medium, design: .monospaced))
                .foregroundStyle(.white.opacity(0.7))
            Button {
                NSWorkspace.shared.activateFileViewerSelecting([item.url])
            } label: {
                Image(systemName: "arrow.up.right.square").font(.system(size: 12))
                    .foregroundStyle(.white.opacity(0.55))
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 12).padding(.vertical, 8)
    }

    // MARK: Footer

    private var footer: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text("Removable")
                    .font(.system(size: 10, weight: .bold)).tracking(1)
                    .foregroundStyle(.white.opacity(0.55))
                Text(plan?.displayTotalSize ?? "—")
                    .font(.system(size: 22, weight: .bold, design: .rounded))
                    .foregroundStyle(accent)
            }
            Spacer()
            PillButton(title: "Cancel") { onClose() }
            Button(action: runUninstall) {
                HStack(spacing: 7) {
                    if working { ProgressView().controlSize(.small).tint(.black) }
                    else { Image(systemName: "trash.fill") }
                    Text(working ? "Removing…" : "Uninstall")
                }
                .font(.system(size: 14, weight: .bold))
                .padding(.horizontal, 22).padding(.vertical, 11)
                .background(accent, in: Capsule())
                .foregroundStyle(.black)
            }
            .buttonStyle(.plain)
            .disabled(working || loading || plan == nil)
        }
        .padding(20)
    }

    // MARK: Actions

    private func toggle(_ item: AppLeftover) {
        guard let idx = plan?.leftovers.firstIndex(where: { $0.id == item.id }) else { return }
        plan?.leftovers[idx].selected.toggle()
    }

    private func runUninstall() {
        guard let plan else { return }
        working = true
        Task {
            let before = DiskInfo.current()
            let result = await AppUninstaller.shared.uninstall(plan)
            let after = DiskInfo.current()
            await MainActor.run {
                vm.recordUninstall(result, appURL: app.url, appName: plan.appName, before: before, after: after)
                working = false
                onClose()
                // Show the summary once this sheet has finished dismissing.
                if vm.hasPendingOutcome {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) {
                        vm.showCleanSummary = true
                    }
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

    private var uninstallBackground: some View {
        ZStack {
            Color(red: 0.08, green: 0.09, blue: 0.14)
            LinearGradient(colors: [accent.opacity(0.14), .clear],
                           startPoint: .top, endPoint: .bottom)
        }
        .ignoresSafeArea()
    }
}
