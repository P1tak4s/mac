import SwiftUI

/// Aggregates the dashboard data for the Overview page.
@MainActor
final class OverviewViewModel: ObservableObject {
    @Published var slices: [StorageSlice] = []
    @Published var largestFolders: [JunkItem] = []
    @Published var largestApps: [AppEntry] = []
    @Published var disk = DiskInfo.current()
    @Published var appCount = 0
    @Published var loading = false
    @Published var loaded = false

    func load() async {
        guard !loading else { return }
        loading = true
        disk = DiskInfo.current()

        let slices = await Task.detached(priority: .userInitiated) { StorageAnalyzer.breakdown() }.value
        let apps = await Task.detached(priority: .userInitiated) { AppManager.list() }.value
        let folders = await Task.detached(priority: .userInitiated) {
            FileScanner.shared.scanLargeFolders(minSize: 200 * 1024 * 1024, limit: 6)
        }.value

        self.slices = slices
        self.largestApps = Array(apps.prefix(6))
        self.appCount = apps.count
        self.largestFolders = folders
        loading = false
        loaded = true
    }
}
