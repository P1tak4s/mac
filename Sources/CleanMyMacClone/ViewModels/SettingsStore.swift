import SwiftUI

enum AppearanceMode: String, CaseIterable, Identifiable {
    case system, light, dark
    var id: String { rawValue }
    var label: String { rawValue.capitalized }
    var colorScheme: ColorScheme? {
        switch self {
        case .system: return nil
        case .light:  return .light
        case .dark:   return .dark
        }
    }
}

enum CleanupMode: String, CaseIterable, Identifiable {
    case safe, advanced
    var id: String { rawValue }
    var label: String { self == .safe ? "Safe" : "Advanced" }
    var detail: String {
        self == .safe
            ? "Only regenerable junk is pre-selected. Anything risky stays unselected."
            : "Review-first categories may also be pre-selected. You still confirm before any removal."
    }
}

/// App-wide preferences, persisted in UserDefaults. Plain `@Published` + `didSet`
/// (rather than `@AppStorage`, which is view-only) so any view can observe it.
@MainActor
final class SettingsStore: ObservableObject {
    private let defaults = UserDefaults.standard

    @Published var appearance: AppearanceMode { didSet { defaults.set(appearance.rawValue, forKey: "appearanceMode") } }
    @Published var cleanupMode: CleanupMode { didSet { defaults.set(cleanupMode.rawValue, forKey: "cleanupMode") } }
    @Published var exclusions: [String] { didSet { defaults.set(exclusions, forKey: "exclusions") } }

    init() {
        appearance = AppearanceMode(rawValue: defaults.string(forKey: "appearanceMode") ?? "") ?? .dark
        cleanupMode = CleanupMode(rawValue: defaults.string(forKey: "cleanupMode") ?? "") ?? .safe
        exclusions = (defaults.array(forKey: "exclusions") as? [String]) ?? []
    }

    var colorScheme: ColorScheme? { appearance.colorScheme }

    /// Always-protected folders (read-only display; full paths live in SafetyRules).
    let protectedFolders: [String] = [
        "Documents", "Desktop", "Pictures", "Movies", "Music",
        "iCloud Drive", "Dropbox", "OneDrive", "Google Drive", "Keychains"
    ]

    func addExclusion(_ path: String) {
        guard !path.isEmpty, !exclusions.contains(path) else { return }
        exclusions.append(path)
    }
    func removeExclusion(_ path: String) {
        exclusions.removeAll { $0 == path }
    }
}
