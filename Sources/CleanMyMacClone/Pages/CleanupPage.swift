import SwiftUI

struct CleanupPage: View {
    @ObservedObject var scanner: ScannerViewModel
    @Binding var search: String
    @State private var selectedKind: JunkCategoryKind?
    @State private var showConfirm = false

    private let kinds = ScannerViewModel.cleanupKinds
    private let grid = [GridItem(.adaptive(minimum: 220), spacing: Space.md)]

    private var tableKinds: [JunkCategoryKind] { selectedKind.map { [$0] } ?? kinds }
    private var hasResults: Bool { scanner.hasResults(in: kinds) }
    private var selectedCount: Int { scanner.categories(in: kinds).reduce(0) { $0 + $1.selectedCount } }
    private var hasReview: Bool {
        scanner.categories(in: kinds).contains { $0.selectedItems.contains { $0.safety == .review } }
    }
    private var completed: Int { scanner.categories(in: kinds).filter { $0.scanComplete }.count }

    var body: some View {
        PageScroll {
            header
            summary
            SectionTitle("Categories") {
                if selectedKind != nil {
                    AuraButton(title: "Show all", style: .secondary) { selectedKind = nil }
                }
            }
            LazyVGrid(columns: grid, spacing: Space.md) {
                ForEach(kinds, id: \.self) { kind in
                    if let cat = scanner.category(kind) {
                        ScanCategoryCard(category: cat, fraction: fraction(cat), selected: selectedKind == kind) {
                            withAnimation(.easeOut(duration: 0.15)) {
                                selectedKind = (selectedKind == kind) ? nil : kind
                            }
                        }
                    }
                }
            }
            if hasResults || scanner.isScanning {
                SectionTitle(selectedKind?.rawValue ?? "All Results")
                ResultsTable(scanner: scanner, kinds: tableKinds, search: $search)
            }
        }
        .sheet(isPresented: $showConfirm) {
            ConfirmCleanSheet(count: selectedCount, sizeText: scanner.display(scanner.selectedBytes(in: kinds)),
                              hasReview: hasReview, permanentEmpty: false,
                              onConfirm: {
                                  showConfirm = false
                                  Task { await scanner.cleanAndSummarize(kinds: kinds, title: "Cleanup") }
                              }, onCancel: { showConfirm = false })
        }
    }

    private var header: some View {
        SectionTitle("Smart Cleanup") {
            HStack(spacing: Space.sm) {
                if scanner.isScanning {
                    AuraButton(title: "Cancel", icon: "xmark", style: .secondary) { scanner.cancelScan() }
                } else {
                    AuraButton(title: hasResults ? "Rescan" : "Scan", icon: "arrow.clockwise", style: .secondary) {
                        scanner.beginScan(kinds: kinds)
                    }
                }
                AuraButton(title: "Clean \(scanner.display(scanner.selectedBytes(in: kinds)))",
                           icon: "trash", style: .primary) { showConfirm = true }
                    .opacity(selectedCount == 0 ? 0.5 : 1)
                    .disabled(selectedCount == 0)
            }
        }
    }

    private var summary: some View {
        let cards = [GridItem(.adaptive(minimum: 200), spacing: Space.md)]
        return LazyVGrid(columns: cards, spacing: Space.md) {
            StatCard(label: "Reclaimable", value: scanner.display(scanner.selectedBytes(in: kinds)), accent: Palette.teal)
            StatCard(label: "Items Found", value: "\(scanner.itemCount(in: kinds))")
            StatCard(label: "Categories Scanned", value: "\(completed)", unit: "/ \(kinds.count)")
            StatCard(label: "Last Scan", value: lastScanText)
        }
    }

    private var lastScanText: String {
        guard let d = scanner.lastScanDate else { return "—" }
        let f = RelativeDateTimeFormatter(); f.unitsStyle = .abbreviated
        return f.localizedString(for: d, relativeTo: Date())
    }

    private func fraction(_ cat: JunkCategory) -> Double {
        let maxFound = max(scanner.categories(in: kinds).map { $0.totalSize }.max() ?? 1, 1)
        return Double(cat.totalSize) / Double(maxFound)
    }
}

// MARK: - Category scan card

struct ScanCategoryCard: View {
    let category: JunkCategory
    let fraction: Double
    let selected: Bool
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            HoverCard {
                VStack(alignment: .leading, spacing: Space.sm) {
                    HStack(spacing: Space.sm) {
                        ZStack {
                            RoundedRectangle(cornerRadius: 8, style: .continuous).fill(category.kind.tint.opacity(0.14))
                            Image(systemName: category.kind.symbolName)
                                .font(.system(size: 14, weight: .semibold)).foregroundStyle(category.kind.tint)
                        }
                        .frame(width: 30, height: 30)
                        Text(category.kind.rawValue).font(.auraHeadline).foregroundStyle(Palette.textPrimary)
                            .lineLimit(1)
                        Spacer(minLength: 4)
                        if category.isScanning {
                            StatusBadge(text: "Scanning", tint: Palette.teal, pulsing: true)
                        } else if category.scanComplete {
                            Text(category.displayTotalSize).font(.auraStat).foregroundStyle(Palette.textPrimary)
                        } else {
                            Text("—").font(.auraStat).foregroundStyle(Palette.textTertiary)
                        }
                    }

                    if category.isScanning {
                        SkeletonBlock().frame(height: 6)
                    } else {
                        UsageBar(fraction: category.scanComplete ? fraction : 0, tint: category.kind.tint)
                    }

                    HStack {
                        Text(category.scanComplete ? "\(category.items.count) items" : category.kind.subtitle)
                            .font(.auraCaption).foregroundStyle(Palette.textTertiary).lineLimit(1)
                        Spacer()
                        SafetyBadgeView(level: category.kind.safety)
                    }
                }
            }
            .overlay(
                RoundedRectangle(cornerRadius: Radius.card, style: .continuous)
                    .strokeBorder(Palette.teal.opacity(selected ? 0.5 : 0), lineWidth: 1.5)
            )
        }
        .buttonStyle(.plain)
    }
}
