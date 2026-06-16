import XCTest
@testable import CleanMyMacClone

/// Smoke test: the real scan runs against this machine without crashing and its
/// output is internally consistent (removable iff the path is actually deletable).
final class ThreatScannerTests: XCTestCase {

    func testScanCompletesAndIsConsistent() async {
        let threats = await ThreatScanner.shared.scan()
        // No assertion on count — a clean machine returns []. Just prove consistency.
        for t in threats {
            if t.removable {
                XCTAssertNotNil(t.url)
                XCTAssertTrue(SafetyRules.canDelete(t.url!).allowed)
            }
            XCTAssertFalse(t.title.isEmpty)
            XCTAssertFalse(t.reason.isEmpty)
        }
    }
}
