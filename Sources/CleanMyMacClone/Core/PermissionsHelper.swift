import Foundation
import AppKit

/// Tri-state Full Disk Access result.
enum PermissionStatus {
    case granted   // all probed protected dirs readable (or none present to test)
    case limited   // some readable, some blocked
    case missing   // protected dirs present but all blocked

    var label: String {
        switch self {
        case .granted: return "Granted"
        case .limited: return "Limited"
        case .missing: return "Missing"
        }
    }
}

/// Detects whether the app can see the privacy-protected corners of the disk and
/// helps the user grant Full Disk Access. We never *require* it — without it the
/// app still scans everything it can reach and reports what it had to skip.
enum PermissionsHelper {

    /// FDA-gated probe directories (reading their contents requires Full Disk Access).
    private static var probes: [String] {
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        return [
            "\(home)/Library/Safari",
            "\(home)/Library/Mail",
            "\(home)/Library/Application Support/com.apple.TCC",
            "\(home)/Library/Application Support/MobileSync",
            "\(home)/Library/Cookies"
        ]
    }

    /// Granted / Limited / Missing based on how many gated dirs we can actually read.
    static func status() -> PermissionStatus {
        var existing = 0, readable = 0
        for path in probes where FileManager.default.fileExists(atPath: path) {
            existing += 1
            if (try? FileManager.default.contentsOfDirectory(atPath: path)) != nil { readable += 1 }
        }
        if existing == 0 { return .granted }       // nothing to test — don't nag
        if readable == 0 { return .missing }
        if readable == existing { return .granted }
        return .limited
    }

    /// Heuristic FDA check: try to list a TCC-protected directory. Reading
    /// `~/Library/Safari` (or Mail / MobileSync) is blocked unless Full Disk Access
    /// is granted. If none of the probes exist we can't tell, so we don't nag.
    static func hasFullDiskAccess() -> Bool {
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        let probes = [
            "\(home)/Library/Safari",
            "\(home)/Library/Mail",
            "\(home)/Library/Application Support/com.apple.TCC",
            "\(home)/Library/Application Support/MobileSync"
        ]
        for path in probes where FileManager.default.fileExists(atPath: path) {
            return (try? FileManager.default.contentsOfDirectory(atPath: path)) != nil
        }
        return true   // indeterminate — assume fine rather than show a false warning
    }

    /// Open System Settings → Privacy & Security → Full Disk Access.
    static func openFullDiskAccessSettings() {
        let urls = [
            "x-apple.systempreferences:com.apple.preference.security?Privacy_AllFiles",
            "x-apple.systempreferences:com.apple.settings.PrivacySecurity.extension"
        ]
        for raw in urls {
            if let url = URL(string: raw), NSWorkspace.shared.open(url) { return }
        }
    }
}
