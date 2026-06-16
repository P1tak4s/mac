import SwiftUI

struct ContentView: View {
    @StateObject private var vm = ScannerViewModel()
    @AppStorage("didOnboard") private var didOnboard = false
    @State private var showOnboarding = false

    var body: some View {
        ZStack(alignment: .topLeading) {
            background

            HStack(spacing: 0) {
                SidebarView(vm: vm)
                    .frame(width: 240)

                sectionContent
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .animation(.easeInOut(duration: 0.35), value: vm.selectedSection)
        .onAppear {
            if !didOnboard { showOnboarding = true }
        }
        .sheet(isPresented: $showOnboarding) {
            OnboardingView(hasFullDiskAccess: vm.hasFullDiskAccess) {
                didOnboard = true
                showOnboarding = false
            }
        }
        .sheet(isPresented: $vm.showCleanSummary) {
            if let outcome = vm.lastOutcome {
                CleanSummaryView(outcome: outcome) { vm.showCleanSummary = false }
            }
        }
    }

    // MARK: Per-section background

    private var background: some View {
        ZStack {
            LinearGradient(
                colors: vm.selectedSection.gradientColors,
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            RadialGradient(
                colors: [vm.selectedSection.accent.opacity(0.30), .clear],
                center: .topTrailing,
                startRadius: 60,
                endRadius: 760
            )
            RadialGradient(
                colors: [vm.selectedSection.accent.opacity(0.20), .clear],
                center: .bottomLeading,
                startRadius: 40,
                endRadius: 600
            )
        }
        .ignoresSafeArea()
    }

    // MARK: Section content

    @ViewBuilder
    private var sectionContent: some View {
        let section = vm.selectedSection
        switch section.contentMode {
        case .tools:
            ToolsView(section: section)
                .id(section)
                .transition(.opacity)
        case .activity:
            ActivityView(section: section)
                .id(section)
                .transition(.opacity)
        case .protection:
            ProtectionView(vm: vm, section: section)
                .id(section)
                .transition(.opacity)
        case .scan where vm.hasResults(for: section):
            ScanResultsView(vm: vm, section: section,
                            onRescan: { Task { await vm.startScan(for: section) } },
                            onLearnMore: { showOnboarding = true })
            .id(section)
            .transition(.opacity)
        default:
            SectionHeroView(
                section: section,
                isScanning: vm.isScanning,
                scanProgress: vm.scanProgress,
                currentlyScanning: vm.currentlyScanning,
                onScan: {
                    Task { await vm.startScan(for: section) }
                }
            )
            .id(section)
            .transition(.opacity)
        }
    }
}

#Preview {
    ContentView()
        .frame(width: 1200, height: 780)
}
