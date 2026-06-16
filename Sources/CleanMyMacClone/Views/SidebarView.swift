import SwiftUI

struct SidebarView: View {
    @ObservedObject var vm: ScannerViewModel

    private var primarySections: [AppSection] {
        AppSection.allCases.filter { !$0.isUtility }
    }
    private var utilitySections: [AppSection] {
        AppSection.allCases.filter { $0.isUtility }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            brand
                .padding(.horizontal, 18)
                .padding(.top, 56) // clear of traffic lights
                .padding(.bottom, 18)

            VStack(spacing: 3) {
                ForEach(primarySections) { section in
                    SidebarItem(section: section,
                                isSelected: vm.selectedSection == section,
                                badge: badge(for: section)) {
                        withAnimation(.easeInOut(duration: 0.25)) {
                            vm.selectedSection = section
                        }
                    }
                }
            }
            .padding(.horizontal, 10)

            Spacer(minLength: 12)

            VStack(spacing: 3) {
                ForEach(utilitySections) { section in
                    SidebarItem(section: section,
                                isSelected: vm.selectedSection == section,
                                badge: nil) {
                        withAnimation(.easeInOut(duration: 0.25)) {
                            vm.selectedSection = section
                        }
                    }
                }
            }
            .padding(.horizontal, 10)
            .padding(.bottom, 18)
        }
        .frame(maxHeight: .infinity, alignment: .top)
        .background(.black.opacity(0.30))
        .overlay(alignment: .trailing) {
            Rectangle().fill(Color.white.opacity(0.06)).frame(width: 1)
        }
    }

    private func badge(for section: AppSection) -> String? {
        guard section.isImplemented, vm.hasResults(for: section) else { return nil }
        let size = vm.displayTotalSelected(for: section)
        let bytes = vm.totalSelectedBytes(for: section)
        return bytes > 0 ? size : nil
    }

    private var brand: some View {
        HStack(spacing: 10) {
            ZStack {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [Color(red: 0.55, green: 0.95, blue: 0.55),
                                     Color(red: 0.20, green: 0.65, blue: 0.30)],
                            startPoint: .top, endPoint: .bottom
                        )
                    )
                Image(systemName: "laptopcomputer")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(.black.opacity(0.85))
            }
            .frame(width: 26, height: 26)

            VStack(alignment: .leading, spacing: 0) {
                Text("Mac CleanUP")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(.white)
                Text("Disk Optimizer")
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(.white.opacity(0.5))
            }
        }
    }
}

private struct SidebarItem: View {
    let section: AppSection
    let isSelected: Bool
    let badge: String?
    let action: () -> Void
    @State private var hover = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                ZStack {
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [section.accent.opacity(0.95),
                                         section.accent.opacity(0.55)],
                                startPoint: .top, endPoint: .bottom
                            )
                        )
                    Image(systemName: section.sidebarIcon)
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(.white)
                }
                .frame(width: 22, height: 22)
                .shadow(color: section.accent.opacity(0.4), radius: 4, y: 1)

                Text(section.rawValue)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.white)

                Spacer()

                if let badge {
                    Text(badge)
                        .font(.system(size: 10, weight: .semibold, design: .monospaced))
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(section.accent.opacity(0.25))
                        .foregroundStyle(section.accent)
                        .clipShape(Capsule())
                }
                if section.isUtility {
                    Circle().fill(section.accent).frame(width: 5, height: 5)
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 9)
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(
                        isSelected
                        ? Color.white.opacity(0.13)
                        : (hover ? Color.white.opacity(0.06) : Color.clear)
                    )
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hover = $0 }
    }
}
