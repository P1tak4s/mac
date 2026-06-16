import XCTest
@testable import CleanMyMacClone

final class FileAnalyzerTests: XCTestCase {

    func testKindClassification() {
        XCTAssertEqual(FileAnalyzer.kind(of: URL(fileURLWithPath: "/x/Setup.dmg")), .diskImage)
        XCTAssertEqual(FileAnalyzer.kind(of: URL(fileURLWithPath: "/x/Install.pkg")), .installer)
        XCTAssertEqual(FileAnalyzer.kind(of: URL(fileURLWithPath: "/x/archive.zip")), .archive)
        XCTAssertEqual(FileAnalyzer.kind(of: URL(fileURLWithPath: "/x/movie.mp4")), .video)
        XCTAssertEqual(FileAnalyzer.kind(of: URL(fileURLWithPath: "/x/song.MP3")), .audio)   // case-insensitive
        XCTAssertEqual(FileAnalyzer.kind(of: URL(fileURLWithPath: "/x/report.pdf")), .document)
        XCTAssertEqual(FileAnalyzer.kind(of: URL(fileURLWithPath: "/x/notes.xyz")), .other)
    }

    func testIsInstallerOrArchive() {
        XCTAssertTrue(FileAnalyzer.isInstallerOrArchive(URL(fileURLWithPath: "/x/a.dmg")))
        XCTAssertTrue(FileAnalyzer.isInstallerOrArchive(URL(fileURLWithPath: "/x/a.zip")))
        XCTAssertTrue(FileAnalyzer.isInstallerOrArchive(URL(fileURLWithPath: "/x/a.pkg")))
        XCTAssertFalse(FileAnalyzer.isInstallerOrArchive(URL(fileURLWithPath: "/x/a.mp4")))
        XCTAssertFalse(FileAnalyzer.isInstallerOrArchive(URL(fileURLWithPath: "/x/a.pdf")))
    }

    func testDaysSince() {
        let now = Date()
        let tenDaysAgo = now.addingTimeInterval(-10 * 86_400)
        XCTAssertEqual(FileAnalyzer.daysSince(tenDaysAgo, now: now), 10)
        XCTAssertNil(FileAnalyzer.daysSince(nil))
    }

    func testProbableDuplicatesDetectsIdenticalContent() throws {
        let dir = URL(fileURLWithPath: NSTemporaryDirectory())
            .appendingPathComponent("dup-test-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }

        let payload = Data(repeating: 0xAB, count: 4096)
        let a = dir.appendingPathComponent("a.bin")
        let b = dir.appendingPathComponent("b.bin")        // identical to a
        let c = dir.appendingPathComponent("c.bin")        // different
        try payload.write(to: a)
        try payload.write(to: b)
        try Data(repeating: 0xCD, count: 4096).write(to: c)

        let dupes = FileAnalyzer.probableDuplicates(among: [a, b, c])
        // Exactly one of the identical pair is flagged as a later copy; c is never flagged.
        XCTAssertEqual(dupes.count, 1)
        XCTAssertFalse(dupes.contains(c))
        XCTAssertTrue(dupes.contains(a) || dupes.contains(b))
    }
}
