import Foundation

actor FileScanner {
    static let shared = FileScanner()

    private let fileManager = FileManager.default
    private let sizeKeys: Set<URLResourceKey> = [
        .totalFileAllocatedSizeKey,
        .fileAllocatedSizeKey,
        .isRegularFileKey
    ]

    // MARK: Size calculation

    func directorySize(at url: URL) -> Int64 {
        var values = try? url.resourceValues(forKeys: [.isRegularFileKey, .totalFileAllocatedSizeKey, .fileAllocatedSizeKey])
        if values?.isRegularFile == true {
            return Int64(values?.totalFileAllocatedSize ?? values?.fileAllocatedSize ?? 0)
        }

        guard let enumerator = fileManager.enumerator(
            at: url,
            includingPropertiesForKeys: Array(sizeKeys),
            options: [.skipsPackageDescendants],
            errorHandler: { _, _ in true }
        ) else { return 0 }

        var total: Int64 = 0
        for case let fileURL as URL in enumerator {
            values = try? fileURL.resourceValues(forKeys: sizeKeys)
            if values?.isRegularFile == true {
                let bytes = values?.totalFileAllocatedSize ?? values?.fileAllocatedSize ?? 0
                total += Int64(bytes)
            }
        }
        return total
    }

    // MARK: Cache / log style scanning

    func scanDirectories(_ patterns: [String]) -> [JunkItem] {
        let home = fileManager.homeDirectoryForCurrentUser.path
        var items: [JunkItem] = []
        for raw in patterns {
            let expanded = raw.replacingOccurrences(of: "~", with: home)
            for url in expandGlob(expanded) {
                guard fileManager.fileExists(atPath: url.path) else { continue }
                let size = directorySize(at: url)
                if size > 0 {
                    items.append(JunkItem(url: url, size: size))
                }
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
            if size > 0 { items.append(JunkItem(url: userTrash, size: size)) }
        }

        if let volumes = try? fileManager.contentsOfDirectory(atPath: "/Volumes") {
            for volume in volumes {
                let trash = URL(fileURLWithPath: "/Volumes/\(volume)/.Trashes")
                if fileManager.fileExists(atPath: trash.path) {
                    let size = directorySize(at: trash)
                    if size > 0 { items.append(JunkItem(url: trash, size: size)) }
                }
            }
        }
        return items
    }

    // MARK: Large file finder

    func findLargeFiles(
        in root: URL,
        minSize: Int64 = 100 * 1024 * 1024,
        limit: Int = 100,
        maxScanned: Int = 250_000
    ) -> [JunkItem] {
        guard let enumerator = fileManager.enumerator(
            at: root,
            includingPropertiesForKeys: Array(sizeKeys),
            options: [.skipsHiddenFiles, .skipsPackageDescendants],
            errorHandler: { _, _ in true }
        ) else { return [] }

        var items: [JunkItem] = []
        var scanned = 0
        for case let url as URL in enumerator {
            scanned += 1
            if scanned > maxScanned { break }
            let values = try? url.resourceValues(forKeys: sizeKeys)
            if values?.isRegularFile == true {
                let bytes = Int64(values?.totalFileAllocatedSize ?? 0)
                if bytes >= minSize {
                    items.append(JunkItem(url: url, size: bytes))
                }
            }
        }
        return Array(items.sorted { $0.size > $1.size }.prefix(limit))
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
                items.append(JunkItem(url: url, size: max(size, 1), selected: false))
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
            let url = URL(fileURLWithPath: p)
            return JunkItem(url: url, size: 0, selected: false)
        }
    }

    // MARK: Applications

    func scanInstalledApps() -> [JunkItem] {
        let home = fileManager.homeDirectoryForCurrentUser.path
        let roots = ["/Applications", "\(home)/Applications"]
        var items: [JunkItem] = []
        for root in roots {
            guard let entries = try? fileManager.contentsOfDirectory(atPath: root) else { continue }
            for entry in entries where entry.hasSuffix(".app") {
                let url = URL(fileURLWithPath: "\(root)/\(entry)")
                let size = directorySize(at: url)
                if size > 0 {
                    items.append(JunkItem(url: url, size: size, selected: false))
                }
            }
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
                if size >= minSize {
                    items.append(JunkItem(url: url, size: size, selected: false))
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
            let chunk = findLargeFiles(in: url, minSize: minSize, limit: limit)
            items.append(contentsOf: chunk.map { JunkItem(url: $0.url, size: $0.size, selected: false) })
        }
        return Array(items.sorted { $0.size > $1.size }.prefix(limit))
    }

    // MARK: Trash — direct empty (used by My Tools)

    @discardableResult
    func emptyHomeTrash() -> Int {
        let home = fileManager.homeDirectoryForCurrentUser.path
        let trash = "\(home)/.Trash"
        guard let entries = try? fileManager.contentsOfDirectory(atPath: trash) else { return 0 }
        var removed = 0
        for entry in entries {
            let url = URL(fileURLWithPath: "\(trash)/\(entry)")
            if (try? fileManager.removeItem(at: url)) != nil { removed += 1 }
        }
        return removed
    }

    // MARK: Glob expansion

    private func expandGlob(_ pattern: String) -> [URL] {
        guard pattern.contains("*") || pattern.contains("?") else {
            return [URL(fileURLWithPath: pattern)]
        }
        let parts = pattern.split(separator: "/", omittingEmptySubsequences: true).map(String.init)
        let base = pattern.hasPrefix("/") ? "/" : fileManager.currentDirectoryPath
        return resolve(parts: parts, base: base)
    }

    private func resolve(parts: [String], base: String) -> [URL] {
        var current: [String] = [base]
        for part in parts {
            if part.contains("*") || part.contains("?") {
                let regex = globToRegex(part)
                var next: [String] = []
                for dir in current {
                    guard let entries = try? fileManager.contentsOfDirectory(atPath: dir) else { continue }
                    for entry in entries {
                        let range = NSRange(entry.startIndex..., in: entry)
                        if regex.firstMatch(in: entry, range: range) != nil {
                            next.append((dir as NSString).appendingPathComponent(entry))
                        }
                    }
                }
                current = next
            } else {
                current = current.map { ($0 as NSString).appendingPathComponent(part) }
            }
        }
        return current.map { URL(fileURLWithPath: $0) }
    }

    private func globToRegex(_ glob: String) -> NSRegularExpression {
        var pattern = "^"
        for ch in glob {
            switch ch {
            case "*": pattern += ".*"
            case "?": pattern += "."
            case ".", "(", ")", "[", "]", "{", "}", "+", "^", "$", "|", "\\":
                pattern += "\\\(ch)"
            default:
                pattern += String(ch)
            }
        }
        pattern += "$"
        return (try? NSRegularExpression(pattern: pattern)) ?? (try! NSRegularExpression(pattern: "^$"))
    }

    // MARK: Deletion

    /// Safely move items to Trash (reversible). Returns URLs that failed.
    func trashItems(_ items: [JunkItem]) -> [URL] {
        var failed: [URL] = []
        for item in items {
            do {
                try fileManager.trashItem(at: item.url, resultingItemURL: nil)
            } catch {
                failed.append(item.url)
            }
        }
        return failed
    }

    /// Permanently empty the *contents* of a directory (used for Trash bins).
    /// Never removes the container itself.
    func emptyContents(of dirs: [JunkItem]) -> [URL] {
        var failed: [URL] = []
        for dir in dirs {
            guard let entries = try? fileManager.contentsOfDirectory(atPath: dir.url.path) else {
                failed.append(dir.url); continue
            }
            for entry in entries {
                let target = dir.url.appendingPathComponent(entry)
                do {
                    try fileManager.removeItem(at: target)
                } catch {
                    failed.append(target)
                }
            }
        }
        return failed
    }
}
