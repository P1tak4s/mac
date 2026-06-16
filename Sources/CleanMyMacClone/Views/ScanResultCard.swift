import SwiftUI
import AppKit

/// How the expanded file list is ordered. Applies to the on-screen list only —
/// selection and the underlying model are untouched.
enum FileSortMode: String, CaseIterable, Identifiable {
    case size, date, type, name
    var id: String { rawValue }
    var label: String {
        switch self {
        case .size: return "Size"
        case .date: return "Date"
        case .type: return "Type"
        case .name: return "Name"
        }
    }
    var symbol: String {
        switch self {
        case .size: return "arrow.down.right.circle"
        case .date: return "calendar"
        case .type: return "tag"
        case .name: return "textformat"
        }
    }
}

struct ScanResultCard: View {
    @Binding var category: JunkCategory
    @ObservedObject var vm: ScannerViewModel
    @State private var expanded = false
    @State private var showConfirm = false
    @State private var uninstallTarget: JunkItem?
    @State private var sortMode: FileSortMode = .size

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
            if expanded && !category.items.isEmpty {
                Divider().overlay(Color.white.opacity(0.08))
                if !category.kind.isReadOnly {
                    selectAllRow
                    Divider().overlay(Color.white.opacity(0.08))
                }
                fileList
            }
        }
        .background(cardBackground)
        .overlay(
            RoundedRectangle(cornerRadius: 18)
                .stroke(
                    LinearGradient(
                        colors: [Color.white.opacity(0.18), Color.white.opacity(0.05)],
                        startPoint: .topLeading, endPoint: .bottomTrailing
                    ),
                    lineWidth: 1
                )
        )
        .shadow(color: .black.opacity(0.18), radius: 14, y: 6)
        .animation(.easeInOut(duration: 0.18), value: expanded)
        .confirmationDialog(
            confirmTitle,
            isPresented: $showConfirm,
            titleVisibility: .visible
        ) {
            Button(confirmButtonLabel, role: .destructive) {
                Task { await vm.cleanAndSummarize(category: category.kind) }
            }
            Button("Cancel", role: .cancel) { }
        } message: {
            Text(deletionPreview())
        }
        .sheet(item: $uninstallTarget) { app in
            AppUninstallSheet(app: app, vm: vm) { uninstallTarget = nil }
        }
        .onChange(of: sortMode) { _ in
            withAnimation(.easeInOut(duration: 0.2)) { sortItems() }
        }
    }

    // MARK: Card chrome

    private var cardBackground: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 18)
                .fill(Color.white.opacity(0.06))
            HStack {
                Rectangle()
                    .fill(
                        LinearGradient(
                            colors: [category.kind.tint.opacity(0.7), category.kind.tint.opacity(0.0)],
                            startPoint: .leading, endPoint: .trailing
                        )
                    )
                    .frame(width: 120)
                    .blur(radius: 26)
                Spacer()
            }
            .clipShape(RoundedRectangle(cornerRadius: 18))
        }
    }

    // MARK: Header row

    private var header: some View {
        HStack(spacing: 14) {
            ZStack {
                Circle().fill(category.kind.tint.opacity(0.18))
                Circle().stroke(category.kind.tint.opacity(0.5), lineWidth: 1)
                Image(systemName: category.kind.symbolName)
                    .font(.system(size: 19, weight: .semibold))
                    .foregroundStyle(category.kind.tint)
            }
            .frame(width: 48, height: 48)

            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 8) {
                    Text(category.kind.rawValue)
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(.white)
                    if !category.kind.isReadOnly {
                        SafetyPill(level: category.kind.safety)
                    }
                }
                Text(category.isScanning ? "Scanning…" : category.kind.subtitle)
                    .font(.system(size: 12))
                    .foregroundStyle(.white.opacity(0.6))
                    .fixedSize(horizontal: false, vertical: true)
            }

            Spacer(minLength: 12)

            if category.isScanning {
                ProgressView().controlSize(.small).tint(.white)
            } else if category.kind.isReadOnly {
                readOnlyTrailing
            } else {
                cleanableTrailing
            }
        }
        .padding(18)
    }

    private var readOnlyTrailing: some View {
        HStack(spacing: 10) {
            VStack(alignment: .trailing, spacing: 2) {
                Text("\(category.items.count)")
                    .font(.system(size: 22, weight: .bold, design: .rounded))
                    .foregroundStyle(category.kind.tint)
                Text(category.items.count == 1 ? "item" : "items")
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(.white.opacity(0.5))
            }
            reviewButton
            if let settingsURL = category.kind.settingsURL {
                PillButton(title: "Open Settings", systemImage: "gear", filled: true, tint: category.kind.tint) {
                    NSWorkspace.shared.open(settingsURL)
                }
            }
        }
    }

    private var cleanableTrailing: some View {
        HStack(spacing: 10) {
            VStack(alignment: .trailing, spacing: 2) {
                Text(category.displaySelectedSize)
                    .font(.system(size: 18, weight: .bold, design: .rounded))
                    .foregroundStyle(category.selectedCount > 0 ? .yellow : .white.opacity(0.55))
                    .contentTransition(.numericText())
                Text("\(category.selectedCount) of \(category.items.count) selected")
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(.white.opacity(0.5))
            }
            .frame(minWidth: 116, alignment: .trailing)

            reviewButton

            Button { showConfirm = true } label: {
                Text("Clean")
                    .font(.system(size: 12, weight: .bold))
                    .padding(.horizontal, 20).padding(.vertical, 8)
                    .background(cleanBg)
                    .foregroundStyle(category.selectedCount == 0 ? .white.opacity(0.4) : .black)
                    .clipShape(Capsule())
                    .shadow(color: category.selectedCount > 0 ? .yellow.opacity(0.3) : .clear, radius: 6, y: 1)
            }
            .buttonStyle(.plain)
            .disabled(category.selectedCount == 0)
        }
    }

    private var reviewButton: some View {
        Button {
            withAnimation(.easeInOut(duration: 0.18)) { expanded.toggle() }
        } label: {
            HStack(spacing: 5) {
                Text(expanded ? "Hide" : "Review")
                Image(systemName: expanded ? "chevron.up" : "chevron.down")
                    .font(.system(size: 10, weight: .bold))
            }
            .font(.system(size: 12, weight: .medium))
            .padding(.horizontal, 14).padding(.vertical, 8)
            .background(.white.opacity(0.14))
            .foregroundStyle(.white)
            .clipShape(Capsule())
        }
        .buttonStyle(.plain)
        .disabled(category.items.isEmpty)
        .opacity(category.items.isEmpty ? 0.4 : 1)
    }

    @ViewBuilder
    private var cleanBg: some View {
        if category.selectedCount == 0 {
            Color.white.opacity(0.08)
        } else {
            LinearGradient(
                colors: [.yellow, Color(red: 1, green: 0.78, blue: 0.18)],
                startPoint: .top, endPoint: .bottom
            )
        }
    }

    // MARK: Select-all row

    private var selectAllRow: some View {
        HStack(spacing: 12) {
            Button {
                vm.setSelection(in: category.kind, to: !category.allSelected)
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: checkboxSymbol)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(category.allSelected ? category.kind.tint : .white.opacity(0.55))
                    Text(category.allSelected ? "Deselect all" : "Select all")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(.white.opacity(0.85))
                }
            }
            .buttonStyle(.plain)

            if category.kind.safety == .review {
                Text("Nothing here is selected automatically — tick only what you want to remove.")
                    .font(.system(size: 11))
                    .foregroundStyle(.white.opacity(0.5))
                    .lineLimit(1)
            }

            Spacer()

            if category.items.count > 1 { sortMenu }

            Text("\(category.items.count) item\(category.items.count == 1 ? "" : "s") · \(category.displayTotalSize) total")
                .font(.system(size: 11))
                .foregroundStyle(.white.opacity(0.5))
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 10)
        .background(Color.black.opacity(0.15))
    }

    private var sortMenu: some View {
        Menu {
            ForEach(FileSortMode.allCases) { mode in
                Button {
                    sortMode = mode
                } label: {
                    Label(mode.label, systemImage: sortMode == mode ? "checkmark" : mode.symbol)
                }
            }
        } label: {
            HStack(spacing: 5) {
                Image(systemName: "arrow.up.arrow.down")
                Text("Sort: \(sortMode.label)")
            }
            .font(.system(size: 11, weight: .medium))
            .foregroundStyle(.white.opacity(0.8))
            .padding(.horizontal, 10).padding(.vertical, 5)
            .background(.white.opacity(0.12), in: Capsule())
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .fixedSize()
    }

    /// Reorder the on-screen list. Selection rides along with each item, so it is
    /// preserved across sorts.
    private func sortItems() {
        switch sortMode {
        case .size:
            category.items.sort { $0.size > $1.size }
        case .date:
            category.items.sort { ($0.lastUsed ?? .distantPast) > ($1.lastUsed ?? .distantPast) }
        case .name:
            category.items.sort {
                $0.url.lastPathComponent.localizedCaseInsensitiveCompare($1.url.lastPathComponent) == .orderedAscending
            }
        case .type:
            category.items.sort {
                let a = $0.fileKind?.rawValue ?? "zzz"
                let b = $1.fileKind?.rawValue ?? "zzz"
                return a == b ? $0.size > $1.size : a < b
            }
        }
    }

    private var checkboxSymbol: String {
        if category.allSelected { return "checkmark.square.fill" }
        if category.noneSelected { return "square" }
        return "minus.square.fill"
    }

    // MARK: File list

    private var fileList: some View {
        LazyVStack(spacing: 0) {
            ForEach($category.items) { $item in
                FileRow(
                    item: $item,
                    tint: category.kind.tint,
                    readOnly: category.kind.isReadOnly,
                    onUninstall: category.kind.supportsUninstall ? { uninstallTarget = item } : nil
                )
                Divider().overlay(Color.white.opacity(0.05))
            }
        }
    }

    // MARK: Confirmation copy

    private var confirmTitle: String {
        let count = category.selectedCount
        let size = category.displaySelectedSize
        if category.kind.usesSimctl {
            return "Delete \(count) simulator runtime\(count == 1 ? "" : "s") (\(size))?"
        } else if category.kind.permanentDelete {
            return "Permanently delete \(count) item\(count == 1 ? "" : "s") (\(size))?"
        } else {
            return "Move \(count) item\(count == 1 ? "" : "s") (\(size)) to Trash?"
        }
    }

    private var confirmButtonLabel: String {
        if category.kind.usesSimctl { return "Delete Runtimes" }
        return category.kind.permanentDelete ? "Empty Trash Bins" : "Move to Trash"
    }

    private func deletionPreview() -> String {
        let selected = category.selectedItems
        let names = selected.prefix(10).map { $0.url.path }.joined(separator: "\n")
        if selected.count > 10 {
            return names + "\n…and \(selected.count - 10) more"
        }
        return names
    }
}

