import Foundation
import SwiftUI

/// Snapshot shown on the before/after summary screen after a clean.
struct CleanOutcome {
    var result: CleanResult
    var diskBefore: DiskInfo
    var diskAfter: DiskInfo
    var title: String
}

@MainActor
final class ScannerViewModel: ObservableObject {
    @Published var categories: [JunkCategory]
    @Published var isScanning = false
    @Published var currentlyScanning: JunkCategoryKind? = nil
    @Published var scanProgress: Double = 0
    @Published var selectedSection: AppSection = .smartCare

    /// Paths skipped during the last scan because of permission errors.
    @Published var lastScanSkipped: Int = 0
    /// Drives the before/after summary sheet.
    @Published var lastOutcome: CleanOutcome? = nil
    @Published var showCleanSummary = false
    /// Whether Full Disk Access appears to be granted (drives the onboarding banner).
    @Published var hasFullDiskAccess: Bool = PermissionsHelper.hasFullDiskAccess()

    // Protection / threat scan
    @Published var threats: [Threat] = []
    @Published var isScanningThreats = false
    @Published var threatScanComplete = false

    init() {
        self.categories = JunkCategoryKind.allCases.map { JunkCategory(kind: $0) }
    }

    // MARK: Section helpers

    func categories(in section: AppSection) -> [JunkCategory] {
        section.junkCategories.compactMap { kind in
            categories.first { $0.kind == kind }
        }
    }

    func hasResults(for section: AppSection) -> Bool {
        let cats = categories(in: section)
        return !cats.isEmpty && cats.allSatisfy { $0.scanComplete }
    }

    func totalSelectedBytes(for section: AppSection) -> Int64 {
        categories(in: section).reduce(0) { $0 + $1.selectedSize }
    }

    func displayTotalSelected(for section: AppSection) -> String {
        ByteCountFormatter.string(fromByteCount: totalSelectedBytes(for: section), countStyle: .file)
    }

    func totalFoundBytes(for section: AppSection) -> Int64 {
        categories(in: section).reduce(0) { $0 + $1.totalSize }
    }

    func displayTotalFound(for section: AppSection) -> String {
        ByteCountFormatter.string(fromByteCount: totalFoundBytes(for: section), countStyle: .file)
    }

    // MARK: Scanning

    func startScan(for section: AppSection) async {
        let kinds = section.junkCategories
        guard !kinds.isEmpty, !isScanning else { return }
        isScanning = true
        scanProgress = 0
        hasFullDiskAccess = PermissionsHelper.hasFullDiskAccess()

        for i in categories.indices where kinds.contains(categories[i].kind) {
            categories[i].items = []
            categories[i].isScanning = false
            categories[i].scanComplete = false
        }

        let scanner = FileScanner.shared
        await scanner.resetSkipCounter()
        let indices = categories.indices.filter { kinds.contains(categories[$0].kind) }
        let total = Double(indices.count)

        // Reuse results within a pass — e.g. derive Unused Apps from the already
        // sized Applications list instead of sizing every bundle a second time.
        var scannedThisPass: [JunkCategoryKind: [JunkItem]] = [:]

        for (n, i) in indices.enumerated() {
            let kind = categories[i].kind
            currentlyScanning = kind
            categories[i].isScanning = true

            let items: [JunkItem]
            if kind == .unusedApps, let apps = scannedThisPass[.installedApps] {
                items = Self.deriveUnusedApps(from: apps, minDays: 90)
            } else {
                items = await scan(kind: kind, scanner: scanner)
            }

            scannedThisPass[kind] = items
            categories[i].items = items
            categories[i].isScanning = false
            categories[i].scanComplete = true
            scanProgress = Double(n + 1) / total
        }

        lastScanSkipped = await scanner.skippedCount
        currentlyScanning = nil
        isScanning = false
    }

    /// Filter an already-sized app list down to ones untouched for `minDays`
    /// (or with no recorded usage), oldest first.
    static func deriveUnusedApps(from apps: [JunkItem], minDays: Int) -> [JunkItem] {
        apps.filter { item in
            guard let days = FileAnalyzer.daysSince(item.lastUsed) else { return true }
            return days >= minDays
        }
        .sorted { ($0.lastUsed ?? .distantPast) < ($1.lastUsed ?? .distantPast) }
    }

