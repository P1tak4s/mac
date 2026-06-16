import SwiftUI

/// Top-level navigation. The sidebar shows the eight primary routes; `.protection`
/// is reachable from Tools (Malware Scan) without taking a sidebar slot.
enum AppRoute: String, CaseIterable, Identifiable {
    case overview, cleanup, applications, storage, performance, tools, activity, settings
    case protection   // not in sidebar — opened from Tools

    var id: String { rawValue }

    var title: String {
        switch self {
        case .overview: return "Overview"
        case .cleanup: return "Cleanup"
        case .applications: return "Applications"
        case .storage: return "Storage"
        case .performance: return "Performance"
        case .tools: return "Tools"
        case .activity: return "Activity"
        case .settings: return "Settings"
        case .protection: return "Malware Scan"
        }
    }

    var icon: String {
        switch self {
        case .overview: return "rectangle.3.group.fill"
        case .cleanup: return "sparkles"
        case .applications: return "square.grid.2x2.fill"
        case .storage: return "internaldrive.fill"
        case .performance: return "bolt.fill"
        case .tools: return "wrench.and.screwdriver.fill"
        case .activity: return "waveform.path.ecg"
        case .settings: return "gearshape.fill"
        case .protection: return "checkerboard.shield"
        }
    }

    /// Sidebar grouping.
    static let workspace: [AppRoute] = [.overview, .cleanup, .applications, .storage, .performance]
    static let system: [AppRoute] = [.tools, .activity, .settings]
}
