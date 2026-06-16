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
    var hidden: Bool { url.lastPathComponent.hasPrefix(".") }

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

    var grouped: [(group: AppLeftover.Group, items: [AppLeftover])] {
        AppLeftover.Group.allCases.compactMap { g in
            let items = leftovers.filter { $0.group == g }
            return items.isEmpty ? nil : (g, items)
        }
    }
}

// MARK: - AppUninstaller

/// Finds the support files an app scatters across `~/Library` and `/Library` and
/// removes the app plus the user's chosen leftovers — always to the Trash, always
/// after a safety check (it reuses `Cleaner`).
actor AppUninstaller {
    static let shared = AppUninstaller()

    private let fileManager = FileManager.default

    /// (directory, group) pairs scanned for matching leftovers. Covers every common
    /// macOS location, user-domain and system-domain.
    private func searchDirs(home: String) -> [(String, AppLeftover.Group)] {
        [
            ("\(home)/Library/Application Support", .support),
            ("\(home)/Library/Caches", .cache),
            ("\(home)/Library/Preferences", .preferences),
            ("\(home)/Library/Preferences/ByHost", .preferences),
            ("\(home)/Library/Logs", .logs),
            ("\(home)/Library/Containers", .containers),
            ("\(home)/Library/Group Containers", .containers),
            ("\(home)/Library/Application Scripts", .containers),
            ("\(home)/Library/Saved Application State", .state),
            ("\(home)/Library/WebKit", .support),
            ("\(home)/Library/HTTPStorages", .support),
            ("\(home)/Library/Cookies", .support),
            ("\(home)/Library/Frameworks", .support),
            ("\(home)/Library/LaunchAgents", .launch),
            // System domain (often root-owned; removal will be reported if blocked).
            ("/Library/Application Support", .support),
            ("/Library/Caches", .cache),
            ("/Library/Preferences", .preferences),
            ("/Library/LaunchAgents", .launch),
            ("/Library/LaunchDaemons", .launch),
            ("/Library/Frameworks", .support),
        ]
    }

    /// Build a removal plan: the bundle + every matching leftover (incl. hidden ones).
    func plan(forApp appURL: URL, bundleID: String?) async -> UninstallPlan {
        let appName = appURL.deletingPathExtension().lastPathComponent
        let execName = (Bundle(url: appURL)?.infoDictionary?["CFBundleExecutable"] as? String) ?? appName
        let home = fileManager.homeDirectoryForCurrentUser.path

        var leftovers: [AppLeftover] = []
        var seen = Set<String>()

        // The bundle itself (now sized correctly — directorySize recurses into the package).
        let appSize = await FileScanner.shared.directorySize(at: appURL)
        leftovers.append(AppLeftover(url: appURL, size: appSize, group: .app))
        seen.insert(appURL.standardizedFileURL.path)

        for (dir, group) in searchDirs(home: home) {
            // `contentsOfDirectory` includes dot-files, so hidden leftovers are found.
            guard let entries = try? fileManager.contentsOfDirectory(atPath: dir) else { continue }
            for entry in entries where matches(entry, bundleID: bundleID, appName: appName, execName: execName) {
                let url = URL(fileURLWithPath: "\(dir)/\(entry)")
                let key = url.standardizedFileURL.path
                guard !seen.contains(key), !SafetyRules.isNeverDelete(url) else { continue }
                seen.insert(key)
                let size = await FileScanner.shared.directorySize(at: url)
                leftovers.append(AppLeftover(url: url, size: max(size, 1), group: group))
            }
        }

        // Largest leftovers first within each group (after the .app row).
        leftovers = [leftovers[0]] + leftovers.dropFirst().sorted { $0.size > $1.size }
        return UninstallPlan(appName: appName, bundleID: bundleID, leftovers: leftovers)
    }

    /// Move the selected leftovers (and the app) to the Trash.
    func uninstall(_ plan: UninstallPlan) async -> CleanResult {
        let items = plan.selectedLeftovers.map { JunkItem(url: $0.url, size: $0.size) }
        return await Cleaner.shared.trash(items)
    }

    /// Leftover-name matching. Bundle id is the strong signal (`com.foo.bar`,
    /// `com.foo.bar.helper`, ByHost `com.foo.bar.<uuid>.plist`). Display name and
    /// executable name match only EXACTLY (case-insensitive) to avoid sweeping up a
    /// different app (e.g. uninstalling "Widget" must not touch "Widget Pro").
    nonisolated func matches(_ entry: String, bundleID: String?, appName: String, execName: String = "") -> Bool {
        let base = (entry as NSString).deletingPathExtension
        if let b = bundleID, !b.isEmpty {
            if entry == b || base == b { return true }
            if entry.hasPrefix(b + ".") || base.hasPrefix(b + ".") { return true }   // helpers + ByHost
            if entry.hasPrefix(b + " ") { return true }
        }
        for name in [appName, execName] where !name.isEmpty {
            if base.compare(name, options: .caseInsensitive) == .orderedSame { return true }
        }
        return false
    }
}
