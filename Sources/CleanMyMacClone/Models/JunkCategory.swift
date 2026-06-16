import Foundation
import SwiftUI

enum JunkCategoryKind: String, CaseIterable, Identifiable, Hashable {
    case systemJunk    = "System Cache"
    case userCache     = "User Cache"
    case browserCache  = "Browser Cache"
    case logs          = "Logs"
    case tempFiles     = "Temporary Files"
    case downloads     = "Downloads"
    case trash         = "Trash"
    case xcode         = "Xcode Junk"
    case largeOld      = "Large & Old Files"
    case installers    = "Installers & Archives"
    case iosBackups    = "iOS Backups"
    case launchAgents  = "Launch Agents"
    case loginItems    = "Login Items"
    case installedApps = "Applications"
    case unusedApps    = "Unused Apps"
    case largeFolders  = "Largest Folders"
    case cloudFiles    = "Cloud Storage"
    case developerJunk = "Developer Caches"
    case nodeModules   = "node_modules"
    case simulatorRuntimes = "Simulator Runtimes"

    var id: String { rawValue }

    var symbolName: String {
        switch self {
        case .systemJunk:    return "gearshape.2.fill"
        case .userCache:     return "person.crop.circle.badge.xmark"
        case .browserCache:  return "globe"
        case .logs:          return "doc.text.magnifyingglass"
        case .tempFiles:     return "clock.arrow.circlepath"
        case .downloads:     return "arrow.down.circle.fill"
        case .trash:         return "trash.fill"
        case .xcode:         return "hammer.fill"
        case .largeOld:      return "doc.zipper"
        case .installers:    return "shippingbox.fill"
        case .iosBackups:    return "iphone.gen2"
        case .launchAgents:  return "bolt.shield.fill"
        case .loginItems:    return "power.circle.fill"
        case .installedApps: return "app.badge.fill"
        case .unusedApps:    return "clock.badge.xmark.fill"
        case .largeFolders:  return "folder.fill"
        case .cloudFiles:    return "icloud.fill"
        case .developerJunk: return "shippingbox.fill"
        case .nodeModules:   return "folder.badge.minus"
        case .simulatorRuntimes: return "iphone"
        }
    }

    var subtitle: String {
        switch self {
        case .systemJunk:    return "Shared system caches in /Library"
        case .userCache:     return "Per-app caches in your user Library (rebuilt on demand)"
        case .browserCache:  return "Web caches only — never cookies, logins, history or bookmarks"
        case .logs:          return "System and application log files"
        case .tempFiles:     return "Temporary files in /private/tmp"
        case .downloads:     return "Large or old files sitting in your Downloads"
        case .trash:         return "User and volume trash bins"
        case .xcode:         return "DerivedData, archives, device support"
        case .largeOld:      return "Files over 100 MB not opened in a long time"
        case .installers:    return "Downloaded .dmg, .pkg, .zip and other installers/archives"
        case .iosBackups:    return "Local iPhone / iPad backups — review carefully before removing"
        case .launchAgents:  return "User and system launch agents/daemons"
        case .loginItems:    return "Apps that launch on login (read-only — manage in Settings)"
        case .installedApps: return "Uninstall apps and remove their leftover files"
        case .unusedApps:    return "Apps you haven't opened in 90+ days"
        case .largeFolders:  return "Largest folders inside your home directory"
        case .cloudFiles:    return "Large local files in iCloud Drive and cloud-synced folders"
        case .developerJunk: return "Package-manager & build caches — npm, uv, pip, cargo, Gradle, CocoaPods, Go"
        case .nodeModules:   return "Dependency folders in your projects — reinstall any time"
        case .simulatorRuntimes: return "Downloaded iOS/watchOS Simulator runtimes — re-downloadable in Xcode"
        }
    }

    /// Default cleaning posture. `.safe` categories are pre-selected; `.review`
    /// categories require the user to tick each item. The per-item level can still
    /// be upgraded to `.review` by `SafetyRules` when a path is protected.
    var safety: SafetyLevel {
        switch self {
        case .systemJunk, .userCache, .browserCache, .logs, .tempFiles, .trash, .xcode, .developerJunk:
            return .safe
        case .downloads, .largeOld, .installers, .iosBackups, .launchAgents, .loginItems,
             .installedApps, .unusedApps, .largeFolders, .cloudFiles,
             .nodeModules, .simulatorRuntimes:
            return .review
        }
    }

