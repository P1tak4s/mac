import Foundation

/// Built-in, offline catalog of known macOS adware / PUP families plus the
/// heuristics used to flag suspicious persistence. This is what makes the scan
/// "antivirus-like" without a licensed signature feed: every fragment below maps
/// to a publicly-documented Mac threat family or a well-known malicious technique.
///
/// All matching is pure and case-insensitive so it can be unit-tested in isolation.
enum ThreatDefinitions {

    /// Launch-agent / daemon **Label** fragments belonging to known adware/malware
    /// families. A match is treated as a confirmed threat.
    static let malwareLabelFragments: [String] = [
        "com.genieo", "com.vsearch", "com.pcvark", "com.installcore", "installmac",
        "com.bundlore", "com.adload", "com.mughthesec", "com.crossrider", "com.spigot",
        "com.conduit", "com.pirrit", "com.shlayer", "com.aobo", "com.mackeeper",
        "com.kuaizip", "com.premieropinion", "com.tuneupmymac", "com.advancedmaccleaner",
        "com.maccleanup", "com.searchmine", "com.trovi", "com.geneic", "com.macsearch",
        "com.cleanparser", "com.systemspecial", "com.operativemac", "com.weknow",
    ]

    /// Application / support-folder **name** fragments for adware & scareware apps.
    /// Kept specific (full product names) so legitimate utilities are not flagged.
    static let adwareNameFragments: [String] = [
        "mackeeper", "advanced mac cleaner", "mac auto fixer", "mac cleanup pro",
        "macoptimizer", "mac adware cleaner", "mac space reviver", "mac tonic",
        "mac mechanic", "genieo", "installmac", "spigot", "mackeeperahelper",
        "search marquis", "searchmine", "trovi", "weknow", "pcvark", "smart mac booster",
        "mac speedup pro", "advanced mac tuneup",
    ]

    /// Command fragments that indicate a launch item is fetching/executing remote or
    /// obfuscated code — the classic macOS dropper persistence pattern.
    static let suspiciousArgFragments: [String] = [
        "/tmp/", "/private/tmp/", "/users/shared/", "/var/tmp/",
        "curl ", "curl-", "wget ", "| sh", "|sh", "| bash", "|bash",
        "base64 --decode", "base64 -d", "openssl enc", "osascript -e",
        "python -c", "python3 -c", "eval(", " -nop ", "powershell",
    ]

    /// Our own bundle id — never flag ourselves.
    static let ownBundleID = "local.cleanmymacclone"

    // MARK: Pure matchers

    /// Returns the matched family name if `label` belongs to a known threat family.
    static func matchedMalwareLabel(_ label: String) -> String? {
        let l = label.lowercased()
        return malwareLabelFragments.first { l.contains($0) }
    }

    /// Returns the matched family name if `name` looks like a known adware product.
    static func matchedAdwareName(_ name: String) -> String? {
        let n = name.lowercased()
        guard !n.contains("clean up") else { return nil }   // guard against our own brand
        return adwareNameFragments.first { n.contains($0) }
    }

    /// Returns a human reason if the launch-item command looks malicious, else nil.
    static func suspiciousReason(programArguments: [String], runAtLoad: Bool) -> String? {
        let joined = programArguments.joined(separator: " ").lowercased()
        guard let hit = suspiciousArgFragments.first(where: { joined.contains($0) }) else { return nil }
        let where_ = runAtLoad ? "runs at login and " : ""
        switch hit {
        case "/tmp/", "/private/tmp/", "/var/tmp/", "/users/shared/":
            return "\(where_)launches an executable from a temporary/shared folder"
        case "curl ", "curl-", "wget ", "| sh", "|sh", "| bash", "|bash":
            return "\(where_)downloads and runs code from the internet"
        case "base64 --decode", "base64 -d", "openssl enc":
            return "\(where_)executes obfuscated (encoded) commands"
        case "osascript -e", "python -c", "python3 -c", "eval(":
            return "\(where_)runs inline scripts"
        default:
            return "\(where_)uses a suspicious command pattern"
        }
    }
}
