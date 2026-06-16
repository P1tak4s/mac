import Foundation

// MARK: - Models

/// A single file/folder associated with an application, grouped by what it is.
struct AppLeftover: Identifiable, Hashable {
    enum Group: String, CaseIterable, Identifiable {
        case app          = "Application"
        case cache        = "Cache"
        case preferences  = "Preferences"
        case support      = "Support Files"
        case logs         = "Logs"
        case containers   = "Containers"
        case state        = "Saved State"
        case launch       = "Launch Agents"
        var id: String { rawValue }

        var symbol: String {
            switch self {
            case .app:         return "app.fill"
            case .cache:       return "externaldrive.fill"
            case .preferences: return "slider.horizontal.3"
            case .support:     return "folder.fill"
            case .logs:        return "doc.text.fill"
            case .containers:  return "shippingbox.fill"
            case .state:       return "rectangle.on.rectangle"
            case .launch:      return "bolt.fill"
            }
        }
    }

    let id = UUID()
    let url: URL
    let size: Int64
    let group: Group
    var selected: Bool = true

    var displaySize: String { ByteCountFormatter.string(fromByteCount: size, countStyle: .file) }
}

/// Everything that would be removed when uninstalling one app.
struct UninstallPlan {
    let appName: String
    let bundleID: String?
    var leftovers: [AppLeftover]

    var selectedLeftovers: [AppLeftover] { leftovers.filter { $0.selected } }
    var totalSize: Int64 { selectedLeftovers.reduce(0) { $0 + $1.size } }
    var displayTotalSize: String { ByteCountFormatter.string(fromByteCount: totalSize, countStyle: .file) }

    /// Leftovers grouped for display, in a stable, meaningful order.
    var grouped: [(group: AppLeftover.Group, items: [AppLeftover])] {
        AppLeftover.Group.allCases.compactMap { g in
            let items = leftovers.filter { $0.group == g }
            return items.isEmpty ? nil : (g, items)
        }
    }
}

// MARK: - AppUninstaller

/// Finds the support files an app scatters across `~/Library` and removes the app
/// plus the user's chosen leftovers together — always to the Trash, always after a
/// safety check (it reuses `Cleaner`).
actor AppUninstaller {
    static let shared = AppUninstaller()

    private let fileManager = FileManager.default

    /// Build a removal plan for an app bundle. Matches leftovers by bundle id
    /// (exact or `bundleID.` prefix) and, as a fallback, by the app's display name.
    func plan(forApp appURL: URL, bundleID: String?) async -> UninstallPlan {
        let appName = appURL.deletingPathExtension().lastPathComponent
        let home = fileManager.homeDirectoryForCurrentUser.path
        var leftovers: [AppLeftover] = []

        // The bundle itself.
        let appSize = await FileScanner.shared.directorySize(at: appURL)
        leftovers.append(AppLeftover(url: appURL, size: appSize, group: .app))

        // (directory, group) pairs to scan for matching entries.
        let searchDirs: [(String, AppLeftover.Group)] = [
            ("\(home)/Library/Application Support", .support),
            ("\(home)/Library/Caches", .cache),
            ("\(home)/Library/Logs", .logs),
            ("\(home)/Library/Containers", .containers),
            ("\(home)/Library/Group Containers", .containers),
            ("\(home)/Library/Saved Application State", .state),
            ("\(home)/Library/LaunchAgents", .launch),
            ("\(home)/Library/Application Scripts", .containers),
        ]

        for (dir, group) in searchDirs {
            guard let entries = try? fileManager.contentsOfDirectory(atPath: dir) else { continue }
            for entry in entries where matches(entry, bundleID: bundleID, appName: appName) {
                let url = URL(fileURLWithPath: "\(dir)/\(entry)")
                guard !SafetyRules.isNeverDelete(url) else { continue }
                let size = await FileScanner.shared.directorySize(at: url)
                leftovers.append(AppLeftover(url: url, size: max(size, 1), group: group))
            }
        }

        // Preferences: <bundleID>.plist (+ ByHost variants).
        if let bundleID {
            let prefs = "\(home)/Library/Preferences"
            if let entries = try? fileManager.contentsOfDirectory(atPath: prefs) {
                for entry in entries where entry.hasPrefix(bundleID) && entry.hasSuffix(".plist") {
                    let url = URL(fileURLWithPath: "\(prefs)/\(entry)")
                    guard !SafetyRules.isNeverDelete(url) else { continue }
                    let size = (try? url.resourceValues(forKeys: [.totalFileAllocatedSizeKey]))?.totalFileAllocatedSize ?? 0
                    leftovers.append(AppLeftover(url: url, size: max(Int64(size), 1), group: .preferences))
                }
            }
        }

        return UninstallPlan(appName: appName, bundleID: bundleID, leftovers: leftovers)
    }

    /// Move the selected leftovers (and the app) to the Trash.
    func uninstall(_ plan: UninstallPlan) async -> CleanResult {
        let items = plan.selectedLeftovers.map { JunkItem(url: $0.url, size: $0.size) }
        return await Cleaner.shared.trash(items)
    }

    /// Leftover-name matching. Bundle id is the strong signal (`com.foo.bar` or
    /// `com.foo.bar.helper`); the display name is a weaker fallback requiring an
    /// exact case-insensitive match to avoid sweeping up unrelated folders.
    nonisolated func matches(_ entry: String, bundleID: String?, appName: String) -> Bool {
        if let bundleID, !bundleID.isEmpty {
            let base = (entry as NSString).deletingPathExtension
            if entry == bundleID || base == bundleID { return true }
            if entry.hasPrefix(bundleID + ".") || base.hasPrefix(bundleID + ".") { return true }
            if entry.hasPrefix(bundleID + " ") { return true }   // "com.foo.bar.savedState"
        }
        // Fallback on display name — exact match only.
        let base = (entry as NSString).deletingPathExtension
        return base.compare(appName, options: .caseInsensitive) == .orderedSame
    }
}
