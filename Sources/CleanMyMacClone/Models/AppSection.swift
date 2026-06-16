import SwiftUI

struct HeroFeature: Identifiable, Hashable {
    let id = UUID()
    let title: String
    let symbol: String
}

enum AppSection: String, CaseIterable, Identifiable, Hashable {
    case smartCare    = "Smart Care"
    case cleanup      = "Cleanup"
    case protection   = "Protection"
    case performance  = "Performance"
    case applications = "Applications"
    case myClutter    = "My Clutter"
    case spaceLens    = "Space Lens"
    case cloudCleanup = "Cloud Cleanup"
    case myTools      = "My Tools"
    case myActivity   = "My Activity"

    var id: String { rawValue }

    var heroTitle: String {
        switch self {
        case .cleanup: return "Junk Cleanup"
        default:       return rawValue
        }
    }

    var subtitle: String {
        switch self {
        case .smartCare:    return "Quick maintenance that takes care of the essentials."
        case .cleanup:      return "Clean your system to achieve maximum performance and reclaim more free space."
        case .protection:   return "Check your Mac for all kinds of threats and vulnerabilities."
        case .performance:  return "Keep your Mac in top shape with recommended maintenance."
        case .applications: return "Take control of your applications. Uninstall, update or remove old application leftovers."
        case .myClutter:    return "Sort through your files and reduce the mess in just a few clicks."
        case .spaceLens:    return "Visualize what's taking up the most disk space and clean up your storage quickly."
        case .cloudCleanup: return "Manage and clean up your connected cloud storage."
        case .myTools:      return "Power tools and utilities for your Mac."
        case .myActivity:   return "See your Mac health and recent activity."
        }
    }

    var sidebarIcon: String {
        switch self {
        case .smartCare:    return "display"
        case .cleanup:      return "drop.fill"
        case .protection:   return "hand.raised.fill"
        case .performance:  return "bolt.fill"
        case .applications: return "square.grid.2x2.fill"
        case .myClutter:    return "folder.fill"
        case .spaceLens:    return "magnifyingglass"
        case .cloudCleanup: return "cloud.fill"
        case .myTools:      return "square.stack.3d.up.fill"
        case .myActivity:   return "waveform.path.ecg"
        }
    }

    var heroIcon: String {
        switch self {
        case .smartCare:    return "desktopcomputer"
        case .cleanup:      return "circle.dashed.inset.filled"
        case .protection:   return "hand.raised.fill"
        case .performance:  return "bolt.fill"
        case .applications: return "square.grid.3x3.fill"
        case .myClutter:    return "folder.fill"
        case .spaceLens:    return "magnifyingglass"
        case .cloudCleanup: return "cloud.fill"
        case .myTools:      return "square.stack.3d.up.fill"
        case .myActivity:   return "waveform.path.ecg"
        }
    }

    var accent: Color {
        switch self {
        case .smartCare:    return Color(red: 0.74, green: 0.40, blue: 0.97)
        case .cleanup:      return Color(red: 0.36, green: 0.86, blue: 0.52)
        case .protection:   return Color(red: 0.96, green: 0.42, blue: 0.65)
        case .performance:  return Color(red: 1.00, green: 0.62, blue: 0.30)
        case .applications: return Color(red: 0.42, green: 0.62, blue: 1.00)
        case .myClutter:    return Color(red: 0.30, green: 0.84, blue: 0.85)
        case .spaceLens:    return Color(red: 0.62, green: 0.45, blue: 0.98)
        case .cloudCleanup: return Color(red: 0.42, green: 0.78, blue: 0.95)
        case .myTools:      return Color(red: 0.65, green: 0.65, blue: 0.85)
        case .myActivity:   return Color(red: 0.62, green: 0.45, blue: 0.95)
        }
    }

    /// Three-stop gradient for the section background.
    var gradientColors: [Color] {
        switch self {
        case .smartCare:    return [c(0.20, 0.08, 0.32), c(0.45, 0.18, 0.65), c(0.62, 0.30, 0.85)]
        case .cleanup:      return [c(0.05, 0.16, 0.09), c(0.10, 0.34, 0.18), c(0.20, 0.55, 0.30)]
        case .protection:   return [c(0.22, 0.06, 0.14), c(0.45, 0.10, 0.30), c(0.62, 0.18, 0.42)]
        case .performance:  return [c(0.20, 0.08, 0.04), c(0.55, 0.22, 0.08), c(0.78, 0.40, 0.18)]
        case .applications: return [c(0.05, 0.10, 0.25), c(0.12, 0.22, 0.55), c(0.30, 0.18, 0.65)]
        case .myClutter:    return [c(0.05, 0.16, 0.18), c(0.08, 0.32, 0.36), c(0.18, 0.48, 0.46)]
        case .spaceLens:    return [c(0.10, 0.05, 0.28), c(0.25, 0.15, 0.55), c(0.40, 0.22, 0.75)]
        case .cloudCleanup: return [c(0.05, 0.18, 0.30), c(0.10, 0.32, 0.55), c(0.20, 0.48, 0.72)]
        case .myTools:      return [c(0.10, 0.10, 0.18), c(0.18, 0.18, 0.30), c(0.25, 0.25, 0.42)]
        case .myActivity:   return [c(0.10, 0.05, 0.25), c(0.18, 0.10, 0.42), c(0.32, 0.20, 0.55)]
        }
    }

