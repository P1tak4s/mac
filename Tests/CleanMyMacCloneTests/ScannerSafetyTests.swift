import XCTest
@testable import CleanMyMacClone

/// End-to-end proof that the scanner's safety gate actually filters results — a
/// "Cookies" file dropped into a scanned cache folder must never come back as a
/// deletable item, and nothing the scanner returns may be a protected path.
final class ScannerSafetyTests: XCTestCase {

    func testScannerNeverReturnsCredentialFiles() async throws {
        let fm = FileManager.default
        let root = URL(fileURLWithPath: NSTemporaryDirectory())
            .appendingPathComponent("scan-test-\(UUID().uuidString)")
        let cacheDir = root.appendingPathComponent("FakeAppCache")
        try fm.createDirectory(at: cacheDir, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: root) }

        // A genuine cache file and a credential file that must be protected.
        try Data(repeating: 0x1, count: 2048).write(to: cacheDir.appendingPathComponent("fontcache.bin"))
        try Data(repeating: 0x2, count: 2048).write(to: cacheDir.appendingPathComponent("Cookies"))

        let items = await FileScanner.shared.scanDirectories(["\(cacheDir.path)/*"])

        let names = items.map { $0.url.lastPathComponent }
        XCTAssertTrue(names.contains("fontcache.bin"), "cache file should be listed")
        XCTAssertFalse(names.contains("Cookies"), "credential file must never be listed")

        // Nothing the scanner returns may be hard-protected.
        for item in items {
            XCTAssertFalse(SafetyRules.isNeverDelete(item.url), "scanner leaked protected path: \(item.url.path)")
        }
    }

    func testSafeCacheItemsAreAutoSelected() async throws {
        let fm = FileManager.default
        let dir = URL(fileURLWithPath: NSTemporaryDirectory())
            .appendingPathComponent("sel-test-\(UUID().uuidString)")
        try fm.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: dir) }
        try Data(repeating: 0x3, count: 4096).write(to: dir.appendingPathComponent("blob.cache"))

        let items = await FileScanner.shared.scanDirectories(["\(dir.path)/*"], safety: .safe)
        XCTAssertEqual(items.count, 1)
        XCTAssertTrue(items.first?.selected ?? false, "safe cache items should default to selected")
        XCTAssertEqual(items.first?.safety, .safe)
    }

    func testBrowserCacheScanReturnsOnlyCacheLocations() async {
        // Whatever it finds on this machine, none of it may be a protected/profile path.
        let items = await FileScanner.shared.scanBrowserCaches()
        for item in items {
            XCTAssertTrue(item.url.path.contains("/Library/Caches/"),
                          "browser scan returned a non-cache path: \(item.url.path)")
            XCTAssertFalse(SafetyRules.isNeverDelete(item.url))
        }
    }
}
