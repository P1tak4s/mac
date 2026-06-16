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

    /// Per-section accent color (the colorful theme).
    var accent: Color {
        switch self {
        case .overview:     return Color(red: 0.74, green: 0.40, blue: 0.97) // purple
        case .cleanup:      return Color(red: 0.36, green: 0.86, blue: 0.52) // green
        case .applications: return Color(red: 0.42, green: 0.62, blue: 1.00) // blue
        case .storage:      return Color(red: 0.30, green: 0.84, blue: 0.85) // teal
        case .performance:  return Color(red: 1.00, green: 0.62, blue: 0.30) // orange
        case .tools:        return Color(red: 0.42, green: 0.78, blue: 0.95) // cyan
        case .activity:     return Color(red: 0.62, green: 0.45, blue: 0.95) // violet
        case .settings:     return Color(red: 0.66, green: 0.68, blue: 0.86) // slate
        case .protection:   return Color(red: 0.96, green: 0.42, blue: 0.65) // pink
        }
    }

    /// Three-stop background gradient for the section.
    var gradientColors: [Color] {
        func c(_ r: Double, _ g: Double, _ b: Double) -> Color { Color(red: r, green: g, blue: b) }
        switch self {
        case .overview:     return [c(0.20, 0.08, 0.32), c(0.40, 0.16, 0.58), c(0.55, 0.26, 0.78)]
        case .cleanup:      return [c(0.05, 0.16, 0.09), c(0.10, 0.34, 0.18), c(0.18, 0.50, 0.28)]
        case .applications: return [c(0.05, 0.10, 0.25), c(0.12, 0.22, 0.52), c(0.28, 0.18, 0.60)]
        case .storage:      return [c(0.05, 0.16, 0.18), c(0.08, 0.32, 0.36), c(0.16, 0.46, 0.46)]
        case .performance:  return [c(0.20, 0.09, 0.04), c(0.50, 0.22, 0.08), c(0.72, 0.38, 0.16)]
        case .tools:        return [c(0.05, 0.16, 0.26), c(0.10, 0.30, 0.50), c(0.18, 0.44, 0.66)]
        case .activity:     return [c(0.10, 0.05, 0.25), c(0.20, 0.11, 0.42), c(0.32, 0.20, 0.55)]
        case .settings:     return [c(0.09, 0.10, 0.16), c(0.16, 0.18, 0.28), c(0.24, 0.26, 0.40)]
        case .protection:   return [c(0.22, 0.06, 0.14), c(0.45, 0.10, 0.30), c(0.60, 0.18, 0.42)]
        }
    }
}