    private func scan(kind: JunkCategoryKind, scanner: FileScanner) async -> [JunkItem] {
        switch kind {
        case .systemJunk:
            return await scanner.scanDirectories([
                "/Library/Caches/*",
                "/Library/Logs/*",
                "/private/tmp/*",
                "/private/var/tmp/*"
            ])
        case .userCache:
            return await scanner.scanDirectories([
                "~/Library/Caches/*",
                "~/Library/Logs/*",
                "~/Library/Saved Application State/*",
                "~/Library/HTTPStorages/*",
                "~/Library/Application Support/CrashReporter/*",
                "~/Library/Logs/DiagnosticReports/*",
                "~/Library/Developer/CoreSimulator/Caches/*"
            ])
        case .browserCache:
            return await scanner.scanBrowserCaches()
        case .trash:
            return await scanner.scanTrash()
        case .xcode:
            return await scanner.scanDirectories([
                "~/Library/Developer/Xcode/DerivedData/*",
                "~/Library/Developer/Xcode/Archives/*",
                "~/Library/Developer/Xcode/iOS DeviceSupport/*",
                "~/Library/Developer/Xcode/watchOS DeviceSupport/*",
                "~/Library/Developer/Xcode/tvOS DeviceSupport/*"
            ])
        case .largeOld:
            return await scanner.scanLargeOldFiles()
        case .installers:
            return await scanner.scanInstallers()
        case .iosBackups:
            return await scanner.scanIOSBackups()
        case .launchAgents:
            return await scanner.scanLaunchAgents()
        case .loginItems:
            return await scanner.scanLoginItems()
        case .installedApps:
            return await scanner.scanInstalledApps()
        case .unusedApps:
            return await scanner.scanInstalledApps(unusedAfterDays: 90)
        case .largeFolders:
            return await scanner.scanLargeFolders()
        case .cloudFiles:
            return await scanner.scanCloudFiles()
        case .developerJunk:
            return await scanner.scanDirectories([
                "~/.npm/_cacache",
                "~/.bun/install/cache",
                "~/Library/Caches/Yarn",
                "~/.yarn/cache",
                "~/Library/pnpm/store",
                "~/.cache/pnpm",
                "~/Library/Caches/deno",
                "~/Library/Caches/typescript",
                "~/Library/Caches/ms-playwright",
                "~/Library/Caches/puppeteer",
                "~/.expo",
                "~/.electron",
                "~/.cache/uv",
                "~/.cache/pip",
                "~/Library/Caches/pip",
                "~/.cargo/registry/cache",
                "~/.cargo/registry/src",
                "~/.gradle/caches",
                "~/.m2/repository",
                "~/Library/Caches/go-build",
                "~/go/pkg/mod/cache/download",
                "~/Library/Caches/CocoaPods",
                "~/Library/Caches/Homebrew",
                "~/Library/Developer/Xcode/DerivedData/ModuleCache.noindex"
            ])
        case .nodeModules:
            return await scanner.scanNodeModules()
        case .simulatorRuntimes:
            return await scanner.scanSimulatorRuntimes()
        }
    }

    // MARK: Reset / cleaning

    func reset(section: AppSection) {
        for i in categories.indices where section.junkCategories.contains(categories[i].kind) {
            categories[i] = JunkCategory(kind: categories[i].kind)
        }
    }

    /// Delete the selected items of one category and refresh it. Returns what was freed.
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
        let fresh = await scan(kind: kind, scanner: FileScanner.shared)
        categories[idx].items = fresh
        categories[idx].isScanning = false
        return result
    }

    /// Clean a single category and present the before/after summary.
    func cleanAndSummarize(category kind: JunkCategoryKind) async {
        let before = DiskInfo.current()
        let result = await clean(category: kind)
        let after = DiskInfo.current()
        presentOutcome(result, before: before, after: after, title: kind.rawValue)
    }

    /// Clean every selected category in a section and present a combined summary.
    func cleanAllSelected(in section: AppSection) async {
        let before = DiskInfo.current()
        var total = CleanResult()
        for kind in section.junkCategories {
            guard let cat = categories.first(where: { $0.kind == kind }), cat.selectedCount > 0 else { continue }
            total = total + (await clean(category: kind))
        }
        let after = DiskInfo.current()
        presentOutcome(total, before: before, after: after, title: section.heroTitle)
    }

    /// Called by the uninstaller sheet: drop the app from any list it appears in and
    /// stage the before/after summary. The sheet shows it once it has dismissed
    /// itself (`showCleanSummary` is flipped separately) to avoid a sheet-swap race.
    func recordUninstall(_ result: CleanResult, appURL: URL, appName: String, before: DiskInfo, after: DiskInfo) {
        for i in categories.indices {
            categories[i].items.removeAll { $0.url == appURL }
        }
        presentOutcome(result, before: before, after: after, title: "Uninstall \(appName)", show: false)
    }

    /// True when a staged outcome is waiting to be presented (used after the
    /// uninstall sheet dismisses).
    var hasPendingOutcome: Bool { lastOutcome != nil }

    private func presentOutcome(_ result: CleanResult, before: DiskInfo, after: DiskInfo, title: String, show: Bool = true) {
        guard result.removedCount > 0 || !result.skipped.isEmpty else { return }
        lastOutcome = CleanOutcome(result: result, diskBefore: before, diskAfter: after, title: title)
        showCleanSummary = show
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
    var threatCount: Int { threats.count }
    var selectedThreatSize: Int64 { selectedThreats.reduce(0) { $0 + $1.size } }
    var displaySelectedThreatSize: String {
        ByteCountFormatter.string(fromByteCount: selectedThreatSize, countStyle: .file)
    }

    func severityCount(_ severity: ThreatSeverity) -> Int {
        threats.filter { $0.severity == severity }.count
    }

    /// Quarantine the selected, removable threats to the Trash, then rescan.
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

    // MARK: Selection helpers

    func setSelection(in kind: JunkCategoryKind, to selected: Bool) {
        guard let idx = categories.firstIndex(where: { $0.kind == kind }) else { return }
        for i in categories[idx].items.indices {
            categories[idx].items[i].selected = selected
        }
    }
}
