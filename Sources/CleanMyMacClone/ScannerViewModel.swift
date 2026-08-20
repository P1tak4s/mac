import Foundation
import SwiftUI

/// Snapshot shown on the before/after summary after a clean.
struct CleanOutcome {
    var result: CleanResult
    var diskBefore: DiskInfo
    var diskAfter: DiskInfo
    var title: String
}

/// One entry in the Activity timeline.
struct ActivityEvent: Identifiable {
    let id = UUID()
    let date: Date
    let icon: String
    let title: String
    let detail: String
    let tint: Color
}

@MainActor
final class ScannerViewModel: ObservableObject {
    @Published var categories: [JunkCategory]
    @Published var isScanning = false
    @Published var currentlyScanning: JunkCategoryKind? = nil
    @Published var scanProgress: Double = 0
    @Published var lastScanDate: Date? = nil
    @Published var lastScanSkipped: Int = 0
    @Published var lastScanSkippedDetails: [SkippedPath] = []
    @Published var permissionStatus: PermissionStatus = PermissionsHelper.status()
    @Published var activityLog: [ActivityEvent] = []

    private var scanTask: Task<Void, Never>?

    /// How many category scans may be in flight at once. Scanning is ~97% I/O wait,
    /// so overlapping walks multiply throughput instead of competing for CPU — but an
    /// unbounded fan-out would queue every category against one disk at the same time.
    private static let maxConcurrentScans = 6

    private func log(_ icon: String, _ title: String, _ detail: String, _ tint: Color) {
        activityLog.insert(ActivityEvent(date: Date(), icon: icon, title: title, detail: detail, tint: tint), at: 0)
        if activityLog.count > 40 { activityLog.removeLast(activityLog.count - 40) }
    }

    @Published var lastOutcome: CleanOutcome? = nil
    @Published var showCleanSummary = false
    @Published var hasFullDiskAccess: Bool = PermissionsHelper.hasFullDiskAccess()

    // Protection / threat scan
    @Published var threats: [Threat] = []
    @Published var isScanningThreats = false
    @Published var threatScanComplete = false

    /// Categories shown on the Cleanup page (regenerable junk).
    static let cleanupKinds: [JunkCategoryKind] = [
        .systemJunk, .userCache, .browserCache, .logs, .trash, .downloads, .xcode, .developerJunk, .tempFiles
    ]
    /// Categories shown on the Storage / clutter page.
    static let clutterKinds: [JunkCategoryKind] = [
        .largeOld, .installers, .nodeModules, .iosBackups, .largeFolders, .simulatorRuntimes
    ]

    init() {
        self.categories = JunkCategoryKind.allCases.map { JunkCategory(kind: $0) }
    }

    // MARK: Lookup

    func category(_ kind: JunkCategoryKind) -> JunkCategory? {
        categories.first { $0.kind == kind }
    }

    func binding(for kind: JunkCategoryKind) -> Binding<JunkCategory>? {
        guard let idx = categories.firstIndex(where: { $0.kind == kind }) else { return nil }
        return Binding(get: { self.categories[idx] }, set: { self.categories[idx] = $0 })
    }

    func categories(in kinds: [JunkCategoryKind]) -> [JunkCategory] {
        kinds.compactMap { kind in categories.first { $0.kind == kind } }
    }

    func hasResults(in kinds: [JunkCategoryKind]) -> Bool {
        let cats = categories(in: kinds)
        return !cats.isEmpty && cats.allSatisfy { $0.scanComplete }
    }

