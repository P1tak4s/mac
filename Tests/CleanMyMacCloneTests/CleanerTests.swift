import XCTest
@testable import CleanMyMacClone

/// The cleaner is the last line of defence. Even if a protected item somehow
/// reached it, it must refuse to delete and report why — without touching disk.
final class CleanerTests: XCTestCase {

    private var home: URL { FileManager.default.homeDirectoryForCurrentUser }

    func testTrashRefusesProtectedPath() async {
        let keychain = JunkItem(url: home.appendingPathComponent("Library/Keychains/login.keychain-db"), size: 1024)
        let result = await Cleaner.shared.trash([keychain])

        XCTAssertEqual(result.removedCount, 0)
        XCTAssertEqual(result.reclaimedBytes, 0)
        XCTAssertEqual(result.skipped.count, 1)
        XCTAssertNotNil(result.skipped.first?.reason)
    }

    func testTrashRefusesHomeRoot() async {
        let result = await Cleaner.shared.trash([JunkItem(url: home, size: 0)])
        XCTAssertEqual(result.removedCount, 0)
        XCTAssertEqual(result.skipped.count, 1)
    }

    func testCleanResultAddition() {
        let a = CleanResult(reclaimedBytes: 100, removedCount: 2, skipped: [])
        let b = CleanResult(reclaimedBytes: 50, removedCount: 1,
                            skipped: [SkippedPath(url: URL(fileURLWithPath: "/x"), reason: "nope")])
        let sum = a + b
        XCTAssertEqual(sum.reclaimedBytes, 150)
        XCTAssertEqual(sum.removedCount, 3)
        XCTAssertEqual(sum.skipped.count, 1)
    }
}
