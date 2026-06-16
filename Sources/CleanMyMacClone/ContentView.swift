import SwiftUI

struct ContentView: View {
    @StateObject private var scanner = ScannerViewModel()
    @StateObject private var metrics = MetricsViewModel()
    @StateObject private var apps = AppsViewModel()
    @StateObject private var overview = OverviewViewModel()
    @StateObject private var settings = SettingsStore()

    @State private var route: AppRoute = .overview
    @State private var search = ""

    var body: some View {
        ZStack {
            background
            HStack(spacing: 0) {
                SidebarView(route: $route, scanner: scanner, metrics: metrics)
                    .frame(width: Layout.sidebarWidth)
                VStack(spacing: 0) {
                    TopBarView(route: $route, metrics: metrics, scanner: scanner, search: $search)
                    Divider().overlay(Palette.hairline)
                    pageContent
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
        }
        .environment(\.routeAccent, route.accent)
        .preferredColorScheme(settings.colorScheme)
        .task { metrics.start() }
        .onChange(of: route) { _ in search = "" }
        .sheet(isPresented: $scanner.showCleanSummary) {
            if let outcome = scanner.lastOutcome {
                CleanSummaryView(outcome: outcome) { scanner.showCleanSummary = false }
            }
        }
    }

    // Colorful per-section background — each route its own gradient + accent blooms.
    private var background: some View {
        ZStack {
            LinearGradient(colors: route.gradientColors, startPoint: .topLeading, endPoint: .bottomTrailing)
            RadialGradient(colors: [route.accent.opacity(0.26), .clear], center: .topTrailing, startRadius: 60, endRadius: 780)
            RadialGradient(colors: [route.accent.opacity(0.16), .clear], center: .bottomLeading, startRadius: 40, endRadius: 620)
        }
        .ignoresSafeArea()
        .animation(.easeInOut(duration: 0.4), value: route)
    }

    @ViewBuilder
    private var pageContent: some View {
        Group {
            switch route {
            case .overview:     OverviewPage(scanner: scanner, overview: overview, metrics: metrics, route: $route)
            case .cleanup:      CleanupPage(scanner: scanner, search: $search)
            case .applications: ApplicationsPage(apps: apps, scanner: scanner, search: $search)
            case .storage:      StoragePage(scanner: scanner, overview: overview, search: $search)
            case .performance:  PerformancePage(metrics: metrics)
            case .tools:        ToolsPage(scanner: scanner, route: $route)
            case .activity:     ActivityPage(metrics: metrics, scanner: scanner)
            case .settings:     SettingsPage(settings: settings, scanner: scanner)
            case .protection:   ProtectionPage(scanner: scanner, route: $route)
            }
        }
        .id(route)
        .transition(.asymmetric(insertion: .opacity.combined(with: .offset(y: 10)), removal: .opacity))
        .animation(.spring(response: 0.34, dampingFraction: 0.9), value: route)
    }
}

// MARK: - Sidebar

struct SidebarView: View {
    @Binding var route: AppRoute
    @ObservedObject var scanner: ScannerViewModel
    @ObservedObject var metrics: MetricsViewModel
    @Namespace private var capsule

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            brand
                .padding(.horizontal, Space.md)
                .padding(.top, 52)            // clear traffic lights
                .padding(.bottom, Space.lg)

            group("WORKSPACE", AppRoute.workspace)
            group("SYSTEM", AppRoute.system)
                .padding(.top, Space.md)

            Spacer(minLength: Space.md)
            footer
                .padding(Space.md)
        }
        .frame(maxHeight: .infinity, alignment: .top)
        .background(Palette.bgSunken.opacity(0.5))
        .overlay(alignment: .trailing) { Rectangle().fill(Palette.hairline).frame(width: 1) }
    }

    private var brand: some View {
        HStack(spacing: 10) {
            ZStack {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(LinearGradient(colors: [Palette.purple, Palette.teal],
                                         startPoint: .topLeading, endPoint: .bottomTrailing))
                Image(systemName: "sparkles")
                    .font(.system(size: 13, weight: .bold)).foregroundStyle(.white)
            }
            .frame(width: 28, height: 28)
            .shadow(color: Palette.purple.opacity(0.4), radius: 6, y: 2)
            VStack(alignment: .leading, spacing: 0) {
                Text("Mac CleanUP").font(.auraHeadline).foregroundStyle(Palette.textPrimary)
                Text("Disk Optimizer").font(.auraCaption).foregroundStyle(Palette.textTertiary)
            }
        }
    }

