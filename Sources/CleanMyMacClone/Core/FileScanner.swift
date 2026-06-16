import Foundation
import Darwin

/// Discovers junk and clutter. Pure read-only work — nothing here ever deletes a
/// file (that lives in `Cleaner`). Every item it returns has already been filtered
/// through `SafetyRules`, so a hard-protected path can never appear in results, and
/// `.review` / protected items are returned unselected.
actor FileScanner {
    static let shared = FileScanner()

    private let fileManager = FileManager.default
    private let sizeKeys: Set<URLResourceKey> = [
        .totalFileAllocatedSizeKey,
        .fileAllocatedSizeKey,
        .isRegularFileKey,
        .isSymbolicLinkKey
    ]

    /// Count of paths skipped during the current scan session because of permission
    /// errors, plus a capped sample of which paths and why — so the UI can list
    /// exactly what was skipped instead of silently ignoring it.
    private(set) var skippedCount = 0
    private(set) var skippedDetails: [SkippedPath] = []
    private let maxSkippedDetails = 40

    func resetSkipCounter() { skippedCount = 0; skippedDetails = [] }

    private func noteSkip(_ url: URL, _ error: Error) {
        skippedCount += 1
        if skippedDetails.count < maxSkippedDetails {
            skippedDetails.append(SkippedPath(url: url, reason: (error as NSError).localizedDescription))
        }
    }

    /// Value bucket captured by the synchronous `errorHandler` closures (which run
    /// in a nonisolated context and can't touch actor state). Folded back in with
    /// `absorb` once enumeration finishes on the actor.
    struct SkipBucket {
        var count = 0
        var details: [SkippedPath] = []
        mutating func note(_ url: URL, _ error: Error) {
            count += 1
            if details.count < 20 { details.append(SkippedPath(url: url, reason: (error as NSError).localizedDescription)) }
        }
    }

    private func absorb(_ bucket: SkipBucket) {
        skippedCount += bucket.count
        for d in bucket.details where skippedDetails.count < maxSkippedDetails { skippedDetails.append(d) }
    }

    // MARK: Item construction (safety gate)

    /// Build a `JunkItem` for a path, applying `SafetyRules`. Returns `nil` for
    /// hard-protected locations so they are never even listed. Selection defaults to
    /// on only for genuinely safe, non-protected paths.
    private func makeItem(
        url: URL,
        size: Int64,
        categorySafety: SafetyLevel,
        detail: String? = nil,
        bundleID: String? = nil,
        lastUsed: Date? = nil,
        fileKind: FileKind? = nil,
        forceUnselected: Bool = false
    ) -> JunkItem? {
        guard !SafetyRules.isNeverDelete(url) else { return nil }
        let itemSafety = SafetyRules.level(for: url, categoryDefault: categorySafety)
        let selected = !forceUnselected && itemSafety == .safe
        return JunkItem(
            url: url,
            size: size,
            selected: selected,
            detail: detail,
            bundleID: bundleID,
            lastUsed: lastUsed,
            fileKind: fileKind,
            safety: itemSafety
        )
    }

    // MARK: Size calculation (allocated, symlink-safe, hard-link-deduped)

    /// Recursively size a file, folder OR package bundle using POSIX `lstat`:
    /// - counts the *allocated* size on disk (`st_blocks * 512`, the APFS reality
    ///   Finder's "Size on Disk" shows), not the logical byte length;
    /// - recurses INTO package bundles (e.g. `.app`) so an application's real size
    ///   is reported — the old code skipped package contents and returned ~0;
    /// - never follows symlinks and counts each one as 0;
    /// - de-duplicates hard links (same dev+inode counted once) to avoid double
    ///   counting;
    /// - records permission failures (what + why) instead of swallowing them;
    /// - honours task cancellation on large trees.
    func directorySize(at url: URL) -> Int64 {
        var seenHardlinks = Set<UInt64>()

        var rootSt = stat()
        if lstat(url.path, &rootSt) == 0 {
            let mode = rootSt.st_mode & S_IFMT
            if mode == S_IFLNK { return 0 }
            if mode == S_IFREG { return Int64(rootSt.st_blocks) * 512 }
        }

        var localSkips = SkipBucket()
        guard let enumerator = fileManager.enumerator(
            at: url,
            includingPropertiesForKeys: [.isSymbolicLinkKey],
            options: [],            // descend into packages for a real size
            errorHandler: { u, e in localSkips.note(u, e); return true }
        ) else {
            noteSkip(url, CocoaError(.fileReadNoPermission))
            return 0
        }

        var total: Int64 = 0
        for case let fileURL as URL in enumerator {
            if Task.isCancelled { break }
            var st = stat()
            guard lstat(fileURL.path, &st) == 0 else { continue }
            let mode = st.st_mode & S_IFMT
            if mode == S_IFLNK { enumerator.skipDescendants(); continue }   // never follow symlinks
            if mode == S_IFREG {
                if st.st_nlink > 1 {                                        // hard link — count once
                    let key = (UInt64(bitPattern: Int64(st.st_dev)) &* 0x9E3779B1) ^ UInt64(st.st_ino)
                    if !seenHardlinks.insert(key).inserted { continue }
                }
                total += Int64(st.st_blocks) * 512
            } else if mode == S_IFDIR {
                total += Int64(st.st_blocks) * 512                          // directory metadata (matches du)
            }
        }
        absorb(localSkips)
        return total
    }

    // MARK: Cache / log style scanning

    func scanDirectories(_ patterns: [String], safety: SafetyLevel = .safe) -> [JunkItem] {
        let home = fileManager.homeDirectoryForCurrentUser.path
        var items: [JunkItem] = []
        for raw in patterns {
            let expanded = raw.replacingOccurrences(of: "~", with: home)
            for url in expandGlob(expanded) {
                guard fileManager.fileExists(atPath: url.path) else { continue }
                let size = directorySize(at: url)
                if size > 0, let item = makeItem(url: url, size: size, categorySafety: safety) {
                    items.append(item)
                }
            }
        }
        return items.sorted { $0.size > $1.size }
    }

    // MARK: Browser caches (web cache ONLY — never profiles/cookies/logins)

    /// Scans only the dedicated *cache* directories of the major browsers. Profile
    /// stores (cookies, logins, history, bookmarks) live elsewhere and are never
    /// touched; `SafetyRules.neverDeleteFileNames` is the backstop.
    func scanBrowserCaches() -> [JunkItem] {
        let home = fileManager.homeDirectoryForCurrentUser.path
        // (cache path, friendly label)
        let targets: [(String, String)] = [
            ("\(home)/Library/Caches/com.apple.Safari", "Safari web cache"),
            ("\(home)/Library/Caches/com.apple.WebKit.WebContent", "Safari WebKit cache"),
            ("\(home)/Library/Caches/Google/Chrome", "Chrome web cache"),
            ("\(home)/Library/Caches/BraveSoftware", "Brave web cache"),
            ("\(home)/Library/Caches/Microsoft Edge", "Edge web cache"),
            ("\(home)/Library/Caches/Firefox", "Firefox web cache")
        ]
        var items: [JunkItem] = []
        for (path, label) in targets {
            let url = URL(fileURLWithPath: path)
            guard fileManager.fileExists(atPath: path) else { continue }
            let size = directorySize(at: url)
            if size > 0, let item = makeItem(url: url, size: size, categorySafety: .safe, detail: label) {
                items.append(item)
            }
        }
        return items.sorted { $0.size > $1.size }
    }

    // MARK: Trash

    func scanTrash() -> [JunkItem] {
        var items: [JunkItem] = []
        let home = fileManager.homeDirectoryForCurrentUser.path
        let userTrash = URL(fileURLWithPath: "\(home)/.Trash")
        if fileManager.fileExists(atPath: userTrash.path) {
            let size = directorySize(at: userTrash)
            if size > 0, let item = makeItem(url: userTrash, size: size, categorySafety: .safe, detail: "User Trash") {
                items.append(item)
            }
        }

        // External-volume trash: only this user's own subfolder (.Trashes/<uid>),
        // never other users' trashed files that share the volume.
        let uid = getuid()
        if let volumes = try? fileManager.contentsOfDirectory(atPath: "/Volumes") {
            for volume in volumes {
                let trash = URL(fileURLWithPath: "/Volumes/\(volume)/.Trashes/\(uid)")
                if fileManager.fileExists(atPath: trash.path) {
                    let size = directorySize(at: trash)
                    if size > 0, let item = makeItem(url: trash, size: size, categorySafety: .safe, detail: "Trash on \(volume)") {
                        items.append(item)
                    }
                }
            }
        }
        return items
    }

    // MARK: Large file finder (shared core)

    /// Enumerate regular files under `root` meeting `minSize`, symlink-safe and
    /// bounded by `maxScanned`. Used by Large & Old Files and Cloud Cleanup.
    func findLargeFiles(
        in root: URL,
        minSize: Int64 = 100 * 1024 * 1024,
        limit: Int = 100,
        maxScanned: Int = 250_000
    ) -> [JunkItem] {
        // Hidden files ARE included (real disk usage); only package internals are
        // skipped so an app's own files aren't listed as loose large files.
        let keys: Set<URLResourceKey> = sizeKeys.union([.contentAccessDateKey, .contentModificationDateKey])
        var localSkips = SkipBucket()
        guard let enumerator = fileManager.enumerator(
            at: root,
            includingPropertiesForKeys: Array(keys),
            options: [.skipsPackageDescendants],
            errorHandler: { u, e in localSkips.note(u, e); return true }
        ) else { noteSkip(root, CocoaError(.fileReadNoPermission)); return [] }

        var items: [JunkItem] = []
        var scanned = 0
        for case let url as URL in enumerator {
            if Task.isCancelled { break }
            scanned += 1
            if scanned > maxScanned { break }
            let values = try? url.resourceValues(forKeys: keys)
            if values?.isSymbolicLink == true { enumerator.skipDescendants(); continue }
            if values?.isRegularFile == true {
                let bytes = Int64(values?.totalFileAllocatedSize ?? 0)
                if bytes >= minSize {
                    let lastUsed = values?.contentAccessDate ?? values?.contentModificationDate
                    if let item = makeItem(
                        url: url, size: bytes, categorySafety: .review,
                        detail: nil, lastUsed: lastUsed, fileKind: FileAnalyzer.kind(of: url)
                    ) { items.append(item) }
                }
            }
        }
        absorb(localSkips)
        return Array(items.sorted { $0.size > $1.size }.prefix(limit))
    }

    // MARK: Large & Old files (annotated + duplicate-tagged)

    func scanLargeOldFiles(minSize: Int64 = 100 * 1024 * 1024, limit: Int = 120) -> [JunkItem] {
        let root = fileManager.homeDirectoryForCurrentUser
        var items = findLargeFiles(in: root, minSize: minSize, limit: limit)

        // Tag probable duplicates (detect only — never auto-selected).
        let dupes = FileAnalyzer.probableDuplicates(among: items.map(\.url))

        for i in items.indices {
            let age = FileAnalyzer.relativeString(items[i].lastUsed)
            let kind = items[i].fileKind?.rawValue ?? "File"
            var detail = "\(kind) · last opened \(age)"
            if dupes.contains(items[i].url) { detail += " · possible duplicate" }
            items[i].detail = detail
        }
        return items
    }

    // MARK: Installers & archives (.dmg / .pkg / .zip / …)

    func scanInstallers(minSize: Int64 = 1 * 1024 * 1024, limit: Int = 120) -> [JunkItem] {
        let home = fileManager.homeDirectoryForCurrentUser.path
        let roots = ["\(home)/Downloads", "\(home)/Desktop"]
        let keys: Set<URLResourceKey> = sizeKeys.union([.contentAccessDateKey, .contentModificationDateKey])
        var items: [JunkItem] = []
        var localSkips = SkipBucket()

        for rootPath in roots {
            guard fileManager.fileExists(atPath: rootPath) else { continue }
            let root = URL(fileURLWithPath: rootPath)
            guard let enumerator = fileManager.enumerator(
                at: root,
                includingPropertiesForKeys: Array(keys),
                options: [.skipsPackageDescendants],
                errorHandler: { u, e in localSkips.note(u, e); return true }
            ) else { noteSkip(root, CocoaError(.fileReadNoPermission)); continue }

            for case let url as URL in enumerator {
                if Task.isCancelled { break }
                let values = try? url.resourceValues(forKeys: keys)
                if values?.isSymbolicLink == true { enumerator.skipDescendants(); continue }
                guard values?.isRegularFile == true,
                      FileAnalyzer.isInstallerOrArchive(url) else { continue }
                let bytes = Int64(values?.totalFileAllocatedSize ?? 0)
                guard bytes >= minSize else { continue }
                let lastUsed = values?.contentAccessDate ?? values?.contentModificationDate
                let kind = FileAnalyzer.kind(of: url)
                let detail = "\(kind.rawValue) · added \(FileAnalyzer.relativeString(values?.contentModificationDate))"
                if let item = makeItem(url: url, size: bytes, categorySafety: .review,
                                       detail: detail, lastUsed: lastUsed, fileKind: kind) {
                    items.append(item)
                }
            }
        }
        absorb(localSkips)
        return Array(items.sorted { $0.size > $1.size }.prefix(limit))
    }

    // MARK: iOS / iPadOS device backups

    func scanIOSBackups() -> [JunkItem] {
        let home = fileManager.homeDirectoryForCurrentUser.path
        let backupRoot = "\(home)/Library/Application Support/MobileSync/Backup"
        guard let entries = try? fileManager.contentsOfDirectory(atPath: backupRoot) else { return [] }
        var items: [JunkItem] = []
        for entry in entries where !entry.hasPrefix(".") {
            let url = URL(fileURLWithPath: "\(backupRoot)/\(entry)")
            let size = directorySize(at: url)
            guard size > 0 else { continue }
            let modified = try? url.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate
            let detail = "Device backup · \(FileAnalyzer.relativeString(modified))"
            if let item = makeItem(url: url, size: size, categorySafety: .review, detail: detail) {
                items.append(item)
            }
        }
        return items.sorted { $0.size > $1.size }
    }

    // MARK: Protection — launch agents / daemons

    func scanLaunchAgents() -> [JunkItem] {
        let home = fileManager.homeDirectoryForCurrentUser.path
        let paths = [
            "\(home)/Library/LaunchAgents",
            "/Library/LaunchAgents",
            "/Library/LaunchDaemons"
        ]
        var items: [JunkItem] = []
        for path in paths {
            guard let entries = try? fileManager.contentsOfDirectory(atPath: path) else { continue }
            for entry in entries where entry.hasSuffix(".plist") {
                let url = URL(fileURLWithPath: "\(path)/\(entry)")
                let size = directorySize(at: url)
                if let item = makeItem(url: url, size: max(size, 1), categorySafety: .review) {
                    items.append(item)
                }
            }
        }
        return items.sorted { $0.url.lastPathComponent.lowercased() < $1.url.lastPathComponent.lowercased() }
    }

    // MARK: Performance — login items (read-only)

    func scanLoginItems() -> [JunkItem] {
        let script = """
        tell application "System Events"
            try
                set out to {}
                repeat with li in (every login item)
                    try
                        set end of out to path of li
                    end try
                end repeat
                set AppleScript's text item delimiters to "\n"
                return out as text
            on error
                return ""
            end try
        end tell
        """
        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
        proc.arguments = ["-e", script]
        let outPipe = Pipe()
        proc.standardOutput = outPipe
        proc.standardError = Pipe()
        do {
            try proc.run()
            proc.waitUntilExit()
        } catch {
            return []
        }
        let data = outPipe.fileHandleForReading.readDataToEndOfFile()
        let raw = String(data: data, encoding: .utf8) ?? ""
        let paths = raw
            .split(whereSeparator: { $0 == "\n" || $0 == "\r" })
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
        return paths.map { p in
            JunkItem(url: URL(fileURLWithPath: p), size: 0, selected: false, safety: .review)
        }
    }

    // MARK: Applications (with bundle id + last-opened)

    func scanInstalledApps(unusedAfterDays: Int? = nil) -> [JunkItem] {
        let home = fileManager.homeDirectoryForCurrentUser.path
        let roots = ["/Applications", "\(home)/Applications"]
        var items: [JunkItem] = []
        for root in roots {
            guard let entries = try? fileManager.contentsOfDirectory(atPath: root) else { continue }
            for entry in entries where entry.hasSuffix(".app") {
                let url = URL(fileURLWithPath: "\(root)/\(entry)")
                let size = directorySize(at: url)
                guard size > 0 else { continue }

                let lastUsed = FileAnalyzer.lastUsedDate(for: url)
                if let minDays = unusedAfterDays {
                    // Keep only apps untouched for >= minDays (or with no usage record).
                    if let days = FileAnalyzer.daysSince(lastUsed), days < minDays { continue }
                }
                let bundleID = Bundle(url: url)?.bundleIdentifier
                let detail = "Last opened \(FileAnalyzer.relativeString(lastUsed))"
                if let item = makeItem(url: url, size: size, categorySafety: .review,
                                       detail: detail, bundleID: bundleID, lastUsed: lastUsed) {
                    items.append(item)
                }
            }
        }
        // Unused list reads best oldest-first; full list reads best biggest-first.
        if unusedAfterDays != nil {
            return items.sorted { ($0.lastUsed ?? .distantPast) < ($1.lastUsed ?? .distantPast) }
        }
        return items.sorted { $0.size > $1.size }
    }

    // MARK: Space Lens — largest folders

    func scanLargeFolders(minSize: Int64 = 50 * 1024 * 1024, limit: Int = 60) -> [JunkItem] {
        let home = fileManager.homeDirectoryForCurrentUser.path
        let parents = ["Documents", "Downloads", "Movies", "Music", "Pictures",
                       "Desktop", "Library", "Developer", "Public"]
        var items: [JunkItem] = []
        for parent in parents {
            let parentPath = "\(home)/\(parent)"
            guard fileManager.fileExists(atPath: parentPath),
                  let entries = try? fileManager.contentsOfDirectory(atPath: parentPath) else { continue }
            for entry in entries where !entry.hasPrefix(".") {
                let url = URL(fileURLWithPath: "\(parentPath)/\(entry)")
                let size = directorySize(at: url)
                if size >= minSize, let item = makeItem(url: url, size: size, categorySafety: .review,
                                                        detail: "in \(parent)") {
                    items.append(item)
                }
            }
        }
        return Array(items.sorted { $0.size > $1.size }.prefix(limit))
    }

    // MARK: Cloud Cleanup

    func scanCloudFiles(minSize: Int64 = 10 * 1024 * 1024, limit: Int = 80) -> [JunkItem] {
        let home = fileManager.homeDirectoryForCurrentUser.path
        let roots = [
            "\(home)/Library/Mobile Documents/com~apple~CloudDocs",
            "\(home)/Library/CloudStorage"
        ]
        var items: [JunkItem] = []
        for root in roots where fileManager.fileExists(atPath: root) {
            let url = URL(fileURLWithPath: root)
            items.append(contentsOf: findLargeFiles(in: url, minSize: minSize, limit: limit))
        }
        return Array(items.sorted { $0.size > $1.size }.prefix(limit))
    }

    // MARK: Developer — project node_modules folders

    func scanNodeModules(limit: Int = 50) -> [JunkItem] {
        let home = fileManager.homeDirectoryForCurrentUser.path
        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: "/usr/bin/find")
        proc.arguments = [home, "-type", "d", "-name", "node_modules", "-prune"]
        let outPipe = Pipe()
        proc.standardOutput = outPipe
        proc.standardError = FileHandle.nullDevice
        do { try proc.run() } catch { return [] }

        let data = outPipe.fileHandleForReading.readDataToEndOfFile()
        proc.waitUntilExit()
        let raw = String(data: data, encoding: .utf8) ?? ""

        var items: [JunkItem] = []
        for line in raw.split(separator: "\n").map(String.init) {
            let path = line.trimmingCharacters(in: .whitespaces)
            guard !path.isEmpty else { continue }
            if path.contains("/.nvm/") || path.contains("/.Trash") { continue }
            let url = URL(fileURLWithPath: path)
            let parent = url.deletingLastPathComponent()
            guard fileManager.fileExists(atPath: parent.appendingPathComponent("package.json").path) else { continue }

            let size = directorySize(at: url)
            guard size > 0 else { continue }

            var detail = "in \(parent.lastPathComponent)"
            if let mod = try? url.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate {
                detail += " · modified \(FileAnalyzer.relativeString(mod))"
            }
            if let item = makeItem(url: url, size: size, categorySafety: .review, detail: detail) {
                items.append(item)
            }
        }
        return Array(items.sorted { $0.size > $1.size }.prefix(limit))
    }

    // MARK: Developer — iOS / watchOS Simulator runtimes

    func scanSimulatorRuntimes() -> [JunkItem] {
        guard let data = runXcrun(["simctl", "runtime", "list", "-j"]),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return []
        }
        let isoFormatter = ISO8601DateFormatter()
        var items: [JunkItem] = []
        for (_, value) in json {
            guard let dict = value as? [String: Any],
                  (dict["deletable"] as? Bool) ?? false,
                  let identifier = dict["identifier"] as? String,
                  let size = dict["sizeBytes"] as? NSNumber else { continue }

            let version = dict["version"] as? String ?? "?"
            let platform = platformName(dict["platformIdentifier"] as? String)
            let bundlePath = (dict["runtimeBundlePath"] as? String)
                ?? (dict["mountPath"] as? String)
                ?? "/Library/Developer/CoreSimulator"

            var detail = "\(platform) \(version)"
            if let used = dict["lastUsedAt"] as? String, let date = isoFormatter.date(from: used) {
                detail += " · last used \(FileAnalyzer.relativeString(date))"
            } else {
                detail += " · never used"
            }

            items.append(JunkItem(
                url: URL(fileURLWithPath: bundlePath),
                size: size.int64Value,
                selected: false,
                detail: detail,
                simctlID: identifier,
                safety: .review
            ))
        }
        return items.sorted { $0.size > $1.size }
    }

    private func platformName(_ identifier: String?) -> String {
        switch identifier {
        case "com.apple.platform.iphonesimulator": return "iOS"
        case "com.apple.platform.watchsimulator":  return "watchOS"
        case "com.apple.platform.appletvsimulator": return "tvOS"
        case "com.apple.platform.xrsimulator":      return "visionOS"
        default: return "Simulator"
        }
    }

    private func runXcrun(_ args: [String]) -> Data? {
        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: "/usr/bin/xcrun")
        proc.arguments = args
        let outPipe = Pipe()
        proc.standardOutput = outPipe
        proc.standardError = FileHandle.nullDevice
        do { try proc.run() } catch { return nil }
        let data = outPipe.fileHandleForReading.readDataToEndOfFile()
        proc.waitUntilExit()
        return data
    }

    // MARK: Glob expansion

    private func expandGlob(_ pattern: String) -> [URL] {
        guard pattern.contains("*") || pattern.contains("?") else {
            return [URL(fileURLWithPath: pattern)]
        }
        let parts = pattern.split(separator: "/", omittingEmptySubsequences: true).map(String.init)
        let base = pattern.hasPrefix("/") ? "/" : fileManager.currentDirectoryPath
        return GlobMatcher.resolve(parts: parts, base: base, fileManager: fileManager)
    }
}