    /// Accent color used for the sidebar dot and the card highlight.
    var tint: Color {
        switch self {
        // All tints stay inside the locked teal→periwinkle→purple→slate ramp (no rainbow).
        case .systemJunk:        return Palette.cat[4]
        case .userCache:         return Palette.cat[0]
        case .browserCache:      return Palette.cat[2]
        case .logs:              return Palette.cat[4]
        case .tempFiles:         return Palette.cat[5]
        case .downloads:         return Palette.cat[2]
        case .trash:             return Palette.cat[5]
        case .xcode:             return Palette.cat[1]
        case .developerJunk:     return Palette.cat[0]
        case .largeOld:          return Palette.cat[3]
        case .installers:        return Palette.cat[1]
        case .iosBackups:        return Palette.cat[2]
        case .launchAgents:      return Palette.cat[4]
        case .loginItems:        return Palette.cat[4]
        case .installedApps:     return Palette.cat[0]
        case .unusedApps:        return Palette.cat[3]
        case .largeFolders:      return Palette.cat[3]
        case .cloudFiles:        return Palette.cat[1]
        case .nodeModules:       return Palette.cat[5]
        case .simulatorRuntimes: return Palette.cat[1]
        }
    }

    /// Items are permanently removed (Trash bins). Everything else uses
    /// `FileManager.trashItem` for safety.
    var permanentDelete: Bool { self == .trash }

    /// Deleted via `xcrun simctl runtime delete <id>` instead of the
    /// filesystem (runtimes live in root-owned /Library).
    var usesSimctl: Bool { self == .simulatorRuntimes }

    /// Read-only: list the items, no Clean button (manage via System Settings).
    var isReadOnly: Bool { self == .loginItems }

    /// Apps that can be uninstalled together with their leftover files.
    var supportsUninstall: Bool { self == .installedApps || self == .unusedApps }

    /// Path Apple's "open" handler uses to launch a Settings pane (only set
    /// for read-only kinds where the user is expected to manage elsewhere).
    var settingsURL: URL? {
        switch self {
        case .loginItems:
            return URL(string: "x-apple.systempreferences:com.apple.LoginItems-Settings.extension")
        default:
            return nil
        }
    }
}

struct JunkItem: Identifiable, Hashable {
    let id = UUID()
    let url: URL
    let size: Int64
    var selected: Bool = true
    /// Optional secondary line shown in the file row (e.g. "last opened 3 months ago").
    /// When nil the row falls back to showing the parent path.
    var detail: String? = nil
    /// CoreSimulator runtime identifier — set only for `.simulatorRuntimes` items.
    var simctlID: String? = nil
    /// Bundle identifier for `.app` items — drives leftover discovery in the uninstaller.
    var bundleID: String? = nil
    /// Last-opened date (large files, apps) — used for "old" filtering and sorting.
    var lastUsed: Date? = nil
    /// Content classification for the Large & Old Files finder.
    var fileKind: FileKind? = nil
    /// Effective per-item safety level (a safe-category item inside protected user
    /// data is shown as `.review`).
    var safety: SafetyLevel = .safe

    var displaySize: String {
        ByteCountFormatter.string(fromByteCount: size, countStyle: .file)
    }
}

struct JunkCategory: Identifiable {
    let id = UUID()
    let kind: JunkCategoryKind
    var items: [JunkItem] = []
    var isScanning: Bool = false
    var scanComplete: Bool = false

    var totalSize: Int64 { items.reduce(0) { $0 + $1.size } }
    var displayTotalSize: String {
        ByteCountFormatter.string(fromByteCount: totalSize, countStyle: .file)
    }

    var selectedItems: [JunkItem] { items.filter { $0.selected } }
    var selectedCount: Int { selectedItems.count }
    var selectedSize: Int64 { selectedItems.reduce(0) { $0 + $1.size } }
    var displaySelectedSize: String {
        ByteCountFormatter.string(fromByteCount: selectedSize, countStyle: .file)
    }

    var allSelected: Bool { !items.isEmpty && items.allSatisfy { $0.selected } }
    var noneSelected: Bool { items.allSatisfy { !$0.selected } }
}
