import Foundation

/// The result of a cleaning pass — what was actually freed and what was refused.
struct CleanResult {
    var reclaimedBytes: Int64 = 0
    var removedCount: Int = 0
    /// Paths that were intentionally not touched, with a human reason.
    var skipped: [SkippedPath] = []

    var displayReclaimed: String {
        ByteCountFormatter.string(fromByteCount: reclaimedBytes, countStyle: .file)
    }

    static func + (lhs: CleanResult, rhs: CleanResult) -> CleanResult {
        CleanResult(reclaimedBytes: lhs.reclaimedBytes + rhs.reclaimedBytes,
                    removedCount: lhs.removedCount + rhs.removedCount,
                    skipped: lhs.skipped + rhs.skipped)
    }
}

struct SkippedPath: Identifiable, Hashable {
    let id = UUID()
    let url: URL
    let reason: String
}

/// The only component allowed to delete. Every path passes through
/// `SafetyRules.canDelete` first, so even a UI bug cannot remove a protected
/// location. Default behaviour is reversible (move to Trash); permanent removal is
/// reserved for emptying Trash bins.
actor Cleaner {
    static let shared = Cleaner()

    private let fileManager = FileManager.default

    // MARK: Move to Trash (reversible — the default everywhere)

    func trash(_ items: [JunkItem]) -> CleanResult {
        var result = CleanResult()
        for item in items {
            let verdict = SafetyRules.canDelete(item.url)
            guard verdict.allowed else {
                result.skipped.append(SkippedPath(url: item.url, reason: verdict.reason ?? "Protected"))
                continue
            }
            do {
                try fileManager.trashItem(at: item.url, resultingItemURL: nil)
                // Verify the move actually completed (don't credit space that's still there).
                if fileManager.fileExists(atPath: item.url.path) {
                    result.skipped.append(SkippedPath(url: item.url, reason: "Move to Trash did not complete"))
                } else {
                    result.reclaimedBytes += item.size
                    result.removedCount += 1
                }
            } catch {
                // trashItem is atomic: on failure nothing moved, so no rollback needed.
                result.skipped.append(SkippedPath(url: item.url,
                    reason: trashFailureReason(item.url, error)))
            }
        }
        return result
    }

    // MARK: Permanently empty a directory's *contents* (Trash bins only)

    /// Removes the contents of each directory (never the directory itself). Used to
    /// empty Trash. The container is still safety-checked.
    func emptyContents(of dirs: [JunkItem]) -> CleanResult {
        var result = CleanResult()
        for dir in dirs {
            let verdict = SafetyRules.canDelete(dir.url)
            guard verdict.allowed else {
                result.skipped.append(SkippedPath(url: dir.url, reason: verdict.reason ?? "Protected"))
                continue
            }
            guard let entries = try? fileManager.contentsOfDirectory(atPath: dir.url.path) else {
                result.skipped.append(SkippedPath(url: dir.url, reason: "Couldn't read directory"))
                continue
            }
            for entry in entries {
                let target = dir.url.appendingPathComponent(entry)
                // Defense-in-depth: never permanently remove a protected/credential path,
                // even when emptying a container.
                let entryVerdict = SafetyRules.canDelete(target)
                guard entryVerdict.allowed else {
                    result.skipped.append(SkippedPath(url: target, reason: entryVerdict.reason ?? "Protected"))
                    continue
                }
                let size = (try? target.resourceValues(forKeys: [.totalFileAllocatedSizeKey]))?.totalFileAllocatedSize ?? 0
                do {
                    try fileManager.removeItem(at: target)
                    result.reclaimedBytes += Int64(size)
                    result.removedCount += 1
                } catch {
                    result.skipped.append(SkippedPath(url: target,
                        reason: "Couldn't remove (\(shortError(error)))"))
                }
            }
        }
        return result
    }

    // MARK: Empty the user Trash directly (My Tools shortcut)

    func emptyHomeTrash() -> CleanResult {
        let home = fileManager.homeDirectoryForCurrentUser.path
        let trash = JunkItem(url: URL(fileURLWithPath: "\(home)/.Trash"), size: 0)
        return emptyContents(of: [trash])
    }

    // MARK: Simulator runtimes (managed by CoreSimulator, not the filesystem)

    func deleteSimulatorRuntimes(_ items: [JunkItem]) -> CleanResult {
        var result = CleanResult()
        for item in items {
            guard let id = item.simctlID else { continue }
            let proc = Process()
            proc.executableURL = URL(fileURLWithPath: "/usr/bin/xcrun")
            proc.arguments = ["simctl", "runtime", "delete", id]
            proc.standardOutput = FileHandle.nullDevice
            proc.standardError = FileHandle.nullDevice
            do {
                try proc.run()
                proc.waitUntilExit()
                if proc.terminationStatus == 0 {
                    result.reclaimedBytes += item.size
                    result.removedCount += 1
                } else {
                    result.skipped.append(SkippedPath(url: item.url, reason: "simctl couldn't delete runtime"))
                }
            } catch {
                result.skipped.append(SkippedPath(url: item.url, reason: "Couldn't run simctl"))
            }
        }
        return result
    }

    private func shortError(_ error: Error) -> String {
        let ns = error as NSError
        return ns.localizedDescription.isEmpty ? "error \(ns.code)" : ns.localizedDescription
    }

    /// Human reason for a failed Trash move, distinguishing locked / permission cases.
    private func trashFailureReason(_ url: URL, _ error: Error) -> String {
        if let attrs = try? fileManager.attributesOfItem(atPath: url.path),
           (attrs[.immutable] as? Bool) == true {
            return "File is locked — unlock it in Finder ▸ Get Info, then retry"
        }
        let ns = error as NSError
        if ns.code == NSFileWriteNoPermissionError || ns.code == NSFileReadNoPermissionError {
            return "Permission denied — grant Full Disk Access or admin rights"
        }
        return "Couldn't move to Trash (\(shortError(error)))"
    }
}
