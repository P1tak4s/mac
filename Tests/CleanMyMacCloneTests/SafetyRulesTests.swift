import XCTest
@testable import CleanMyMacClone

/// The most important tests in the project: proof that protected and personal
/// locations can never be marked deletable.
final class SafetyRulesTests: XCTestCase {

    private var home: URL { FileManager.default.homeDirectoryForCurrentUser }

    // MARK: Component-wise containment

    func testIsWithinExactAndNested() {
        let docs = home.appendingPathComponent("Documents")
        XCTAssertTrue(SafetyRules.isWithin(docs, docs))
        XCTAssertTrue(SafetyRules.isWithin(docs.appendingPathComponent("taxes/2025.pdf"), docs))
    }

    func testIsWithinRejectsSiblingPrefix() {
        // The classic substring bug: "Documents-old" must NOT count as inside "Documents".
        let docs = home.appendingPathComponent("Documents")
        let lookalike = home.appendingPathComponent("Documents-old")
        XCTAssertFalse(SafetyRules.isWithin(lookalike, docs))
    }

    // MARK: Never-delete

    func testKeychainIsNeverDeletable() {
        let kc = home.appendingPathComponent("Library/Keychains/login.keychain-db")
        XCTAssertTrue(SafetyRules.isNeverDelete(kc))
    }

    func testMailAndMessagesNeverDeletable() {
        XCTAssertTrue(SafetyRules.isNeverDelete(home.appendingPathComponent("Library/Mail/V10/INBOX")))
        XCTAssertTrue(SafetyRules.isNeverDelete(home.appendingPathComponent("Library/Messages/chat.db")))
    }

    func testSystemDirsNeverDeletable() {
        XCTAssertTrue(SafetyRules.isNeverDelete(URL(fileURLWithPath: "/System/Library/Foo")))
        XCTAssertTrue(SafetyRules.isNeverDelete(URL(fileURLWithPath: "/usr/bin/swift")))
    }

    func testVolumeRootAndHomeRootNeverDeletable() {
        XCTAssertTrue(SafetyRules.isNeverDelete(URL(fileURLWithPath: "/")))
        XCTAssertTrue(SafetyRules.isNeverDelete(home))
    }

    func testCredentialFilenamesNeverDeletableAnywhere() {
        // Even if it somehow showed up inside a cache folder.
        let stray = home.appendingPathComponent("Library/Caches/SomeApp/Cookies")
        XCTAssertTrue(SafetyRules.isNeverDelete(stray))
        let loginData = home.appendingPathComponent("Library/Caches/Chrome/Login Data")
        XCTAssertTrue(SafetyRules.isNeverDelete(loginData))
    }

    func testOrdinaryCacheIsDeletable() {
        let cache = home.appendingPathComponent("Library/Caches/com.example.app/fontcache.bin")
        XCTAssertFalse(SafetyRules.isNeverDelete(cache))
        XCTAssertTrue(SafetyRules.canDelete(cache).allowed)
    }

    // MARK: Protected user data (review-only, not hard-blocked)

    func testPersonalFoldersAreProtectedUserData() {
        for folder in ["Documents", "Desktop", "Pictures", "Music", "Movies"] {
            let url = home.appendingPathComponent("\(folder)/sample.bin")
            XCTAssertTrue(SafetyRules.isProtectedUserData(url), "\(folder) should be protected")
        }
    }

    func testCacheIsNotProtectedUserData() {
        let cache = home.appendingPathComponent("Library/Caches/x")
        XCTAssertFalse(SafetyRules.isProtectedUserData(cache))
    }

    // MARK: Effective level

    func testSafeCategoryInPersonalFolderBecomesReview() {
        let url = home.appendingPathComponent("Documents/big.cache")
        XCTAssertEqual(SafetyRules.level(for: url, categoryDefault: .safe), .review)
    }

    func testSafeCategoryInCacheStaysSafe() {
        let url = home.appendingPathComponent("Library/Caches/app/data.bin")
        XCTAssertEqual(SafetyRules.level(for: url, categoryDefault: .safe), .safe)
    }

    func testReviewCategoryAlwaysReview() {
        let url = home.appendingPathComponent("Library/Caches/app/data.bin")
        XCTAssertEqual(SafetyRules.level(for: url, categoryDefault: .review), .review)
    }

    // MARK: canDelete gate

    func testCanDeleteBlocksProtectedReturnsReason() {
        let kc = home.appendingPathComponent("Library/Keychains/login.keychain-db")
        let verdict = SafetyRules.canDelete(kc)
        XCTAssertFalse(verdict.allowed)
        XCTAssertNotNil(verdict.reason)
    }
}
