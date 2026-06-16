import SwiftUI

struct StoragePage: View {
    @ObservedObject var scanner: ScannerViewModel
    @ObservedObject var overview: OverviewViewModel
    @Binding var search: String
    @State private var selectedKind: JunkCategoryKind?
    @State private var showConfirm = false

    private let kinds = ScannerViewModel.clutterKinds
    private let grid = [GridItem(.adaptive(minimum: 220), spacing: Space.md)]

    private var tableKinds: [JunkCategoryKind] { selectedKind.map { [$0] } ?? kinds }
    private var hasResults: Bool { scanner.hasResults(in: kinds) }
    private var selectedCount: Int { scanner.categories(in: kinds).reduce(0) { $0 + $1.selectedCount } }
    private var hasReview: Bool { true }   // clutter is always review-class

    var body: some View {
        PageScroll {
            header
            metrics
            SectionTitle("Scan for Clutter") {
                if selectedKind != nil { AuraButton(title: "Show all", style: .secondary) { selectedKind = nil } }
            }
            LazyVGrid(columns: grid, spacing: Space.md) {
                ForEach(kinds, id: \.self) { kind in
                    if let cat = scanner.category(kind) {
                        ScanCategoryCard(category: cat, fraction: fraction(cat), selected: selectedKind == kind) {
                            withAnimation(.easeOut(duration: 0.15)) { selectedKind = (selectedKind == kind) ? nil : kind }
                        }
                    }
                }
            }
            if overview.loaded {
                SectionTitle("Disk Map")
                TreemapView(items: overview.slices.enumerated().map { i, s in
                    TreemapItem(label: s.name, value: Double(s.bytes), color: Palette.category(i), sizeText: s.displaySize)
                })
                .frame(height: 220)
                .padding(Space.md).glassCard(cornerRadius: Radius.hero)
            }
            if hasResults || scanner.isScanning {
                SectionTitle(selectedKind?.rawValue ?? "All Clutter")
                ResultsTable(scanner: scanner, kinds: tableKinds, search: $search)
            }
        }
        .task { if !overview.loaded { await overview.load() } }
        .sheet(isPresented: $showConfirm) {
            ConfirmCleanSheet(count: selectedCount, sizeText: scanner.display(scanner.selectedBytes(in: kinds)),
                              hasReview: hasReview, permanentEmpty: false,
                              onConfirm: { showConfirm = false; Task { await scanner.cleanAndSummarize(kinds: kinds, title: "Storage cleanup") } },
                              onCancel: { showConfirm = false })
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("My Clutter").font(.auraLargeTitle).tracking(-0.4).foregroundStyle(Palette.textPrimary)
                    Text("Find large files, installers, backups and forgotten project folders.")
                        .font(.auraBody).foregroundStyle(Palette.textSecondary)
                }
                Spacer()
                HStack(spacing: Space.sm) {
                    if scanner.isScanning {
                        AuraButton(title: "Cancel", icon: "xmark", style: .secondary) { scanner.cancelScan() }
                    } else {
                        AuraButton(title: hasResults ? "Rescan" : "Scan", icon: "arrow.clockwise", style: .secondary) {
                            scanner.beginScan(kinds: kinds)
                        }
                    }
                    AuraButton(title: "Clean \(scanner.display(scanner.selectedBytes(in: kinds)))", icon: "trash", style: .primary) {
                        showConfirm = true
                    }
                    .opacity(selectedCount == 0 ? 0.5 : 1).disabled(selectedCount == 0)
                }
            }
        }
    }

    private var metrics: some View {
        let cards = [GridItem(.adaptive(minimum: 200), spacing: Space.md)]
        return LazyVGrid(columns: cards, spacing: Space.md) {
            StatCard(label: "Total Found", value: scanner.display(scanner.foundBytes(in: kinds)))
            StatCard(label: "Reclaimable", value: scanner.display(scanner.selectedBytes(in: kinds)), accent: Palette.teal)
            StatCard(label: "Largest Item", value: largestItem)
            StatCard(label: "Oldest File", value: oldestFile)
        }
    }

    private var largestItem: String {
        let all = scanner.categories(in: kinds).flatMap { $0.items }
        return all.map { $0.size }.max().map { scanner.display($0) } ?? "—"
    }
    private var oldestFile: String {
        let dates = scanner.categories(in: kinds).flatMap { $0.items }.compactMap { $0.lastUsed }
        guard let oldest = dates.min(), let days = FileAnalyzer.daysSince(oldest) else { return "—" }
        if days >= 365 { return "\(days / 365)y ago" }
        if days >= 30 { return "\(days / 30)mo ago" }
        return "\(days)d ago"
    }

    private func fraction(_ cat: JunkCategory) -> Double {
        let maxFound = max(scanner.categories(in: kinds).map { $0.totalSize }.max() ?? 1, 1)
        return Double(cat.totalSize) / Double(maxFound)
    }
}
