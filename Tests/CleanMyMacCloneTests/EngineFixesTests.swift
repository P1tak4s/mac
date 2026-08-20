import XCTest
import Darwin
@testable import CleanMyMacClone

/// Tests for the cleanup-engine reliability fixes: package-aware sizing, symlink &
/// hard-link handling, hidden-file inclusion, trash move + protected refusal,
/// permission status, and the expanded uninstaller matching.
final class EngineFixesTests: XCTestCase {

    private let fm = FileManager.default

    private func tempDir() throws -> URL {
        let dir = URL(fileURLWithPath: NSTemporaryDirectory())
            .appendingPathComponent("engine-test-\(UUID().uuidString)")
        try fm.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }
    private func write(_ bytes: Int, to url: URL) throws {
        try Data(repeating: 0xAB, count: bytes).write(to: url)
    }

    // MARK: directorySize — counts INTO package bundles (the headline bug)

    func testDirectorySizeRecursesIntoPackageBundle() async throws {
        let root = try tempDir(); defer { try? fm.removeItem(at: root) }
        let app = root.appendingPathComponent("Fake.app")
        let macos = app.appendingPathComponent("Contents/MacOS")
        try fm.createDirectory(at: macos, withIntermediateDirectories: true)
        try write(64 * 1024, to: macos.appendingPathComponent("Fake"))   // 64 KB inside the package

        let size = FileScanner.shared.directorySize(at: app)
        XCTAssertGreaterThanOrEqual(size, 64 * 1024, "package contents must be counted, not skipped")
    }

    // MARK: symlinks are never followed or counted

    func testDirectorySizeSkipsSymlinks() async throws {
        let root = try tempDir(); defer { try? fm.removeItem(at: root) }
        let real = root.appendingPathComponent("real.bin")
        try write(64 * 1024, to: real)
        try fm.createSymbolicLink(at: root.appendingPathComponent("link.bin"), withDestinationURL: real)

        let size = FileScanner.shared.directorySize(at: root)
        // Only the real file counts (~64 KB), not the symlink target again.
        XCTAssertGreaterThanOrEqual(size, 64 * 1024)
        XCTAssertLessThan(size, 128 * 1024, "symlink target must not be double-counted")
    }

    // MARK: hard links counted once

    func testDirectorySizeDedupesHardLinks() async throws {
        let root = try tempDir(); defer { try? fm.removeItem(at: root) }
        let a = root.appendingPathComponent("a.bin")
        try write(80 * 1024, to: a)
        try fm.linkItem(at: a, to: root.appendingPathComponent("b.bin"))   // hard link, same inode

        let size = FileScanner.shared.directorySize(at: root)
        XCTAssertGreaterThanOrEqual(size, 80 * 1024)
        XCTAssertLessThan(size, 160 * 1024, "hard-linked file must be counted once")
    }

    // MARK: hidden files ARE counted and ARE discovered

    func testDirectorySizeIncludesHiddenFiles() async throws {
        let root = try tempDir(); defer { try? fm.removeItem(at: root) }
        try write(48 * 1024, to: root.appendingPathComponent(".hidden.bin"))
        let size = FileScanner.shared.directorySize(at: root)
        XCTAssertGreaterThanOrEqual(size, 48 * 1024)
    }

    func testScanDirectoriesDiscoversHiddenEntries() async throws {
        let root = try tempDir(); defer { try? fm.removeItem(at: root) }
        try write(20 * 1024, to: root.appendingPathComponent(".DS_Store"))
        try write(20 * 1024, to: root.appendingPathComponent("visible.log"))

        let items = FileScanner.shared.scanDirectories(["\(root.path)/*"])
        let names = Set(items.map { $0.url.lastPathComponent })
        XCTAssertTrue(names.contains(".DS_Store"), "hidden dot-files must be discovered")
        XCTAssertTrue(names.contains("visible.log"))
    }

    // MARK: Trash — move succeeds and is verified

    func testTrashMovesFileAndVerifies() async throws {
        let root = try tempDir(); defer { try? fm.removeItem(at: root) }
        let file = root.appendingPathComponent("junk.bin")
        try write(16 * 1024, to: file)

        let result = await Cleaner.shared.trash([JunkItem(url: file, size: 16 * 1024)])
        XCTAssertEqual(result.removedCount, 1)
        XCTAssertTrue(result.skipped.isEmpty)
        XCTAssertFalse(fm.fileExists(atPath: file.path), "source must be gone after move to Trash")
    }

    // MARK: Trash — protected paths are refused (defense in depth)

    func testTrashRefusesProtectedPath() async throws {
        let keychain = fm.homeDirectoryForCurrentUser.appendingPathComponent("Library/Keychains/login.keychain-db")
        let result = await Cleaner.shared.trash([JunkItem(url: keychain, size: 1)])
        XCTAssertEqual(result.removedCount, 0, "must never trash a protected location")
        XCTAssertEqual(result.skipped.count, 1)
    }

