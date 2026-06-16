import Foundation
import SwiftUI

// MARK: - Models

enum ThreatSeverity: Int, Comparable {
    case suspicious = 0   // heuristic only — needs review
    case adware     = 1   // known unwanted program
    case malware    = 2   // known malicious family

    static func < (l: ThreatSeverity, r: ThreatSeverity) -> Bool { l.rawValue < r.rawValue }

    var label: String {
        switch self {
        case .suspicious: return "Suspicious"
        case .adware:     return "Adware"
        case .malware:    return "Malware"
        }
    }
    var tint: Color {
        switch self {
        case .suspicious: return Color(red: 1.0, green: 0.72, blue: 0.28)
        case .adware:     return Color(red: 1.0, green: 0.55, blue: 0.30)
        case .malware:    return Color(red: 0.98, green: 0.36, blue: 0.42)
        }
    }
    var symbol: String {
        switch self {
        case .suspicious: return "exclamationmark.triangle.fill"
        case .adware:     return "exclamationmark.octagon.fill"
        case .malware:    return "ant.fill"
        }
    }
}

enum ThreatKind: String {
    case launchAgent  = "Launch Agent"
    case launchDaemon = "Launch Daemon"
    case application  = "Application"
    case leftover     = "Support File"
    case loginItem    = "Login Item"

    var symbol: String {
        switch self {
        case .launchAgent, .launchDaemon: return "bolt.shield.fill"
        case .application: return "app.badge.fill"
        case .leftover:    return "folder.fill"
        case .loginItem:   return "power.circle.fill"
        }
    }
}

struct Threat: Identifiable, Hashable {
    let id = UUID()
    var title: String          // family/app name or launch label
    var reason: String         // why it was flagged
    var severity: ThreatSeverity
    var kind: ThreatKind
    var url: URL?              // file to quarantine / reveal (nil if not file-backed)
    var size: Int64 = 0
    var selected: Bool

    var displaySize: String {
        size > 0 ? ByteCountFormatter.string(fromByteCount: size, countStyle: .file) : ""
    }
    /// Only file-backed threats outside protected areas can be quarantined.
    var removable: Bool {
        guard let url else { return false }
        return SafetyRules.canDelete(url).allowed
    }
}

// MARK: - ThreatScanner

