import Foundation

// MARK: - Safety level

/// How aggressively a category or item may be cleaned.
///
/// - `.safe`   — regenerable junk (caches, logs, temp files, trash). Selected by
///                default and eligible for one-click cleaning.
/// - `.review` — anything that could be wanted (large personal files, whole apps,
///                cloud data, installers). Never selected automatically; the user
///                must tick each item before it can be removed.
enum SafetyLevel: String, Hashable {
    case safe
    case review

    var label: String {
        switch self {
        case .safe:   return "Safe to clean"
        case .review: return "Review first"
        }
    }

    var symbol: String {
        switch self {
        case .safe:   return "checkmark.shield.fill"
        case .review: return "exclamationmark.triangle.fill"
        }
    }
}

// MARK: - SafetyRules

/// The single source of truth for what may and may not be deleted.
///
/// Two tiers of protection:
///
/// 1. **Never-delete** (`isNeverDelete`) — keychains, Mail, Messages, the Photos
///    library, browser profiles / cookies / logins / bookmarks, system folders and
///    the app's own bundle. These are *hard-blocked*: the scanner never lists them
///    and `Cleaner` refuses them even if one somehow reaches a delete call. This is
///    defence-in-depth, not a UI nicety.
///
/// 2. **Protected user data** (`isProtectedUserData`) — Desktop, Documents,
///    Pictures, Music, Movies and connected cloud drives (iCloud, Dropbox, Google
///    Drive, OneDrive). These *may* be shown (Space Lens, Large Files, Cloud) but
///    are always `.review`, never auto-selected, and only ever removed when the
///    user explicitly ticks an individual file.
///
/// Path matching is component-wise (after symlink resolution + standardisation) so
/// `~/Documents-old` is never mistaken for `~/Documents`.
enum SafetyRules {

    // MARK: Resolved roots

    static var home: URL {
        FileManager.default.homeDirectoryForCurrentUser.standardizedFileURL
    }

    /// The running app's own bundle — never let the cleaner eat itself.
    static var ownBundle: URL {
        URL(fileURLWithPath: Bundle.main.bundlePath).standardizedFileURL
    }

    // MARK: Hard never-delete locations

    /// Absolute path prefixes that must never be deletable, regardless of how the
    /// user got there. Kept conservative on purpose.
    static func neverDeleteRoots() -> [URL] {
        let h = home.path
        let names: [String] = [
            // Credentials & secrets
            "\(h)/Library/Keychains",
            "/Library/Keychains",
            // Mail store & Messages history
            "\(h)/Library/Mail",
            "\(h)/Library/Messages",
            // Photos libraries (the real ones live in Pictures, but guard both)
            "\(h)/Library/Photos",
            "\(h)/Pictures/Photos Library.photoslibrary",
            // System integrity
            "/System",
            "/usr",
            "/bin",
            "/sbin",
            "/Library/Apple",
        ]
        return names.map { URL(fileURLWithPath: $0).standardizedFileURL }
    }

    /// Distinctive credential / profile filenames. Blocked anywhere they appear so a
    /// stray scan path can never sweep up a login database. Deliberately limited to
    /// unique, unambiguous names — common words like "Preferences" or "Bookmarks"
    /// are *not* listed, because browser scanning only ever touches `Cache` folders
    /// (never profile stores) and blanket-blocking common names would hide real junk.
    static let neverDeleteFileNames: Set<String> = [
        // Chromium family (Chrome / Brave / Edge)
        "cookies", "cookies-journal",
        "login data", "login data-journal",
        "local state",
        // Firefox
        "key3.db", "key4.db", "logins.json", "cert9.db",
        "places.sqlite", "cookies.sqlite",
        // Safari
        "cookies.binarycookies",
        // Generic credential stores
        "id_rsa", "id_ed25519",
    ]

    // MARK: Protected (review-only) user data

    /// User-content folders + connected cloud drives. Shown but never auto-cleaned.
    static func protectedUserRoots() -> [URL] {
        let h = home.path
        var paths: [String] = [
            "\(h)/Desktop",
            "\(h)/Documents",
            "\(h)/Pictures",
            "\(h)/Music",
            "\(h)/Movies",
            // iCloud Drive
            "\(h)/Library/Mobile Documents",
            // Bare-folder cloud mounts (older clients)
            "\(h)/Dropbox",
            "\(h)/Google Drive",
            "\(h)/OneDrive",
        ]
        // Modern File Provider cloud mounts: ~/Library/CloudStorage/<Provider-...>
        let cloudStorage = "\(h)/Library/CloudStorage"
        if let entries = try? FileManager.default.contentsOfDirectory(atPath: cloudStorage) {
            paths.append(contentsOf: entries.map { "\(cloudStorage)/\($0)" })
        }
        return paths.map { URL(fileURLWithPath: $0).standardizedFileURL }
    }

    // MARK: Public predicates

    /// True when `url` (or any ancestor) is a hard-protected location, a sensitive
    /// credential file, the app's own bundle, the home root or the volume root.
    static func isNeverDelete(_ url: URL) -> Bool {
        let resolved = normalize(url)

        // The app must never delete itself.
        if isWithin(resolved, ownBundle) { return true }

        // Volume root and the bare home folder are never deletable.
        if resolved.path == "/" || resolved.path == home.path { return true }

        // Sensitive filename anywhere (defence-in-depth).
        if neverDeleteFileNames.contains(resolved.lastPathComponent.lowercased()) { return true }

        for root in neverDeleteRoots() where isWithin(resolved, root) {
            return true
        }
        return false
    }

    /// True when `url` lives inside a review-only user-data root.
    static func isProtectedUserData(_ url: URL) -> Bool {
        let resolved = normalize(url)
        for root in protectedUserRoots() where isWithin(resolved, root) {
            return true
        }
        return false
    }

    /// The effective safety level for a concrete path, taking the category default
    /// as the floor. A `.safe` category item that happens to live in protected user
    /// data is upgraded to `.review`.
    static func level(for url: URL, categoryDefault: SafetyLevel) -> SafetyLevel {
        if categoryDefault == .review { return .review }
        return isProtectedUserData(url) ? .review : .safe
    }

    /// Final gate used by `Cleaner` before any destructive action. Returns a reason
    /// string when the path is refused so the UI can explain the skip.
    static func canDelete(_ url: URL) -> (allowed: Bool, reason: String?) {
        if isNeverDelete(url) {
            return (false, "Protected system, credential or personal-data location")
        }
        return (true, nil)
    }

    // MARK: Path helpers

    /// Resolve symlinks then standardise, so comparisons are robust and we never
    /// follow a symlink out of an allowed area.
    static func normalize(_ url: URL) -> URL {
        url.resolvingSymlinksInPath().standardizedFileURL
    }

    /// Component-wise containment: is `url` equal to, or nested under, `base`?
    /// Avoids the classic `/a/Documents-old` vs `/a/Documents` substring bug.
    static func isWithin(_ url: URL, _ base: URL) -> Bool {
        let u = url.standardizedFileURL.pathComponents
        let b = base.standardizedFileURL.pathComponents
        guard u.count >= b.count else { return false }
        return Array(u.prefix(b.count)) == b
    }
}
