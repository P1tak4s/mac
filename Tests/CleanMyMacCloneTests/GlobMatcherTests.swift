import XCTest
@testable import CleanMyMacClone

final class GlobMatcherTests: XCTestCase {

    func testStarMatchesSuffix() {
        XCTAssertTrue(GlobMatcher.matches("photo.txt", pattern: "*.txt"))
        XCTAssertFalse(GlobMatcher.matches("photo.txtx", pattern: "*.txt"))
    }

    func testStarMatchesAnything() {
        XCTAssertTrue(GlobMatcher.matches("anything-here", pattern: "*"))
        XCTAssertTrue(GlobMatcher.matches("", pattern: "*"))
    }

    func testQuestionMatchesSingleChar() {
        XCTAssertTrue(GlobMatcher.matches("abc", pattern: "a?c"))
        XCTAssertFalse(GlobMatcher.matches("ac", pattern: "a?c"))
        XCTAssertFalse(GlobMatcher.matches("abbc", pattern: "a?c"))
    }

    func testLiteralDotIsEscaped() {
        // A non-wildcard "." must match only a literal dot, not any character.
        XCTAssertTrue(GlobMatcher.matches("a.b", pattern: "a.b"))
        XCTAssertFalse(GlobMatcher.matches("axb", pattern: "a.b"))
    }

    func testPrefixGlob() {
        XCTAssertTrue(GlobMatcher.matches("com.apple.Safari", pattern: "com.apple.*"))
        XCTAssertFalse(GlobMatcher.matches("org.mozilla.firefox", pattern: "com.apple.*"))
    }
}
