import SwiftUI

struct ContentView: View {
    @StateObject private var vm = ScannerViewModel()
    @State private var showCleanAllConfirm = false

    var body: some View {
        ZStack {
            background

            HStack(spacing: 0) {
                SidebarView(vm: vm)
                    .frame(width: 250)

                VStack(spacing: 0) {
                    HeaderView(vm: vm)
                    ScrollView {
                        VStack(spacing: 16) {
                            heroCard
                            LazyVStack(spacing: 14) {
                                ForEach($vm.categories) { $category in
                                    ScanResultCard(category: $category, vm: vm)
                                }
                            }
                        }
                        .padding(.horizontal, 24)
                        .padding(.vertical, 18)
                    }
                }
            }
        }
        .task { await vm.startScan() }
        .confirmationDialog(
            "Clean \(vm.displayTotalSelected) across all categories?",
            isPresented: $showCleanAllConfirm,
            titleVisibility: .visible
        ) {
            Button("Clean Selected", role: .destructive) {
                Task { await vm.cleanAllSelected() }
            }
            Button("Cancel", role: .cancel) { }
        } message: {
            Text("Trash bins will be permanently emptied. Everything else moves to the Trash so you can recover it.")
        }
    }

    // MARK: Background

    private var background: some View {
        ZStack {
            LinearGradient(
                colors: [
                    Color(red: 0.06, green: 0.16, blue: 0.08),
                    Color(red: 0.10, green: 0.23, blue: 0.12),
                    Color(red: 0.16, green: 0.32, blue: 0.18)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            RadialGradient(
                colors: [Color(red: 0.3, green: 0.7, blue: 0.4).opacity(0.25), .clear],
                center: .topTrailing,
                startRadius: 60,
                endRadius: 700
            )
            RadialGradient(
                colors: [Color(red: 0.2, green: 0.4, blue: 0.3).opacity(0.35), .clear],
                center: .bottomLeading,
                startRadius: 40,
                endRadius: 500
            )
        }
        .ignoresSafeArea()
    }

    // MARK: Hero summary card

    private var heroCard: some View {
        HStack(alignment: .center, spacing: 24) {
            VStack(alignment: .leading, spacing: 6) {
                Text("READY TO CLEAN")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(.white.opacity(0.55))
                    .tracking(1.5)
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(vm.displayTotalSelected)
                        .font(.system(size: 44, weight: .bold, design: .rounded))
                        .foregroundStyle(.yellow)
                        .contentTransition(.numericText())
                    if vm.totalToFree > 0 && vm.totalSelected < vm.totalToFree {
                        Text("of \(vm.displayTotalToFree) found")
                            .font(.system(size: 14, weight: .medium))
                            .foregroundStyle(.white.opacity(0.55))
                    }
                }
                Text(heroSubtitle)
                    .font(.system(size: 12))
                    .foregroundStyle(.white.opacity(0.65))
            }

            Spacer()

            Button { showCleanAllConfirm = true } label: {
                HStack(spacing: 8) {
                    Image(systemName: "sparkles")
                    Text("Clean Selected")
                }
                .font(.system(size: 14, weight: .bold))
                .padding(.horizontal, 24).padding(.vertical, 14)
                .background(
                    vm.totalSelected == 0
                    ? AnyShapeStyle(Color.white.opacity(0.08))
                    : AnyShapeStyle(
                        LinearGradient(
                            colors: [.yellow, Color(red: 1, green: 0.72, blue: 0.10)],
                            startPoint: .top, endPoint: .bottom
                        )
                    )
                )
                .foregroundStyle(vm.totalSelected == 0 ? .white.opacity(0.4) : .black)
                .clipShape(Capsule())
                .shadow(color: vm.totalSelected > 0 ? .yellow.opacity(0.4) : .clear, radius: 12, y: 3)
            }
            .buttonStyle(.plain)
            .disabled(vm.totalSelected == 0 || vm.isScanning)
        }
        .padding(22)
        .background(
            ZStack {
                RoundedRectangle(cornerRadius: 20)
                    .fill(Color.white.opacity(0.07))
                RoundedRectangle(cornerRadius: 20)
                    .fill(
                        LinearGradient(
                            colors: [Color.yellow.opacity(0.10), .clear],
                            startPoint: .topLeading, endPoint: .bottomTrailing
                        )
                    )
            }
        )
        .overlay(
            RoundedRectangle(cornerRadius: 20)
                .stroke(
                    LinearGradient(
                        colors: [Color.white.opacity(0.2), Color.white.opacity(0.05)],
                        startPoint: .topLeading, endPoint: .bottomTrailing
                    ),
                    lineWidth: 1
                )
        )
        .shadow(color: .black.opacity(0.25), radius: 20, y: 8)
    }

    private var heroSubtitle: String {
        if vm.isScanning { return "Scanning your Mac for junk…" }
        if vm.totalToFree == 0 { return "No junk found. Your Mac looks great." }
        if vm.totalSelected == 0 { return "Pick items to clean using the checkboxes below." }
        let count = vm.categories.reduce(0) { $0 + $1.selectedCount }
        return "\(count) item\(count == 1 ? "" : "s") across \(vm.categories.filter { $0.selectedCount > 0 }.count) categor\(vm.categories.filter { $0.selectedCount > 0 }.count == 1 ? "y" : "ies")"
    }
}

#Preview {
    ContentView()
        .frame(width: 1200, height: 760)
}
