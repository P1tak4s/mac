import XCTest
@testable import CleanMyMacClone

/// Leftover-name matching must be precise: catch an app's own files, never sweep up
/// a neighbour's just because the name starts the same.
final class AppUninstallerMatchTests: XCTestCase {

    private let u = AppUninstaller.shared

    func testMatchesExactBundleID() {
        XCTAssertTrue(u.matches("com.acme.widget", bundleID: "com.acme.widget", appName: "Widget"))
    }

    func testMatchesBundleIDPlist() {
        XCTAssertTrue(u.matches("com.acme.widget.plist", bundleID: "com.acme.widget", appName: "Widget"))
    }

    func testMatchesBundleIDHelperSuffix() {
        XCTAssertTrue(u.matches("com.acme.widget.helper", bundleID: "com.acme.widget", appName: "Widget"))
        XCTAssertTrue(u.matches("com.acme.widget.savedState", bundleID: "com.acme.widget", appName: "Widget"))
    }

    func testDoesNotMatchSimilarBundleID() {
        // "com.acme.widgetpro" must not match "com.acme.widget".
        XCTAssertFalse(u.matches("com.acme.widgetpro", bundleID: "com.acme.widget", appName: "Widget"))
    }

    func testMatchesDisplayNameExactlyOnly() {
        XCTAssertTrue(u.matches("Widget", bundleID: nil, appName: "Widget"))
        XCTAssertTrue(u.matches("widget", bundleID: nil, appName: "Widget"))   // case-insensitive
        XCTAssertFalse(u.matches("Widget Pro", bundleID: nil, appName: "Widget"))
        XCTAssertFalse(u.matches("MyWidget", bundleID: nil, appName: "Widget"))
    }
}
