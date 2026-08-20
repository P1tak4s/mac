import SwiftUI
import AppKit

struct ToolsPage: View {
    @ObservedObject var scanner: ScannerViewModel
    @Binding var route: AppRoute
    @State private var toast: String?
    @State private var showEmptyTrashConfirm = false
    @State private var trashCount = 0
    @State private var trashSize: Int64 = 0

    private let grid = [GridItem(.adaptive(minimum: 240), spacing: Space.md)]

    var body: some View {
        PageScroll {
            SectionTitle("Utilities") { EmptyView() }
            LazyVGrid(columns: grid, spacing: Space.md) {
                ForEach(tools) { tool in ToolCardView(tool: tool) }
            }
        }
        .overlay(alignment: .bottom) {
            if let toast {
                Text(toast).font(.auraCallout).foregroundStyle(Palette.textPrimary)
                    .padding(.horizontal, Space.md).padding(.vertical, Space.sm)
                    .glassCard(cornerRadius: Radius.pill)
                    .padding(.bottom, Space.lg)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .sheet(isPresented: $showEmptyTrashConfirm) {
            ConfirmCleanSheet(count: trashCount, sizeText: ByteCountFormatter.string(fromByteCount: trashSize, countStyle: .file),
                              hasReview: false, permanentEmpty: true,
                              onConfirm: {
                                  showEmptyTrashConfirm = false
                                  Task {
                                      let r = await Cleaner.shared.emptyHomeTrash()
                                      flash(r.removedCount == 0 ? "Trash is already empty." : "Removed \(r.removedCount) items (\(r.displayReclaimed)).")
                                  }
                              }, onCancel: { showEmptyTrashConfirm = false })
        }
    }

    private func flash(_ msg: String) {
        withAnimation(.spring(response: 0.4, dampingFraction: 0.85)) { toast = msg }
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.6) { withAnimation(.easeOut(duration: 0.3)) { toast = nil } }
    }

    private func confirmEmptyTrash() {
        Task {
            let trash = URL(fileURLWithPath: "\(FileManager.default.homeDirectoryForCurrentUser.path)/.Trash")
            trashCount = (try? FileManager.default.contentsOfDirectory(atPath: trash.path))?.count ?? 0
            trashSize = await Task.detached(priority: .userInitiated) {
                FileScanner.shared.directorySize(at: trash)
            }.value
            showEmptyTrashConfirm = true
        }
    }

    private var tools: [ToolItem] {
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        return [
            ToolItem(title: "Malware Scan", subtitle: "Check for known adware, malware and suspicious launch items.",
                     icon: "checkerboard.shield", tint: Palette.purple, featured: true) { route = .protection },
            ToolItem(title: "Storage Analyzer", subtitle: "Visualize what's using your disk and find clutter.",
                     icon: "chart.pie.fill", tint: Palette.teal) { route = .storage },
            ToolItem(title: "Empty Trash", subtitle: "Permanently remove everything in your Trash.",
                     icon: "trash.fill", tint: Palette.teal) { confirmEmptyTrash() },
            ToolItem(title: "Activity Monitor", subtitle: "Inspect live CPU, memory and energy use.",
                     icon: "waveform.path.ecg.rectangle.fill", tint: Palette.teal) {
                NSWorkspace.shared.open(URL(fileURLWithPath: "/System/Applications/Utilities/Activity Monitor.app")); flash("Opened Activity Monitor.")
            },
            ToolItem(title: "Disk Utility", subtitle: "Verify or repair disks and partitions.",
                     icon: "internaldrive.fill.badge.checkmark", tint: Palette.teal) {
                NSWorkspace.shared.open(URL(fileURLWithPath: "/System/Applications/Utilities/Disk Utility.app")); flash("Opened Disk Utility.")
            },
            ToolItem(title: "Reveal Downloads", subtitle: "Open your Downloads folder in Finder.",
                     icon: "arrow.down.circle.fill", tint: Palette.teal) {
                NSWorkspace.shared.open(URL(fileURLWithPath: "\(home)/Downloads")); flash("Downloads opened.")
            },
            ToolItem(title: "Reveal Caches", subtitle: "Browse ~/Library/Caches manually.",
                     icon: "folder.badge.gearshape", tint: Palette.teal) {
                NSWorkspace.shared.open(URL(fileURLWithPath: "\(home)/Library/Caches")); flash("Caches opened.")
            },
            ToolItem(title: "Startup Items", subtitle: "Manage what launches when you log in.",
                     icon: "power.circle.fill", tint: Palette.teal) {
                if let url = URL(string: "x-apple.systempreferences:com.apple.LoginItems-Settings.extension") { NSWorkspace.shared.open(url) }
                flash("Login Items opened in Settings.")
            },
            ToolItem(title: "Force Quit Manager", subtitle: "Bring up the macOS Force Quit dialog.",
                     icon: "xmark.octagon.fill", tint: Palette.teal) {
                let p = Process(); p.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
                p.arguments = ["-e", "tell application \"System Events\" to keystroke \"escape\" using {command down, option down}"]
                try? p.run(); flash("Force Quit requested.")
            },
        ]
    }
}

struct ToolItem: Identifiable {
    let id = UUID()
    let title: String
    let subtitle: String
    let icon: String
    let tint: Color
    var featured: Bool = false
    let action: () -> Void
}

private struct ToolCardView: View {
    let tool: ToolItem

    var body: some View {
        Button(action: tool.action) {
            HoverCard {
                VStack(alignment: .leading, spacing: Space.sm) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 11, style: .continuous).fill(tool.tint.opacity(0.14))
                        Image(systemName: tool.icon).font(.system(size: 17, weight: .semibold)).foregroundStyle(tool.tint)
                    }
                    .frame(width: 38, height: 38)
                    Text(tool.title).font(.auraHeadline).foregroundStyle(Palette.textPrimary)
                    Text(tool.subtitle).font(.auraCaption).foregroundStyle(Palette.textSecondary)
                        .fixedSize(horizontal: false, vertical: true).multilineTextAlignment(.leading)
                    if tool.featured { StatusBadge(text: "Security", tint: Palette.purple).padding(.top, 2) }
                }
            }
        }
        .buttonStyle(.plain)
    }
}
