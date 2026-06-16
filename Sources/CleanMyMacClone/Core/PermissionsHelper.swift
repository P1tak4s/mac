import Foundation
import AppKit

/// Detects whether the app can see the privacy-protected corners of the disk and
/// helps the user grant Full Disk Access. We never *require* it — without it the
/// app still scans everything it can reach and reports what it had to skip.
enum PermissionsHelper {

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
