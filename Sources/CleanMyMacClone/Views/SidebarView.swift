import SwiftUI

struct SidebarView: View {
    @ObservedObject var vm: ScannerViewModel

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            brand
                .padding(.horizontal, 20)
                .padding(.top, 26)
                .padding(.bottom, 24)

            Text("Smart Scan")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(.white.opacity(0.45))
                .textCase(.uppercase)
                .padding(.horizontal, 22)
                .padding(.bottom, 6)

            ForEach(JunkCategoryKind.allCases) { kind in
                SidebarItem(
                    kind: kind,
                    category: vm.categories.first(where: { $0.kind == kind }),
                    selected: vm.selectedCategory == kind,
                    isActive: vm.currentlyScanning == kind
                ) {
                    vm.selectedCategory = kind
                }
            }

            Spacer()

            totalCard
                .padding(.horizontal, 14)
                .padding(.bottom, 18)
        }
        .frame(maxHeight: .infinity, alignment: .top)
        .background(
            LinearGradient(
                colors: [Color.black.opacity(0.45), Color.black.opacity(0.25)],
                startPoint: .top, endPoint: .bottom
            )
        )
        .overlay(alignment: .trailing) {
            Rectangle()
                .fill(Color.white.opacity(0.06))
                .frame(width: 1)
        }
    }

    private var brand: some View {
        HStack(spacing: 11) {
            ZStack {
                RoundedRectangle(cornerRadius: 9)
                    .fill(
                        LinearGradient(
                            colors: [Color(red: 0.45, green: 0.95, blue: 0.55), Color(red: 0.20, green: 0.65, blue: 0.30)],
                            startPoint: .top, endPoint: .bottom
                        )
                    )
                Image(systemName: "sparkles")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(.black.opacity(0.85))
            }
            .frame(width: 32, height: 32)
            .shadow(color: .green.opacity(0.35), radius: 8, y: 2)

            VStack(alignment: .leading, spacing: 0) {
                Text("CleanMyMac")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(.white)
                Text("Clone")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.white.opacity(0.45))
            }
        }
    }

    private var totalCard: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Selected to clean")
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(.white.opacity(0.55))
                .textCase(.uppercase)
            Text(vm.displayTotalSelected)
                .font(.system(size: 26, weight: .bold, design: .rounded))
                .foregroundStyle(.yellow)
                .contentTransition(.numericText())
            if vm.isScanning {
                ProgressView(value: vm.scanProgress)
                    .tint(.yellow)
                    .padding(.top, 4)
            } else if vm.hasAnyResults {
                Text("of \(vm.displayTotalToFree) found")
                    .font(.system(size: 10))
                    .foregroundStyle(.white.opacity(0.5))
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 14)
                .fill(Color.white.opacity(0.06))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 14)
                .stroke(Color.white.opacity(0.1), lineWidth: 1)
        )
    }
}

private struct SidebarItem: View {
    let kind: JunkCategoryKind
    let category: JunkCategory?
    let selected: Bool
    let isActive: Bool
    let action: () -> Void
    @State private var hover = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                ZStack {
                    RoundedRectangle(cornerRadius: 7)
                        .fill(kind.tint.opacity(0.22))
                    Image(systemName: kind.symbolName)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(kind.tint)
                }
                .frame(width: 26, height: 26)

                VStack(alignment: .leading, spacing: 1) {
                    Text(kind.rawValue)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(.white)
                    if let category, category.scanComplete, category.selectedSize > 0 {
                        Text("\(category.displaySelectedSize) selected")
                            .font(.system(size: 10))
                            .foregroundStyle(kind.tint.opacity(0.95))
                    } else if let category, category.scanComplete, category.items.isEmpty {
                        Text("Nothing to clean")
                            .font(.system(size: 10))
                            .foregroundStyle(.white.opacity(0.35))
                    }
                }
                Spacer()
                if isActive {
                    ProgressView().controlSize(.small).tint(.white)
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(
                RoundedRectangle(cornerRadius: 10)
                    .fill(
                        selected ? Color.white.opacity(0.14)
                        : hover ? Color.white.opacity(0.06)
                        : Color.clear
                    )
            )
        }
        .buttonStyle(.plain)
        .padding(.horizontal, 12)
        .padding(.vertical, 1)
        .onHover { hover = $0 }
    }
}