    // MARK: Permissions — tri-state never crashes and returns a valid value

    func testPermissionStatusIsValid() {
        let status = PermissionsHelper.status()
        XCTAssertTrue([PermissionStatus.granted, .limited, .missing].contains(status))
    }

    // MARK: Uninstaller matching — ByHost + executable name, still precise

    func testUninstallMatchesByHostAndExecutable() {
        let u = AppUninstaller.shared
        // ByHost: com.foo.bar.<UUID>.plist
        XCTAssertTrue(u.matches("com.acme.widget.AB12CD34-0000.plist", bundleID: "com.acme.widget", appName: "Widget"))
        // Executable name exact match
        XCTAssertTrue(u.matches("WidgetCore", bundleID: nil, appName: "Widget", execName: "WidgetCore"))
        // Still precise: a different app is not swept up
        XCTAssertFalse(u.matches("Widget Pro", bundleID: "com.acme.widget", appName: "Widget", execName: "WidgetCore"))
        XCTAssertFalse(u.matches("com.acme.widgetpro", bundleID: "com.acme.widget", appName: "Widget"))
    }

    // MARK: Simulator detection runs without crashing and is internally consistent

    func testSimulatorScanConsistent() async {
        let items = FileScanner.shared.scanSimulatorRuntimes()
        for item in items {
            XCTAssertNotNil(item.simctlID)
            XCTAssertGreaterThan(item.size, 0)
        }
    }

    // MARK: Traversal pruning — dependency trees must not be walked or reported

    func testFindLargeFilesPrunesNoiseDirectories() throws {
        let root = try tempDir(); defer { try? fm.removeItem(at: root) }

        // A big file buried in a dependency tree, and one the user actually owns.
        let noise = root.appendingPathComponent("project/node_modules/pkg")
        try fm.createDirectory(at: noise, withIntermediateDirectories: true)
        try write(2 * 1024 * 1024, to: noise.appendingPathComponent("blob.bin"))
        try write(2 * 1024 * 1024, to: root.appendingPathComponent("holiday.mov"))

        let items = FileScanner.shared.findLargeFiles(in: root, minSize: 1024 * 1024, limit: 50)
        let names = Set(items.map { $0.url.lastPathComponent })

        XCTAssertTrue(names.contains("holiday.mov"), "a real user file must still be found")
        XCTAssertFalse(names.contains("blob.bin"), "node_modules must be pruned, not reported")
    }

    func testFindLargeFilesHonoursExcludedRoots() throws {
        let root = try tempDir(); defer { try? fm.removeItem(at: root) }

        let owned = root.appendingPathComponent("Caches")           // "another category owns this"
        try fm.createDirectory(at: owned, withIntermediateDirectories: true)
        try write(2 * 1024 * 1024, to: owned.appendingPathComponent("cached.bin"))
        try write(2 * 1024 * 1024, to: root.appendingPathComponent("keep.bin"))

        let items = FileScanner.shared.findLargeFiles(
            in: root, minSize: 1024 * 1024, limit: 50, excludedRoots: [owned]
        )
        let names = Set(items.map { $0.url.lastPathComponent })

        XCTAssertTrue(names.contains("keep.bin"))
        XCTAssertFalse(names.contains("cached.bin"),
                       "excluded subtree must not be double-counted here")
    }

    // MARK: Category wiring — a category nothing scans is dead code

    /// `beginScan` is only ever called with `cleanupKinds` or `clutterKinds`, so a
    /// kind missing from both never runs no matter how complete its scan and clean
    /// code is. Simulator Runtimes sat like that: fully implemented, never scanned,
    /// hiding 8 GB. This pins the remaining gaps so a new one can't appear silently.
    @MainActor
    func testNoNewOrphanedCategories() {
        // Reachable through their own pages rather than the category lists.
        let handledByOtherPages: Set<JunkCategoryKind> = [
            .loginItems, .installedApps, .launchAgents
        ]
        // Known gaps: scan + clean logic exists, but no page scans them yet.
        let knownGaps: Set<JunkCategoryKind> = [.cloudFiles, .unusedApps]

        let wired = Set(ScannerViewModel.cleanupKinds + ScannerViewModel.clutterKinds)
        let orphans = Set(JunkCategoryKind.allCases)
            .subtracting(wired)
            .subtracting(handledByOtherPages)
            .subtracting(knownGaps)

        XCTAssertTrue(
            orphans.isEmpty,
            "these categories can scan and clean but no page ever scans them: "
                + orphans.map(\.rawValue).sorted().joined(separator: ", ")
        )
    }

    @MainActor
    func testSimulatorRuntimesIsScannedByTheStoragePage() {
        XCTAssertTrue(ScannerViewModel.clutterKinds.contains(.simulatorRuntimes),
                      "Simulator Runtimes must be reachable, it is usually the largest single win")
    }
}
