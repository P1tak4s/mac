import Foundation
import SwiftUI

@MainActor
final class ScannerViewModel: ObservableObject {
    @Published var categories: [JunkCategory]
    @Published var isScanning = false
    @Published var currentlyScanning: JunkCategoryKind? = nil
    @Published var scanProgress: Double = 0
    @Published var selectedCategory: JunkCategoryKind? = nil

    init() {
        self.categories = JunkCategoryKind.allCases.map { JunkCategory(kind: $0) }
    }

    var totalToFree: Int64 {
        categories.reduce(0) { $0 + $1.totalSize }
    }

    var displayTotalToFree: String {
        ByteCountFormatter.string(fromByteCount: totalToFree, countStyle: .file)
    }

    var totalSelected: Int64 {
        categories.reduce(0) { $0 + $1.selectedSize }
    }

    var displayTotalSelected: String {
        ByteCountFormatter.string(fromByteCount: totalSelected, countStyle: .file)
    }

    var hasAnyResults: Bool {
        categories.contains { !$0.items.isEmpty }
    }

    // MARK: Scan

    func startScan() async {
        guard !isScanning else { return }
        isScanning = true
        scanProgress = 0
        for i in categories.indices {
            categories[i].items = []
            categories[i].isScanning = false
            categories[i].scanComplete = false
        }

        let scanner = FileScanner.shared
        let total = Double(categories.count)

        for i in categories.indices {
            currentlyScanning = categories[i].kind
            categories[i].isScanning = true
            let kind = categories[i].kind
            let items = await scan(kind: kind, scanner: scanner)
            categories[i].items = items
            categories[i].isScanning = false
            categories[i].scanComplete = true
            scanProgress = Double(i + 1) / total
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
        }
    }

    // MARK: Reset / cleaning

    func reset() {
        categories = JunkCategoryKind.allCases.map { JunkCategory(kind: $0) }
        scanProgress = 0
        currentlyScanning = nil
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

    func cleanAllSelected() async {
        for cat in categories where cat.selectedCount > 0 {
            await clean(category: cat.kind)
        }
    }

    // MARK: Selection helpers

    func setSelection(in kind: JunkCategoryKind, to selected: Bool) {
        guard let idx = categories.firstIndex(where: { $0.kind == kind }) else { return }
        for i in categories[idx].items.indices {
            categories[idx].items[i].selected = selected
        }
    }

    func toggleSelection(of itemId: UUID, in kind: JunkCategoryKind) {
        guard let cIdx = categories.firstIndex(where: { $0.kind == kind }),
              let iIdx = categories[cIdx].items.firstIndex(where: { $0.id == itemId }) else { return }
        categories[cIdx].items[iIdx].selected.toggle()
    }
}
