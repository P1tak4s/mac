import SwiftUI

enum AppFilter: String, CaseIterable, Identifiable {
    case all, unused30, unused90, unused180
    var id: String { rawValue }
    var label: String {
        switch self {
        case .all:      return "All Apps"
        case .unused30: return "Unused 30+ days"
        case .unused90: return "Unused 90+ days"
        case .unused180:return "Unused 180+ days"
        }
    }
    var threshold: Int? {
        switch self {
        case .all: return nil
        case .unused30: return 30
        case .unused90: return 90
        case .unused180: return 180
        }
    }
}

enum AppSort: String, CaseIterable, Identifiable {
    case size, name, lastUsed, cpu
    var id: String { rawValue }
    var label: String {
        switch self {
        case .size: return "Size"
        case .name: return "Name"
        case .lastUsed: return "Last Opened"
        case .cpu: return "CPU"
        }
    }
}

@MainActor
final class AppsViewModel: ObservableObject {
    @Published var apps: [AppEntry] = []
    @Published var startupItems: [JunkItem] = []
    @Published var isLoading = false
    @Published var loaded = false

    @Published var search = ""
    @Published var filter: AppFilter = .all
    @Published var sort: AppSort = .size

    func load() async {
        guard !isLoading else { return }
        isLoading = true
        let list = await Task.detached(priority: .userInitiated) { AppManager.list() }.value
        let startup = await Task.detached(priority: .userInitiated) {
            FileScanner.shared.scanLoginItems()
        }.value
        apps = list
        startupItems = startup
        isLoading = false
        loaded = true
    }

    var filtered: [AppEntry] {
        var result = apps
        if let t = filter.threshold {
            result = result.filter { ($0.daysSinceUsed ?? Int.max) >= t }
        }
        if !search.isEmpty {
            result = result.filter { $0.name.localizedCaseInsensitiveContains(search) }
        }
        switch sort {
        case .size:     result.sort { $0.size > $1.size }
        case .name:     result.sort { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
        case .lastUsed: result.sort { ($0.lastUsed ?? .distantPast) < ($1.lastUsed ?? .distantPast) }
        case .cpu:      result.sort { $0.cpu > $1.cpu }
        }
        return result
    }

    func plan(for app: AppEntry) async -> UninstallPlan {
        await AppUninstaller.shared.plan(forApp: app.url, bundleID: app.bundleID)
    }

    @discardableResult
    func uninstall(_ plan: UninstallPlan, appURL: URL) async -> CleanResult {
        let result = await AppUninstaller.shared.uninstall(plan)
        apps.removeAll { $0.url == appURL }
        return result
    }

    var unusedCount: Int { apps.filter { ($0.daysSinceUsed ?? Int.max) >= 90 }.count }
    var totalAppBytes: Int64 { apps.reduce(0) { $0 + $1.size } }
}
