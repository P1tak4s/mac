import SwiftUI
import AppKit

enum FileSortMode: String, CaseIterable, Identifiable {
    case size, name, lastUsed, category
    var id: String { rawValue }
    var label: String {
        switch self {
        case .size: return "Size"; case .name: return "Name"
        case .lastUsed: return "Last Used"; case .category: return "Category"
        }
    }
}

/// A flattened scan row: which category it belongs to + the item.
struct TableRow: Identifiable {
    let kind: JunkCategoryKind
    let item: JunkItem
    var id: UUID { item.id }
}

/// Professional results table shared by Cleanup and Storage. Hairline dividers,
/// mono data columns, hover quick-actions, multi-select. No zebra striping.
struct ResultsTable: View {
    @ObservedObject var scanner: ScannerViewModel
    let kinds: [JunkCategoryKind]
    @Binding var search: String
    var maxRows: Int = 400

    @State private var sort: FileSortMode = .size
    @State private var ascending = false
    @State private var showHidden = true

    private var hiddenCount: Int {
        scanner.categories(in: kinds).flatMap { $0.items }.filter { $0.url.lastPathComponent.hasPrefix(".") }.count
    }

    private var rows: [TableRow] {
        var all = scanner.categories(in: kinds).flatMap { cat in
            cat.items.map { TableRow(kind: cat.kind, item: $0) }
        }
        if !showHidden {
            all = all.filter { !$0.item.url.lastPathComponent.hasPrefix(".") }
        }
        if !search.isEmpty {
            all = all.filter {
                $0.item.url.lastPathComponent.localizedCaseInsensitiveContains(search)
                || $0.item.url.path.localizedCaseInsensitiveContains(search)
            }
        }
        all.sort { a, b in
            let r: Bool
            switch sort {
            case .size: r = a.item.size > b.item.size
            case .name: r = a.item.url.lastPathComponent.localizedCaseInsensitiveCompare(b.item.url.lastPathComponent) == .orderedAscending
            case .lastUsed: r = (a.item.lastUsed ?? .distantPast) > (b.item.lastUsed ?? .distantPast)
            case .category: r = a.kind.rawValue < b.kind.rawValue
            }
            return ascending ? !r : r
        }
        return Array(all.prefix(maxRows))
    }

    var body: some View {
        VStack(spacing: 0) {
            tableBar
            Divider().overlay(Palette.hairline)
            header
            Divider().overlay(Palette.hairline)
            LazyVStack(spacing: 0) {
                ForEach(rows) { row in
                    ResultRow(row: row, scanner: scanner)
                    Divider().overlay(Palette.hairline.opacity(0.5))
                }
                if rows.isEmpty {
                    Text(search.isEmpty ? "No items in this view." : "No matches for \"\(search)\".")
                        .font(.auraBody).foregroundStyle(Palette.textTertiary)
                        .frame(maxWidth: .infinity).padding(.vertical, Space.xl)
                }
            }
        }
        .padding(.vertical, Space.xs)
        .glassCard()
    }

    private var tableBar: some View {
        HStack(spacing: Space.sm) {
            Text("\(rows.count) items").font(.auraCaption).foregroundStyle(Palette.textTertiary)
            Spacer()
            if hiddenCount > 0 {
                Button { showHidden.toggle() } label: {
                    HStack(spacing: 5) {
                        Image(systemName: showHidden ? "eye.fill" : "eye.slash.fill").font(.system(size: 10))
                        Text(showHidden ? "Hidden shown (\(hiddenCount))" : "Hidden files off")
                            .font(.auraCallout)
                    }
                    .foregroundStyle(showHidden ? Palette.textSecondary : Palette.textTertiary)
                    .padding(.horizontal, Space.sm).padding(.vertical, 5)
                    .background(Palette.glassFill, in: Capsule())
                }
                .buttonStyle(.plain)
                .help("Show or hide dot-files like .DS_Store in results")
            }
        }
        .padding(.horizontal, Space.md).padding(.vertical, Space.xs)
    }