    private func group(_ title: String, _ routes: [AppRoute]) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Eyebrow(title).padding(.horizontal, Space.md).padding(.bottom, Space.xs)
            ForEach(routes) { r in
                SidebarItem(route: r, isActive: route == r, namespace: capsule) {
                    withAnimation(.spring(response: 0.32, dampingFraction: 0.8)) { route = r }
                }
            }
        }
        .padding(.horizontal, Space.sm)
    }

    private var footer: some View {
        VStack(alignment: .leading, spacing: Space.sm) {
            HStack(spacing: 6) {
                Circle().fill(Palette.success).frame(width: 6, height: 6)
                Text("\(metrics.disk.freeDisplay) free")
                    .font(.auraMonoSm).foregroundStyle(Palette.textSecondary)
            }
            AuraButton(title: "Smart Scan", icon: "sparkles", style: .primary, fullWidth: true) {
                withAnimation(.spring(response: 0.32, dampingFraction: 0.8)) { route = .cleanup }
                Task { await scanner.startScan(kinds: ScannerViewModel.cleanupKinds) }
            }
        }
    }
}

private struct SidebarItem: View {
    let route: AppRoute
    let isActive: Bool
    let namespace: Namespace.ID
    let action: () -> Void
    @State private var hover = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                ZStack {
                    if isActive {
                        Capsule().fill(route.accent).frame(width: 2, height: 16)
                            .matchedGeometryEffect(id: "active", in: namespace)
                    }
                }
                .frame(width: 2)

                ZStack {
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .fill(LinearGradient(colors: [route.accent.opacity(isActive ? 0.95 : 0.7),
                                                      route.accent.opacity(isActive ? 0.55 : 0.42)],
                                             startPoint: .top, endPoint: .bottom))
                    Image(systemName: route.icon).font(.system(size: 11, weight: .bold)).foregroundStyle(.white)
                }
                .frame(width: 22, height: 22)
                .shadow(color: route.accent.opacity(isActive ? 0.45 : 0), radius: 4, y: 1)
                .opacity(isActive || hover ? 1 : 0.85)

                Text(route.title)
                    .font(.auraCallout).fontWeight(isActive ? .semibold : .medium)
                    .foregroundStyle(isActive || hover ? Palette.textPrimary : Palette.textSecondary)
                Spacer()
            }
            .padding(.horizontal, Space.sm)
            .frame(height: Layout.sidebarItemHeight)
            .background(
                RoundedRectangle(cornerRadius: Radius.button, style: .continuous)
                    .fill(isActive ? Palette.surfaceHi : (hover ? Palette.glassFill : .clear))
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hover = $0 }
        .animation(.easeOut(duration: 0.12), value: hover)
    }
}

// MARK: - Top bar

struct TopBarView: View {
    @Binding var route: AppRoute
    @ObservedObject var metrics: MetricsViewModel
    @ObservedObject var scanner: ScannerViewModel
    @Binding var search: String
    @FocusState private var searchFocused: Bool

    private var showsSearch: Bool {
        route == .cleanup || route == .storage || route == .applications
    }

    var body: some View {
        HStack(spacing: Space.md) {
            Text(route.title)
                .font(.auraLargeTitle).tracking(-0.4)
                .foregroundStyle(Palette.textPrimary)
                .contentTransition(.identity)

            Spacer(minLength: Space.lg)

            if showsSearch { searchField }

            HStack(spacing: 6) {
                Image(systemName: "internaldrive")
                    .font(.system(size: 11)).foregroundStyle(Palette.textTertiary)
                Text("\(gb(metrics.disk.used)) / \(gb(metrics.disk.total)) GB")
                    .font(.auraMonoSm).foregroundStyle(Palette.textSecondary)
            }

            if let date = scanner.lastScanDate {
                Text("scanned \(relative(date))")
                    .font(.auraCaption).foregroundStyle(Palette.textTertiary)
            }

            GhostIconButton(systemName: "gearshape", help: "Settings") {
                withAnimation(.spring(response: 0.32, dampingFraction: 0.8)) { route = .settings }
            }
        }
        .padding(.horizontal, Space.xl)
        .frame(height: Layout.topBarHeight)
    }

    private var searchField: some View {
        HStack(spacing: 6) {
            Image(systemName: "magnifyingglass").font(.system(size: 11)).foregroundStyle(Palette.textTertiary)
            TextField("Search", text: $search)
                .textFieldStyle(.plain)
                .font(.auraCallout)
                .foregroundStyle(Palette.textPrimary)
                .focused($searchFocused)
                .frame(width: 160)
            if !search.isEmpty {
                Button { search = "" } label: { Image(systemName: "xmark.circle.fill").font(.system(size: 11)) }
                    .buttonStyle(.plain).foregroundStyle(Palette.textTertiary)
            }
        }
        .padding(.horizontal, Space.sm).padding(.vertical, 6)
        .background(Palette.glassFill, in: Capsule())
        .overlay(Capsule().strokeBorder(searchFocused ? Palette.borderStrong : Palette.hairline, lineWidth: 1))
    }

    private func gb(_ bytes: Int64) -> Int { Int((Double(bytes) / 1_000_000_000).rounded()) }
    private func relative(_ date: Date) -> String {
        let f = RelativeDateTimeFormatter(); f.unitsStyle = .abbreviated
        return f.localizedString(for: date, relativeTo: Date())
    }
}