    func selectedBytes(in kinds: [JunkCategoryKind]) -> Int64 {
        categories(in: kinds).reduce(0) { $0 + $1.selectedSize }
    }
    func foundBytes(in kinds: [JunkCategoryKind]) -> Int64 {
        categories(in: kinds).reduce(0) { $0 + $1.totalSize }
    }
    func itemCount(in kinds: [JunkCategoryKind]) -> Int {
        categories(in: kinds).reduce(0) { $0 + $1.items.count }
    }
    func display(_ bytes: Int64) -> String {
        ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file)
    }

    // MARK: Scanning

    /// Start a scan as a cancellable task (so the UI can stop a long scan).
    func beginScan(kinds: [JunkCategoryKind]) {
        scanTask?.cancel()
        scanTask = Task { await startScan(kinds: kinds) }
    }

    func cancelScan() {
        scanTask?.cancel()
        isScanning = false
        currentlyScanning = nil
    }

    func startScan(kinds: [JunkCategoryKind]) async {
        guard !kinds.isEmpty, !isScanning else { return }
        isScanning = true
        scanProgress = 0
        permissionStatus = PermissionsHelper.status()
        hasFullDiskAccess = permissionStatus == .granted

        for i in categories.indices where kinds.contains(categories[i].kind) {
            categories[i].items = []
            categories[i].isScanning = false
            categories[i].scanComplete = false
        }

        let scanner = FileScanner.shared
        scanner.resetSkipCounter()
        let pending = categories.indices
            .filter { kinds.contains(categories[$0].kind) }
            .map { categories[$0].kind }
        let total = Double(pending.count)
        var completed = 0.0

        for i in categories.indices where kinds.contains(categories[i].kind) {
            categories[i].isScanning = true
        }

        // Categories are independent read-only walks, so they run concurrently and
        // each result is committed as it lands rather than in list order.
        await withTaskGroup(of: (JunkCategoryKind, [JunkItem]).self) { group in
            var launched = 0
            while launched < min(Self.maxConcurrentScans, pending.count) {
                let kind = pending[launched]
                group.addTask(priority: .utility) { (kind, Self.runScan(kind: kind, scanner: scanner)) }
                launched += 1
            }

            while let (kind, items) = await group.next() {
                if let i = categories.firstIndex(where: { $0.kind == kind }) {
                    categories[i].isScanning = false
                    // Don't commit partial results from a cancelled scan.
                    if !Task.isCancelled {
                        categories[i].items = items
                        categories[i].scanComplete = true
                    }
                }
                completed += 1
                scanProgress = completed / total

                if Task.isCancelled {
                    group.cancelAll()
                } else if launched < pending.count {
                    let next = pending[launched]
                    group.addTask(priority: .utility) { (next, Self.runScan(kind: next, scanner: scanner)) }
                    launched += 1
                }
            }
        }

        // A cancelled scan must not leave categories spinning in the UI.
        for i in categories.indices where categories[i].isScanning {
            categories[i].isScanning = false
        }

        lastScanSkipped = scanner.skippedCount
        lastScanSkippedDetails = scanner.skippedDetails
        permissionStatus = PermissionsHelper.status()
        hasFullDiskAccess = permissionStatus == .granted
        if !Task.isCancelled {
            lastScanDate = Date()
            let found = foundBytes(in: kinds)
            log("magnifyingglass", "Scan completed", "\(itemCount(in: kinds)) items · \(display(found)) found", Palette.teal)
        }
        currentlyScanning = nil
        isScanning = false
    }

    /// Runs one category's scan. `nonisolated` + `static` so it carries no main-actor
    /// isolation and can execute on a background executor inside the task group.
    nonisolated private static func runScan(kind: JunkCategoryKind, scanner: FileScanner) -> [JunkItem] {
        let home = FileManager.default.homeDirectoryForCurrentUser
        switch kind {
        case .systemJunk:
            return scanner.scanDirectories(["/Library/Caches/*"])
        case .userCache:
            return scanner.scanDirectories([
                "~/Library/Caches/*",
                "~/Library/Saved Application State/*",
                "~/Library/HTTPStorages/*",
                "~/Library/Application Support/CrashReporter/*",
                "~/Library/Developer/CoreSimulator/Caches/*",
                // Sandboxed App Store apps redirect their caches here (WhatsApp, etc.)
                "~/Library/Containers/*/Data/Library/Caches",
                "~/Library/Group Containers/*/Library/Caches",
                // Electron/Chromium desktop apps (Slack, Discord, Teams, VS Code…)
                "~/Library/Application Support/*/Cache",
                "~/Library/Application Support/*/Caches",
                "~/Library/Application Support/*/GPUCache",
                "~/Library/Application Support/*/Code Cache",
                "~/Library/Application Support/*/Service Worker/CacheStorage"
            ])
        case .browserCache:
            return scanner.scanBrowserCaches()
        case .logs:
            return scanner.scanDirectories([
                "~/Library/Logs/*",
                "/Library/Logs/*",
                "~/Library/Logs/DiagnosticReports/*"
            ])
        case .tempFiles:
            return scanner.scanDirectories(["/private/tmp/*", "/private/var/tmp/*"])
        case .downloads:
            return scanner.findLargeFiles(in: home.appendingPathComponent("Downloads"),
                                                minSize: 20 * 1024 * 1024, limit: 100)
        case .trash:
            return scanner.scanTrash()
        case .xcode:
            return scanner.scanDirectories([
                "~/Library/Developer/Xcode/DerivedData/*",
                "~/Library/Developer/Xcode/Archives/*",
                "~/Library/Developer/Xcode/iOS DeviceSupport/*",
                "~/Library/Developer/Xcode/watchOS DeviceSupport/*",
                "~/Library/Developer/Xcode/tvOS DeviceSupport/*",
                "~/Library/Developer/CoreSimulator/Devices/*",        // old iOS/watchOS simulators
                "~/Library/Developer/CoreSimulator/Caches/dyld/*"
            ])
        case .largeOld:
            return scanner.scanLargeOldFiles()
        case .installers:
            return scanner.scanInstallers()
        case .iosBackups:
            return scanner.scanIOSBackups()
        case .launchAgents:
            return scanner.scanLaunchAgents()
        case .loginItems:
            return scanner.scanLoginItems()
        case .installedApps:
            return scanner.scanInstalledApps()
        case .unusedApps:
            return scanner.scanInstalledApps(unusedAfterDays: 90)
        case .largeFolders:
            return scanner.scanLargeFolders()
        case .cloudFiles:
            return scanner.scanCloudFiles()
        case .developerJunk:
            return scanner.scanDirectories([
                "~/.npm/_cacache", "~/.bun/install/cache", "~/Library/Caches/Yarn", "~/.yarn/cache",
                "~/Library/pnpm/store", "~/.cache/pnpm", "~/Library/Caches/deno", "~/Library/Caches/typescript",
                "~/Library/Caches/ms-playwright", "~/Library/Caches/puppeteer", "~/.expo", "~/.electron",
                "~/.cache/uv", "~/.cache/pip", "~/Library/Caches/pip",
                "~/.cargo/registry/cache", "~/.cargo/registry/src", "~/.gradle/caches", "~/.m2/repository",
                "~/Library/Caches/go-build", "~/go/pkg/mod/cache/download",
                "~/Library/Caches/CocoaPods", "~/Library/Caches/Homebrew",
                "~/Library/Developer/Xcode/DerivedData/ModuleCache.noindex"
            ])
        case .nodeModules:
            return scanner.scanNodeModules()
        case .simulatorRuntimes:
            return scanner.scanSimulatorRuntimes()
        }
    }

    /// Main-actor callers must not run a scan inline: `runScan` is synchronous, so
    /// calling it from the main actor would block the UI for the whole walk.
    nonisolated private static func scanOffMain(_ kind: JunkCategoryKind) async -> [JunkItem] {
        await Task.detached(priority: .utility) {
            runScan(kind: kind, scanner: FileScanner.shared)
        }.value
    }

    // MARK: Cleaning

    @discardableResult
    func clean(category kind: JunkCategoryKind) async -> CleanResult {
        guard let idx = categories.firstIndex(where: { $0.kind == kind }) else { return CleanResult() }
        let items = categories[idx].selectedItems
        guard !items.isEmpty else { return CleanResult() }

        let result: CleanResult
        if kind.usesSimctl {
            result = await Cleaner.shared.deleteSimulatorRuntimes(items)
        } else if kind.permanentDelete {
            result = await Cleaner.shared.emptyContents(of: items)
        } else {
            result = await Cleaner.shared.trash(items)
        }
        categories[idx].isScanning = true
        let fresh = await Self.scanOffMain(kind)
        categories[idx].items = fresh
        categories[idx].isScanning = false
        return result
    }

    func cleanAndSummarize(kinds: [JunkCategoryKind], title: String) async {
        let before = DiskInfo.current()
        var total = CleanResult()
        for kind in kinds {
            guard let cat = categories.first(where: { $0.kind == kind }), cat.selectedCount > 0 else { continue }
            total = total + (await clean(category: kind))
        }
        let after = DiskInfo.current()
        presentOutcome(total, before: before, after: after, title: title)
    }

    func setSelection(in kind: JunkCategoryKind, to selected: Bool) {
        guard let idx = categories.firstIndex(where: { $0.kind == kind }) else { return }
        for i in categories[idx].items.indices { categories[idx].items[i].selected = selected }
    }

    func setSelection(item id: JunkItem.ID, in kind: JunkCategoryKind, to selected: Bool) {
        guard let idx = categories.firstIndex(where: { $0.kind == kind }),
              let j = categories[idx].items.firstIndex(where: { $0.id == id }) else { return }
        categories[idx].items[j].selected = selected
    }

    /// Trash a single row's item (table quick-action), then refresh that category.
    func trashSingle(_ item: JunkItem, in kind: JunkCategoryKind) async {
        let before = DiskInfo.current()
        let result: CleanResult
        if kind.usesSimctl { result = await Cleaner.shared.deleteSimulatorRuntimes([item]) }
        else if kind.permanentDelete { result = await Cleaner.shared.emptyContents(of: [item]) }
        else { result = await Cleaner.shared.trash([item]) }
        if let idx = categories.firstIndex(where: { $0.kind == kind }) {
            let fresh = await Self.scanOffMain(kind)
            categories[idx].items = fresh
        }
        let after = DiskInfo.current()
        presentOutcome(result, before: before, after: after, title: kind.rawValue)
    }

    // MARK: Protection / threat scan

    func scanThreats() async {
        guard !isScanningThreats else { return }
        isScanningThreats = true
        threatScanComplete = false
        hasFullDiskAccess = PermissionsHelper.hasFullDiskAccess()
        threats = await ThreatScanner.shared.scan()
        isScanningThreats = false
        threatScanComplete = true
    }

    func setThreatSelection(_ id: Threat.ID, to selected: Bool) {
        guard let idx = threats.firstIndex(where: { $0.id == id }) else { return }
        threats[idx].selected = selected
    }

    var selectedThreats: [Threat] { threats.filter { $0.selected && $0.removable } }
    func severityCount(_ severity: ThreatSeverity) -> Int { threats.filter { $0.severity == severity }.count }
    var displaySelectedThreatSize: String {
        display(selectedThreats.reduce(0) { $0 + $1.size })
    }

    func removeSelectedThreats() async {
        let items = selectedThreats.compactMap { t -> JunkItem? in
            guard let url = t.url else { return nil }
            return JunkItem(url: url, size: t.size)
        }
        guard !items.isEmpty else { return }
        let before = DiskInfo.current()
        let result = await Cleaner.shared.trash(items)
        let after = DiskInfo.current()
        await scanThreats()
        presentOutcome(result, before: before, after: after, title: "Threat removal")
    }

    // MARK: Uninstall bridge + outcome

    func recordUninstall(_ result: CleanResult, appURL: URL, appName: String, before: DiskInfo, after: DiskInfo) {
        for i in categories.indices { categories[i].items.removeAll { $0.url == appURL } }
        presentOutcome(result, before: before, after: after, title: "Uninstall \(appName)", show: false)
    }

    var hasPendingOutcome: Bool { lastOutcome != nil }

    func presentOutcome(_ result: CleanResult, before: DiskInfo, after: DiskInfo, title: String, show: Bool = true) {
        guard result.removedCount > 0 || !result.skipped.isEmpty else { return }
        lastOutcome = CleanOutcome(result: result, diskBefore: before, diskAfter: after, title: title)
        if result.removedCount > 0 {
            log(title.hasPrefix("Uninstall") ? "trash.square" : "sparkles", title,
                "\(result.removedCount) items · \(result.displayReclaimed) freed", Palette.success)
        }
        showCleanSummary = show
    }
}