    var features: [HeroFeature] {
        switch self {
        case .smartCare: return [
            .init(title: "Quick Scan",     symbol: "magnifyingglass.circle.fill"),
            .init(title: "System Tune-up", symbol: "gearshape.fill"),
            .init(title: "Security Check", symbol: "checkerboard.shield")
        ]
        case .cleanup: return [
            .init(title: "System Junk",         symbol: "gearshape.2.fill"),
            .init(title: "User Cache",          symbol: "person.crop.circle.badge.xmark"),
            .init(title: "Browser Caches",      symbol: "globe"),
            .init(title: "Developer Caches",    symbol: "shippingbox.fill"),
            .init(title: "Trash Bins",          symbol: "trash.fill")
        ]
        case .protection: return [
            .init(title: "Malware Removal",         symbol: "ant.fill"),
            .init(title: "Privacy Check",           symbol: "eye.slash.fill"),
            .init(title: "Application Permissions", symbol: "lock.shield.fill")
        ]
        case .performance: return [
            .init(title: "Maintenance Tasks", symbol: "wrench.and.screwdriver.fill"),
            .init(title: "Login Items",       symbol: "power.circle.fill"),
            .init(title: "Background Items",  symbol: "rectangle.stack.fill")
        ]
        case .applications: return [
            .init(title: "App Uninstaller", symbol: "trash.square.fill"),
            .init(title: "Unused Apps",     symbol: "clock.badge.xmark.fill"),
            .init(title: "File Leftovers",  symbol: "doc.on.doc.fill")
        ]
        case .myClutter: return [
            .init(title: "Large & Old Files", symbol: "doc.zipper"),
            .init(title: "Installers",        symbol: "shippingbox.fill"),
            .init(title: "iOS Backups",       symbol: "iphone.gen2"),
            .init(title: "node_modules",      symbol: "folder.badge.minus"),
            .init(title: "Largest Folders",   symbol: "folder.fill")
        ]
        case .spaceLens: return [
            .init(title: "Visual Storage Map",     symbol: "internaldrive.fill"),
            .init(title: "Hidden Files Uncovered", symbol: "eye.fill"),
            .init(title: "Large Folders Overview", symbol: "folder.fill")
        ]
        case .cloudCleanup: return [
            .init(title: "iCloud Drive",  symbol: "icloud.fill"),
            .init(title: "Dropbox",       symbol: "shippingbox.fill"),
            .init(title: "Google Drive",  symbol: "externaldrive.fill")
        ]
        case .myTools:    return []
        case .myActivity: return []
        }
    }

    /// Which scan categories this section actually runs.
    var junkCategories: [JunkCategoryKind] {
        switch self {
        case .smartCare:    return [.systemJunk, .userCache, .browserCache, .developerJunk, .xcode, .trash]
        case .cleanup:      return [.systemJunk, .userCache, .browserCache, .developerJunk, .xcode, .simulatorRuntimes, .trash]
        case .myClutter:    return [.largeOld, .installers, .iosBackups, .nodeModules, .largeFolders]
        case .protection:   return []   // handled by the dedicated threat scan (ProtectionView)
        case .performance:  return [.loginItems]
        case .applications: return [.installedApps, .unusedApps]
        case .spaceLens:    return [.largeFolders]
        case .cloudCleanup: return [.cloudFiles]
        case .myTools, .myActivity: return []
        }
    }

    var contentMode: SectionContentMode {
        switch self {
        case .myTools:    return .tools
        case .myActivity: return .activity
        case .protection: return .protection
        default:          return junkCategories.isEmpty ? .placeholder : .scan
        }
    }

    var isImplemented: Bool { contentMode != .placeholder }

    /// Lower group in sidebar.
    var isUtility: Bool { self == .myTools || self == .myActivity }
}

enum SectionContentMode {
    case scan
    case tools
    case activity
    case protection
    case placeholder
}

private func c(_ r: Double, _ g: Double, _ b: Double) -> Color {
    Color(red: r, green: g, blue: b)
}
