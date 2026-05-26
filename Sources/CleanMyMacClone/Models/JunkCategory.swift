import Foundation
import SwiftUI

enum JunkCategoryKind: String, CaseIterable, Identifiable, Hashable {
    case systemJunk = "System Junk"
    case trash = "Trash Bins"
    case xcode = "Xcode Junk"
    case mail = "Mail Attachments"
    case largeOld = "Large & Old Files"

    var id: String { rawValue }

    var symbolName: String {
        switch self {
        case .systemJunk: return "gearshape.2.fill"
        case .trash:      return "trash.fill"
        case .xcode:      return "hammer.fill"
        case .mail:       return "envelope.fill"
        case .largeOld:   return "doc.zipper"
        }
    }

    var subtitle: String {
        switch self {
        case .systemJunk: return "Caches, logs and temporary files"
        case .trash:      return "User and volume trash bins"
        case .xcode:      return "DerivedData, archives, device support"
        case .mail:       return "Downloaded Mail attachments"
        case .largeOld:   return "Files larger than 100 MB in your home"
        }
    }

    /// Accent color used for the sidebar dot and the card highlight.
    var tint: Color {
        switch self {
        case .systemJunk: return Color(red: 0.40, green: 0.90, blue: 0.55)
        case .trash:      return Color(red: 0.98, green: 0.55, blue: 0.30)
        case .xcode:      return Color(red: 0.45, green: 0.72, blue: 1.00)
        case .mail:       return Color(red: 0.98, green: 0.78, blue: 0.32)
        case .largeOld:   return Color(red: 0.78, green: 0.50, blue: 0.98)
        }
    }

    /// Items are permanently removed (Trash bins). Everything else uses
    /// `FileManager.trashItem` for safety.
    var permanentDelete: Bool { self == .trash }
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
