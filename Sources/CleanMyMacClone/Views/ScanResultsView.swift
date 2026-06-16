import SwiftUI

struct ScanResultsView: View {
    @ObservedObject var vm: ScannerViewModel
    let section: AppSection
    let onRescan: () -> Void
    var onLearnMore: () -> Void = {}
    @State private var showCleanAll = false

    // Only surface the Full Disk Access prompt when access is actually missing —
    // root-owned /Library denials raise the skip count but FDA can't fix those, so
    // we don't want to imply it would.
    private var showAccessBanner: Bool { !vm.hasFullDiskAccess }

    var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                if showAccessBanner {
                    FullDiskAccessBanner(
                        skippedCount: vm.lastScanSkipped,
                        onOpenSettings: { PermissionsHelper.openFullDiskAccessSettings() },
                        onLearnMore: onLearnMore
                    )
                }
                summaryCard
                LazyVStack(spacing: 14) {
                    ForEach(section.junkCategories, id: \.self) { kind in
                        if let idx = vm.categories.firstIndex(where: { $0.kind == kind }) {
                            ScanResultCard(category: bindingFor(idx), vm: vm)
                        }
                    }
                }
            }
            .padding(.horizontal, 30)
            .padding(.vertical, 22)
            .padding(.top, 30) // clear traffic lights
        }
        .confirmationDialog(
            "Clean \(vm.displayTotalSelected(for: section)) of \(section.heroTitle)?",
            isPresented: $showCleanAll,
            titleVisibility: .visible
        ) {
            Button("Clean Selected", role: .destructive) {
                Task { await vm.cleanAllSelected(in: section) }
            }
            Button("Cancel", role: .cancel) { }
        } message: {
            Text("Trash bins are emptied permanently. Everything else moves to the Trash so you can recover it.")
        }
    }

    private func bindingFor(_ idx: Int) -> Binding<JunkCategory> {
        Binding(
            get: { vm.categories[idx] },
            set: { vm.categories[idx] = $0 }
        )
    }

    private var summaryCard: some View {
        VStack(alignment: .leading, spacing: 18) {
        HStack(alignment: .center, spacing: 22) {
            VStack(alignment: .leading, spacing: 6) {
                Text("READY TO CLEAN")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(.white.opacity(0.60))
                    .tracking(1.5)
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(vm.displayTotalSelected(for: section))
                        .font(.system(size: 42, weight: .bold, design: .rounded))
                        .foregroundStyle(section.accent)
                        .contentTransition(.numericText())
                    if vm.totalFoundBytes(for: section) > vm.totalSelectedBytes(for: section) {
                        Text("of \(vm.displayTotalFound(for: section)) found")
                            .font(.system(size: 14, weight: .medium))
                            .foregroundStyle(.white.opacity(0.55))
                    }
                }
                Text(subtitleText)
                    .font(.system(size: 12))
                    .foregroundStyle(.white.opacity(0.65))
            }

            Spacer()

            HStack(spacing: 10) {
                Button(action: onRescan) {
                    HStack(spacing: 6) {
                        Image(systemName: "arrow.clockwise")
                        Text("Rescan")
                    }
                    .font(.system(size: 13, weight: .medium))
                    .padding(.horizontal, 16).padding(.vertical, 11)
                    .background(.white.opacity(0.14))
                    .foregroundStyle(.white)
                    .clipShape(Capsule())
                }
                .buttonStyle(.plain)
                .disabled(vm.isScanning)

                Button { showCleanAll = true } label: {
                    HStack(spacing: 7) {
                        Image(systemName: "sparkles")
                        Text("Clean Selected")
                    }
                    .font(.system(size: 14, weight: .bold))
                    .padding(.horizontal, 22).padding(.vertical, 12)
                    .background(cleanButtonBg)
                    .foregroundStyle(vm.totalSelectedBytes(for: section) == 0 ? .white.opacity(0.45) : .black)
                    .clipShape(Capsule())
                    .shadow(color: vm.totalSelectedBytes(for: section) > 0 ? section.accent.opacity(0.45) : .clear,
                            radius: 14, y: 3)
                }
                .buttonStyle(.plain)
                .disabled(vm.totalSelectedBytes(for: section) == 0 || vm.isScanning)
            }
        }

            if !breakdown.isEmpty {
                Divider().overlay(Color.white.opacity(0.08))
                breakdownView
            }
        }
        .padding(22)
        .background(
            ZStack {
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .fill(Color.white.opacity(0.07))
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [section.accent.opacity(0.18), .clear],
                            startPoint: .topLeading, endPoint: .bottomTrailing
                        )
                    )
            }
        )
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(
                    LinearGradient(
                        colors: [.white.opacity(0.22), .white.opacity(0.05)],
                        startPoint: .topLeading, endPoint: .bottomTrailing
                    ),
                    lineWidth: 1
                )
        )
        .shadow(color: .black.opacity(0.25), radius: 20, y: 8)
    }

    // MARK: Category breakdown (the dashboard's storage map)

    private var breakdown: [JunkCategory] {
        vm.categories(in: section).filter { $0.totalSize > 0 }.sorted { $0.totalSize > $1.totalSize }
    }

    private var breakdownView: some View {
        let total = max(breakdown.reduce(Int64(0)) { $0 + $1.totalSize }, 1)
        return VStack(alignment: .leading, spacing: 12) {
            Text("FOUND BY CATEGORY")
                .font(.system(size: 10, weight: .bold)).tracking(1.4)
                .foregroundStyle(.white.opacity(0.5))

            GeometryReader { geo in
                HStack(spacing: 2) {
                    ForEach(breakdown) { cat in
                        Rectangle()
                            .fill(cat.kind.tint)
                            .frame(width: max(3, geo.size.width * CGFloat(Double(cat.totalSize) / Double(total))))
                    }
                }
            }
            .frame(height: 10)
            .clipShape(Capsule())

            LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), spacing: 10)], alignment: .leading, spacing: 8) {
                ForEach(breakdown) { cat in
                    HStack(spacing: 7) {
                        Circle().fill(cat.kind.tint).frame(width: 8, height: 8)
                        Text(cat.kind.rawValue)
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(.white.opacity(0.85))
                            .lineLimit(1)
                        Spacer(minLength: 4)
                        Text("\(cat.items.count) · \(cat.displayTotalSize)")
                            .font(.system(size: 10, weight: .medium, design: .monospaced))
                            .foregroundStyle(.white.opacity(0.55))
                    }
                }
            }
        }
    }

    @ViewBuilder
    private var cleanButtonBg: some View {
        if vm.totalSelectedBytes(for: section) == 0 {
            Color.white.opacity(0.08)
        } else {
            LinearGradient(
                colors: [section.accent, section.accent.opacity(0.75)],
                startPoint: .top, endPoint: .bottom
            )
        }
    }

    private var subtitleText: String {
        if vm.isScanning { return "Scanning…" }
        let totalFound = vm.totalFoundBytes(for: section)
        if totalFound == 0 { return "No junk found in \(section.heroTitle)." }
        let cats = vm.categories(in: section)
        let count = cats.reduce(0) { $0 + $1.selectedCount }
        let withSelection = cats.filter { $0.selectedCount > 0 }.count
        if count == 0 { return "Pick items below to clean using the checkboxes." }
        return "\(count) item\(count == 1 ? "" : "s") across \(withSelection) categor\(withSelection == 1 ? "y" : "ies")"
    }
}
