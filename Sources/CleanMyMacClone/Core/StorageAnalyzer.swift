import Foundation

/// One slice of the storage breakdown (drives both the donut and the treemap).
struct StorageSlice: Identifiable, Hashable {
    let id = UUID()
    let name: String
    let bytes: Int64
    var displaySize: String { ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file) }
}

/// Computes where disk space is going by category. Uses `du -sk` (fast, C-level,
/// counts package contents that the Foundation enumerator would skip) so the
/// dashboard donut reflects real usage.
enum StorageAnalyzer {

    static func du(_ path: String) -> Int64 {
        guard FileManager.default.fileExists(atPath: path) else { return 0 }
        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: "/usr/bin/du")
        proc.arguments = ["-sk", path]
        let pipe = Pipe()
        proc.standardOutput = pipe
        proc.standardError = FileHandle.nullDevice
        do { try proc.run() } catch { return 0 }
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        proc.waitUntilExit()
        let text = String(data: data, encoding: .utf8) ?? ""
        let kb = text.split(separator: "\t").first.flatMap { Int64($0.trimmingCharacters(in: .whitespaces)) } ?? 0
        return kb * 1024
    }

    /// Ordered category breakdown for the donut + treemap. "System & Other" is the
    /// remainder of used space we don't attribute, so the slices always sum to used.
    static func breakdown() -> [StorageSlice] {
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        let disk = DiskInfo.current()

        let apps   = du("/Applications") + du("\(home)/Applications")
        let docs   = du("\(home)/Documents")
        let photos = du("\(home)/Pictures")
        let videos = du("\(home)/Movies")
        let music  = du("\(home)/Music")
        let cache  = du("\(home)/Library/Caches") + du("/Library/Caches")

        let measured = apps + docs + photos + videos + music + cache
        let systemOther = max(disk.used - measured, 0)

        return [
            StorageSlice(name: "Applications", bytes: apps),
            StorageSlice(name: "Documents",    bytes: docs),
            StorageSlice(name: "Photos",       bytes: photos),
            StorageSlice(name: "Videos",       bytes: videos),
            StorageSlice(name: "Music",        bytes: music),
            StorageSlice(name: "Cache",        bytes: cache),
            StorageSlice(name: "System & Other", bytes: systemOther),
        ].filter { $0.bytes > 0 }
    }
}
