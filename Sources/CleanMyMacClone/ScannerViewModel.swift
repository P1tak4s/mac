import Foundation
import SwiftUI

@MainActor
final class ScannerViewModel: ObservableObject {
    @Published var categories: [JunkCategory]
    @Published var isScanning = false
    @Published var currentlyScanning: JunkCategoryKind? = nil
    @Published var scanProgress: Double = 0
    @Published var selectedSection: AppSection = .smartCare

    init() {
        self.categories = JunkCategoryKind.allCases.map { JunkCategory(kind: $0) }
    }

    // MARK: Section helpers

    func categories(in section: AppSection) -> [JunkCategory] {
        section.junkCategories.compactMap { kind in
            categories.first { $0.kind == kind }
        }
    }

    func bindingCategories(in section: AppSection) -> [Binding<JunkCategory>] {
        section.junkCategories.compactMap { kind in
            guard let idx = categories.firstIndex(where: { $0.kind == kind }) else { return nil }
            return Binding(
                get: { self.categories[idx] },
                set: { self.categories[idx] = $0 }
            )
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

    var displayTotalSelectedGlobal: String {
        let total = categories.reduce(0) { $0 + $1.selectedSize }
        return ByteCountFormatter.string(fromByteCount: total, countStyle: .file)
    }

    // MARK: Scanning

    func startScan(for section: AppSection) async {
        let kinds = section.junkCategories
        guard !kinds.isEmpty, !isScanning else { return }
        isScanning = true
        scanProgress = 0

        for i in categories.indices where kinds.contains(categories[i].kind) {
            categories[i].items = []
            categories[i].isScanning = false
            categories[i].scanComplete = false
        }

        let scanner = FileScanner.shared
        let indices = categories.indices.filter { kinds.contains(categories[$0].kind) }
        let total = Double(indices.count)

        for (n, i) in indices.enumerated() {
            currentlyScanning = categories[i].kind
            categories[i].isScanning = true
            let items = await scan(kind: categories[i].kind, scanner: scanner)
            categories[i].items = items
            categories[i].isScanning = false
            categories[i].scanComplete = true
            scanProgress = Double(n + 1) / total
        }

        currentlyScanning = nil
        isScanning = false
    }

    private func scan(kind: JunkCategoryKind, scanner: FileScanner) async -> [JunkItem] {
        switch kind {
        case .systemJunk:
            return await scanner.scanDirectories([
                "~/Library/Caches/*",
                "/Library/Caches/*",
                "~/Library/Logs/*",
                "/Library/Logs/*",
                "/private/tmp/*",
                "/private/var/tmp/*",
                "~/Library/Saved Application State/*",
                "~/Library/Developer/CoreSimulator/Caches/*"
            ])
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
        case .mail:
            return await scanner.scanDirectories([
                "~/Library/Mail/V*/*/Attachments"
            ])
        case .largeOld:
            return await scanner.findLargeFiles(in: FileManager.default.homeDirectoryForCurrentUser)
        case .launchAgents:
            return await scanner.scanLaunchAgents()
        case .loginItems:
            return await scanner.scanLoginItems()
        case .installedApps:
            return await scanner.scanInstalledApps()
        case .largeFolders:
            return await scanner.scanLargeFolders()
        case .cloudFiles:
            return await scanner.scanCloudFiles()
        }
    }

    // MARK: Reset / cleaning

    func reset(section: AppSection) {
        for i in categories.indices where section.junkCategories.contains(categories[i].kind) {
            categories[i] = JunkCategory(kind: categories[i].kind)
        }
    }

    func clean(category kind: JunkCategoryKind) async {
        guard let idx = categories.firstIndex(where: { $0.kind == kind }) else { return }
        let items = categories[idx].selectedItems
        guard !items.isEmpty else { return }
        if kind.permanentDelete {
            _ = await FileScanner.shared.emptyContents(of: items)
        } else {
            _ = await FileScanner.shared.trashItems(items)
        }
        categories[idx].isScanning = true
        let fresh = await scan(kind: kind, scanner: FileScanner.shared)
        categories[idx].items = fresh
        categories[idx].isScanning = false
    }

    func cleanAllSelected(in section: AppSection) async {
        for kind in section.junkCategories {
            guard let cat = categories.first(where: { $0.kind == kind }) else { continue }
            if cat.selectedCount > 0 {
                await clean(category: kind)
            }
        }
    }

    // MARK: Selection helpers

    func setSelection(in kind: JunkCategoryKind, to selected: Bool) {
        guard let idx = categories.firstIndex(where: { $0.kind == kind }) else { return }
        for i in categories[idx].items.indices {
            categories[idx].items[i].selected = selected
        }
    }
}