// MARK: File row

private struct FileRow: View {
    @Binding var item: JunkItem
    let tint: Color
    let readOnly: Bool
    var onUninstall: (() -> Void)? = nil
    @State private var icon: NSImage?
    @State private var hover = false

    var body: some View {
        HStack(spacing: 12) {
            if !readOnly {
                Button { item.selected.toggle() } label: {
                    Image(systemName: item.selected ? "checkmark.square.fill" : "square")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(item.selected ? tint : .white.opacity(0.45))
                }
                .buttonStyle(.plain)
            }

            iconView.frame(width: 28, height: 28)

            VStack(alignment: .leading, spacing: 2) {
                Text(item.url.lastPathComponent)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle((readOnly || item.selected) ? .white : .white.opacity(0.55))
                    .lineLimit(1).truncationMode(.middle)
                Text(item.detail ?? prettyPath)
                    .font(.system(size: 10))
                    .foregroundStyle(.white.opacity(0.42))
                    .lineLimit(1).truncationMode(.middle)
            }

            Spacer()

            if item.size > 0 {
                Text(item.displaySize)
                    .font(.system(size: 12, weight: .medium, design: .monospaced))
                    .foregroundStyle((readOnly || item.selected) ? .white.opacity(0.85) : .white.opacity(0.4))
            }

            if let onUninstall {
                Button(action: onUninstall) {
                    Text("Uninstall…")
                        .font(.system(size: 11, weight: .semibold))
                        .padding(.horizontal, 11).padding(.vertical, 6)
                        .background(tint.opacity(0.20), in: Capsule())
                        .overlay(Capsule().stroke(tint.opacity(0.45), lineWidth: 0.8))
                        .foregroundStyle(.white)
                }
                .buttonStyle(.plain)
                .help("Show all related files and remove them together")
            }

            Button {
                NSWorkspace.shared.activateFileViewerSelecting([item.url])
            } label: {
                Image(systemName: "arrow.up.right.square")
                    .font(.system(size: 14))
                    .foregroundStyle(.white.opacity(0.6))
            }
            .buttonStyle(.plain)
            .help("Reveal in Finder")
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 9)
        .background(hover ? Color.white.opacity(0.05) : Color.clear)
        .contentShape(Rectangle())
        .onTapGesture { if !readOnly { item.selected.toggle() } }
        .onHover { hover = $0 }
        .task(id: item.id) {
            icon = NSWorkspace.shared.icon(forFile: item.url.path)
        }
    }

    @ViewBuilder
    private var iconView: some View {
        if let icon {
            Image(nsImage: icon)
                .resizable()
                .interpolation(.high)
                .aspectRatio(contentMode: .fit)
        } else {
            RoundedRectangle(cornerRadius: 5)
                .fill(Color.white.opacity(0.08))
        }
    }

    private var prettyPath: String {
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        let parent = item.url.deletingLastPathComponent().path
        return parent.replacingOccurrences(of: home, with: "~")
    }
}
