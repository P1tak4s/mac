import Foundation
import SwiftUI

enum JunkCategoryKind: String, CaseIterable, Identifiable, Hashable {
    case systemJunk    = "System Junk"
    case trash         = "Trash Bins"
    case xcode         = "Xcode Junk"
    case mail          = "Mail Attachments"
    case largeOld      = "Large & Old Files"
    case launchAgents  = "Launch Agents"
    case loginItems    = "Login Items"
    case installedApps = "Installed Apps"
    case largeFolders  = "Largest Folders"
    case cloudFiles    = "Cloud Storage"

    var id: String { rawValue }

    var symbolName: String {
        switch self {
        case .systemJunk:    return "gearshape.2.fill"
        case .trash:         return "trash.fill"
        case .xcode:         return "hammer.fill"
        case .mail:          return "envelope.fill"
        case .largeOld:      return "doc.zipper"
        case .launchAgents:  return "bolt.shield.fill"
        case .loginItems:    return "power.circle.fill"
        case .installedApps: return "app.badge.fill"
        case .largeFolders:  return "folder.fill"
        case .cloudFiles:    return "icloud.fill"
        }
    }

    var subtitle: String {
        switch self {
        case .systemJunk:    return "Caches, logs and temporary files"
        case .trash:         return "User and volume trash bins"
        case .xcode:         return "DerivedData, archives, device support"
        case .mail:          return "Downloaded Mail attachments"
        case .largeOld:      return "Files larger than 100 MB in your home"
        case .launchAgents:  return "User and system launch agents/daemons"
        case .loginItems:    return "Apps that launch on login (read-only — manage in Settings)"
        case .installedApps: return "Move .app bundles to Trash to uninstall them"
        case .largeFolders:  return "Largest folders inside your home directory"
        case .cloudFiles:    return "Large local files in iCloud Drive and cloud-synced folders"
        }
    }

    /// Accent color used for the sidebar dot and the card highlight.
    var tint: Color {
        switch self {
        case .systemJunk:    return Color(red: 0.40, green: 0.90, blue: 0.55)
        case .trash:         return Color(red: 0.98, green: 0.55, blue: 0.30)
        case .xcode:         return Color(red: 0.45, green: 0.72, blue: 1.00)
        case .mail:          return Color(red: 0.98, green: 0.78, blue: 0.32)
        case .largeOld:      return Color(red: 0.78, green: 0.50, blue: 0.98)
        case .launchAgents:  return Color(red: 0.96, green: 0.42, blue: 0.65)
        case .loginItems:    return Color(red: 1.00, green: 0.62, blue: 0.30)
        case .installedApps: return Color(red: 0.42, green: 0.62, blue: 1.00)
        case .largeFolders:  return Color(red: 0.62, green: 0.45, blue: 0.98)
        case .cloudFiles:    return Color(red: 0.42, green: 0.78, blue: 0.95)
        }
    }

    /// Items are permanently removed (Trash bins). Everything else uses
    /// `FileManager.trashItem` for safety.
    var permanentDelete: Bool { self == .trash }

    /// Read-only: list the items, no Clean button (manage via System Settings).
    var isReadOnly: Bool { self == .loginItems }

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
