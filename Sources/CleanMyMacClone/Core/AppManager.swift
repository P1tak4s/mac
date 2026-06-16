import Foundation

/// One installed application, with the data the Applications page needs.
struct AppEntry: Identifiable, Hashable {
    let id: URL
    let url: URL
    let name: String
    let bundleID: String?
    let version: String
    let size: Int64
    let lastUsed: Date?
    var cpu: Double = 0          // live %, filled from a process snapshot
    var memoryMB: Double = 0

    var displaySize: String { ByteCountFormatter.string(fromByteCount: size, countStyle: .file) }
    var lastUsedString: String { FileAnalyzer.relativeString(lastUsed) }
    var daysSinceUsed: Int? { FileAnalyzer.daysSince(lastUsed) }
    /// Buckets for the "unused apps" filters.
    var idleBucket: Int? {
        guard let d = daysSinceUsed else { return 180 }   // never opened → most idle
        if d >= 180 { return 180 }
        if d >= 90 { return 90 }
        if d >= 30 { return 30 }
        return nil
    }
}

/// Enumerates /Applications (+ ~/Applications), sizing every app in a single `du`
/// sweep and enriching with version, last-opened date and live CPU/memory.
enum AppManager {

    static func list() -> [AppEntry] {
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        let sizes = duSweep(roots: ["/Applications", "\(home)/Applications"])

        // One process snapshot, indexed by executable name, to attribute live CPU.
        let procs = ProcessLister.snapshot(limit: 400)
        var cpuByName: [String: (cpu: Double, mem: Double)] = [:]
        for p in procs {
            let existing = cpuByName[p.name] ?? (0, 0)
            cpuByName[p.name] = (existing.cpu + p.cpu, existing.mem + p.memoryMB)
        }

        var entries: [AppEntry] = []
        for (path, size) in sizes {
            let url = URL(fileURLWithPath: path)
            let name = url.deletingPathExtension().lastPathComponent
            let bundle = Bundle(url: url)
            let info = bundle?.infoDictionary
            let version = (info?["CFBundleShortVersionString"] as? String)
                ?? (info?["CFBundleVersion"] as? String) ?? "—"
            let exec = (info?["CFBundleExecutable"] as? String) ?? name
            let usage = cpuByName[exec]
            entries.append(AppEntry(
                id: url, url: url, name: name,
                bundleID: bundle?.bundleIdentifier,
                version: version, size: size,
                lastUsed: FileAnalyzer.lastUsedDate(for: url),
                cpu: usage?.cpu ?? 0, memoryMB: usage?.mem ?? 0))
        }
        return entries.sorted { $0.size > $1.size }
    }

    /// One `du -k -d 1 <dir>` per root (no shell, no glob) so app paths containing
    /// spaces or shell metacharacters are handled safely. `-d 1` reports each
    /// immediate child's size; we keep only `.app` bundles.
    private static func duSweep(roots: [String]) -> [(String, Int64)] {
        var out: [(String, Int64)] = []
        for root in roots where FileManager.default.fileExists(atPath: root) {
            let proc = Process()
            proc.executableURL = URL(fileURLWithPath: "/usr/bin/du")
            proc.arguments = ["-k", "-d", "1", root]
            let pipe = Pipe()
            proc.standardOutput = pipe
            proc.standardError = FileHandle.nullDevice
            do { try proc.run() } catch { continue }
            let data = pipe.fileHandleForReading.readDataToEndOfFile()
            proc.waitUntilExit()
            let text = String(data: data, encoding: .utf8) ?? ""
            for line in text.split(separator: "\n") {
                let parts = line.split(separator: "\t", maxSplits: 1)
                guard parts.count == 2, let kb = Int64(parts[0].trimmingCharacters(in: .whitespaces)) else { continue }
                let path = String(parts[1])
                guard path.hasSuffix(".app") else { continue }
                out.append((path, kb * 1024))
            }
        }
        return out
    }
}