    private var header: some View {
        HStack(spacing: Space.sm) {
            Color.clear.frame(width: 18)            // checkbox col
            Color.clear.frame(width: 18)            // icon col
            headerCell("NAME", .name).frame(maxWidth: .infinity, alignment: .leading)
            headerCell("CATEGORY", .category).frame(width: 120, alignment: .leading)
            Text("PATH").font(.auraEyebrow).tracking(0.6).foregroundStyle(Palette.textTertiary)
                .frame(width: 180, alignment: .leading)
            headerCell("SIZE", .size).frame(width: 78, alignment: .trailing)
            headerCell("LAST USED", .lastUsed).frame(width: 84, alignment: .trailing)
            Text("SAFETY").font(.auraEyebrow).tracking(0.6).foregroundStyle(Palette.textTertiary)
                .frame(width: 70, alignment: .leading)
            Color.clear.frame(width: 56)            // actions
        }
        .padding(.horizontal, Space.md).padding(.vertical, Space.sm)
    }

    private func headerCell(_ title: String, _ mode: FileSortMode) -> some View {
        Button {
            if sort == mode { ascending.toggle() } else { sort = mode; ascending = false }
        } label: {
            HStack(spacing: 3) {
                Text(title).font(.auraEyebrow).tracking(0.6)
                    .foregroundStyle(sort == mode ? Palette.textSecondary : Palette.textTertiary)
                if sort == mode {
                    Image(systemName: ascending ? "chevron.up" : "chevron.down")
                        .font(.system(size: 7, weight: .bold)).foregroundStyle(Palette.textSecondary)
                }
            }
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Row

private struct ResultRow: View {
    let row: TableRow
    @ObservedObject var scanner: ScannerViewModel
    @State private var icon: NSImage?
    @State private var hover = false

    private var item: JunkItem { row.item }

    var body: some View {
        HStack(spacing: Space.sm) {
            Button { scanner.setSelection(item: item.id, in: row.kind, to: !item.selected) } label: {
                Image(systemName: item.selected ? "checkmark.square.fill" : "square")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(item.selected ? Palette.teal : Palette.textTertiary)
            }
            .buttonStyle(.plain).frame(width: 18)

            iconView.frame(width: 18, height: 18)

            Text(item.url.lastPathComponent).font(.auraBody)
                .foregroundStyle(item.selected ? Palette.textPrimary : Palette.textSecondary)
                .lineLimit(1).truncationMode(.middle)
                .frame(maxWidth: .infinity, alignment: .leading)

            HStack(spacing: 5) {
                Circle().fill(row.kind.tint).frame(width: 6, height: 6)
                Text(row.kind.rawValue).font(.auraCaption).foregroundStyle(Palette.textSecondary).lineLimit(1)
            }
            .frame(width: 120, alignment: .leading)

            Text(prettyPath).font(.auraMonoSm).foregroundStyle(Palette.textTertiary)
                .lineLimit(1).truncationMode(.middle).frame(width: 180, alignment: .leading)

            Text(item.displaySize).font(.auraMono).foregroundStyle(Palette.textPrimary)
                .frame(width: 78, alignment: .trailing)

            Text(lastUsedShort).font(.auraMonoSm).foregroundStyle(Palette.textSecondary)
                .frame(width: 84, alignment: .trailing)

            SafetyBadgeView(level: item.safety).frame(width: 70, alignment: .leading)

            HStack(spacing: 2) {
                if hover {
                    GhostIconButton(systemName: "arrow.up.right.square", help: "Reveal in Finder") {
                        NSWorkspace.shared.activateFileViewerSelecting([item.url])
                    }
                    GhostIconButton(systemName: "trash", help: "Move to Trash") {
                        Task { await scanner.trashSingle(item, in: row.kind) }
                    }
                }
            }
            .frame(width: 56, alignment: .trailing)
        }
        .padding(.horizontal, Space.md)
        .frame(height: Layout.rowHeight)
        .background(rowBackground)
        .overlay(alignment: .leading) {
            if item.selected { Rectangle().fill(Palette.teal).frame(width: 2) }
        }
        .contentShape(Rectangle())
        .onTapGesture { scanner.setSelection(item: item.id, in: row.kind, to: !item.selected) }
        .onHover { hover = $0 }
        .task(id: item.id) { icon = NSWorkspace.shared.icon(forFile: item.url.path) }
    }

    @ViewBuilder private var rowBackground: some View {
        if item.selected {
            Palette.teal.opacity(0.08)
        } else if hover {
            RoundedRectangle(cornerRadius: Radius.chip, style: .continuous).fill(Palette.surfaceHi)
        } else {
            Color.clear
        }
    }

    @ViewBuilder private var iconView: some View {
        if let icon { Image(nsImage: icon).resizable().interpolation(.high).aspectRatio(contentMode: .fit) }
        else { RoundedRectangle(cornerRadius: 4).fill(Palette.surfaceHi) }
    }

    private var prettyPath: String {
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        return item.url.deletingLastPathComponent().path.replacingOccurrences(of: home, with: "~")
    }
    private var lastUsedShort: String {
        guard let d = item.lastUsed else { return "—" }
        let days = FileAnalyzer.daysSince(d) ?? 0
        if days < 1 { return "today" }
        if days < 30 { return "\(days)d" }
        if days < 365 { return "\(days / 30)mo" }
        return "\(days / 365)yr"
    }
}

// MARK: - Confirm clean modal (file count, space, risk)

struct ConfirmCleanSheet: View {
    let count: Int
    let sizeText: String
    let hasReview: Bool
    let permanentEmpty: Bool
    let onConfirm: () -> Void
    let onCancel: () -> Void

    private var riskTint: Color { hasReview ? Palette.warning : Palette.success }
    private var riskText: String { hasReview ? "Review" : "Low" }

    var body: some View {
        VStack(alignment: .leading, spacing: Space.lg) {
            HStack(spacing: Space.sm) {
                Image(systemName: permanentEmpty ? "trash.fill" : "trash")
                    .font(.system(size: 18)).foregroundStyle(Palette.teal)
                Text(permanentEmpty ? "Empty Selected Items?" : "Move Selected to Trash?")
                    .font(.auraTitle).foregroundStyle(Palette.textPrimary)
                Spacer()
            }

            HStack(spacing: Space.md) {
                metric("FILES", "\(count)")
                metric("SPACE", sizeText)
                metric("RISK", riskText, tint: riskTint)
            }

            HStack(alignment: .top, spacing: 8) {
                Image(systemName: "checkmark.shield.fill").font(.system(size: 12)).foregroundStyle(Palette.success)
                Text(permanentEmpty
                     ? "Trash bins are emptied permanently. Protected folders (Documents, Desktop, Photos, keychains…) are never touched."
                     : "Items move to the Trash so you can restore them. Protected folders and credentials are never touched.")
                    .font(.auraCaption).foregroundStyle(Palette.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(Space.sm)
            .background(Palette.success.opacity(0.08), in: RoundedRectangle(cornerRadius: Radius.chip, style: .continuous))

            HStack {
                Spacer()
                AuraButton(title: "Cancel", style: .secondary, action: onCancel)
                AuraButton(title: permanentEmpty ? "Empty Now" : "Move to Trash",
                           icon: "trash", style: .primary, action: onConfirm)
            }
        }
        .padding(Space.lg)
        .frame(width: 460)
        .background(AuraBackground())
    }

    private func metric(_ label: String, _ value: String, tint: Color = Palette.textPrimary) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Eyebrow(label)
            Text(value).font(.auraStat).foregroundStyle(tint)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(Space.sm)
        .glassCard(cornerRadius: Radius.chip)
    }
}