/// On-demand malware/adware scanner. Read-only: it never deletes — remediation goes
/// through `Cleaner` (move-to-Trash) after the user confirms. Matching logic lives
/// in `ThreatDefinitions` so it stays pure and testable.
actor ThreatScanner {
    static let shared = ThreatScanner()

    private let fileManager = FileManager.default

    func scan() -> [Threat] {
        var threats: [Threat] = []
        threats += scanLaunchItems()
        threats += scanApplications()
        threats += scanLeftovers()

        // De-duplicate by resolved path, keeping the highest severity.
        var byPath: [String: Threat] = [:]
        var pathless: [Threat] = []
        for t in threats {
            guard let url = t.url else { pathless.append(t); continue }
            let key = url.standardizedFileURL.path
            if let existing = byPath[key], existing.severity >= t.severity { continue }
            byPath[key] = t
        }
        let deduped = Array(byPath.values) + pathless
        return deduped.sorted {
            $0.severity != $1.severity ? $0.severity > $1.severity : $0.title < $1.title
        }
    }

    // MARK: Launch agents & daemons

    private func scanLaunchItems() -> [Threat] {
        let home = fileManager.homeDirectoryForCurrentUser.path
        let dirs: [(String, ThreatKind)] = [
            ("\(home)/Library/LaunchAgents", .launchAgent),
            ("/Library/LaunchAgents", .launchAgent),
            ("/Library/LaunchDaemons", .launchDaemon),
        ]
        var threats: [Threat] = []
        for (dir, kind) in dirs {
            guard let entries = try? fileManager.contentsOfDirectory(atPath: dir) else { continue }
            for entry in entries where entry.hasSuffix(".plist") {
                let url = URL(fileURLWithPath: "\(dir)/\(entry)")
                let dict = NSDictionary(contentsOf: url) as? [String: Any] ?? [:]
                let label = (dict["Label"] as? String) ?? (entry as NSString).deletingPathExtension
                let runAtLoad = (dict["RunAtLoad"] as? Bool) ?? false
                var args = (dict["ProgramArguments"] as? [String]) ?? []
                if let program = dict["Program"] as? String { args.append(program) }
                let size = (try? url.resourceValues(forKeys: [.totalFileAllocatedSizeKey]))?.totalFileAllocatedSize ?? 0

                if let family = ThreatDefinitions.matchedMalwareLabel(label) {
                    threats.append(Threat(
                        title: label,
                        reason: "Known adware/malware persistence (\(family))",
                        severity: .malware, kind: kind, url: url,
                        size: Int64(size), selected: true))
                } else if let reason = ThreatDefinitions.suspiciousReason(programArguments: args, runAtLoad: runAtLoad) {
                    threats.append(Threat(
                        title: label,
                        reason: "Suspicious launch item — \(reason)",
                        severity: .suspicious, kind: kind, url: url,
                        size: Int64(size), selected: false))
                }
            }
        }
        return threats
    }

    // MARK: Installed applications

    private func scanApplications() -> [Threat] {
        let home = fileManager.homeDirectoryForCurrentUser.path
        let roots = ["/Applications", "\(home)/Applications"]
        var threats: [Threat] = []
        for root in roots {
            guard let entries = try? fileManager.contentsOfDirectory(atPath: root) else { continue }
            for entry in entries where entry.hasSuffix(".app") {
                let url = URL(fileURLWithPath: "\(root)/\(entry)")
                let name = (entry as NSString).deletingPathExtension
                let bundleID = Bundle(url: url)?.bundleIdentifier ?? ""
                if bundleID == ThreatDefinitions.ownBundleID { continue }

                if let family = ThreatDefinitions.matchedAdwareName(name)
                    ?? ThreatDefinitions.matchedAdwareName(bundleID) {
                    let size = (try? FileManager.default.directorySizeShallow(url)) ?? 0
                    threats.append(Threat(
                        title: name,
                        reason: "Known unwanted application (\(family))",
                        severity: .adware, kind: .application, url: url,
                        size: size, selected: true))
                }
            }
        }
        return threats
    }

    // MARK: Adware leftovers in Application Support

    private func scanLeftovers() -> [Threat] {
        let home = fileManager.homeDirectoryForCurrentUser.path
        let dirs = [
            "\(home)/Library/Application Support",
            "\(home)/Library/Caches",
        ]
        var threats: [Threat] = []
        for dir in dirs {
            guard let entries = try? fileManager.contentsOfDirectory(atPath: dir) else { continue }
            for entry in entries {
                guard let family = ThreatDefinitions.matchedAdwareName(entry) else { continue }
                let url = URL(fileURLWithPath: "\(dir)/\(entry)")
                guard !SafetyRules.isNeverDelete(url) else { continue }
                let size = (try? FileManager.default.directorySizeShallow(url)) ?? 0
                threats.append(Threat(
                    title: entry,
                    reason: "Leftover files from known adware (\(family))",
                    severity: .adware, kind: .leftover, url: url,
                    size: size, selected: true))
            }
        }
        return threats
    }
}

// MARK: - Lightweight directory sizing (avoids cross-actor hop)

private extension FileManager {
    /// Shallow-but-recursive size for threat rows. Bounded and symlink-skipping.
    func directorySizeShallow(_ url: URL) throws -> Int64 {
        let keys: Set<URLResourceKey> = [.totalFileAllocatedSizeKey, .isRegularFileKey, .isSymbolicLinkKey]
        if (try? url.resourceValues(forKeys: keys))?.isRegularFile == true {
            return Int64((try? url.resourceValues(forKeys: keys))?.totalFileAllocatedSize ?? 0)
        }
        guard let e = enumerator(at: url, includingPropertiesForKeys: Array(keys),
                                 options: [.skipsPackageDescendants], errorHandler: { _, _ in true }) else { return 0 }
        var total: Int64 = 0
        var scanned = 0
        for case let f as URL in e {
            scanned += 1
            if scanned > 50_000 { break }
            let v = try? f.resourceValues(forKeys: keys)
            if v?.isSymbolicLink == true { e.skipDescendants(); continue }
            if v?.isRegularFile == true { total += Int64(v?.totalFileAllocatedSize ?? 0) }
        }
        return total
    }
}
