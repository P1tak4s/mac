import Foundation

/// Minimal shell-style glob resolver (`*` and `?`) over the filesystem. Pulled out
/// of the scanner so the matching rules can be unit-tested in isolation.
enum GlobMatcher {

    /// Resolve the path components (some of which may contain wildcards) against the
    /// filesystem, starting at `base`. Non-wildcard components are appended verbatim;
    /// wildcard components expand to every matching directory entry.
    static func resolve(parts: [String], base: String, fileManager: FileManager = .default) -> [URL] {
        var current: [String] = [base]
        for part in parts {
            if part.contains("*") || part.contains("?") {
                let regex = regex(for: part)
                var next: [String] = []
                for dir in current {
                    guard let entries = try? fileManager.contentsOfDirectory(atPath: dir) else { continue }
                    for entry in entries where matches(entry, regex: regex) {
                        next.append((dir as NSString).appendingPathComponent(entry))
                    }
                }
                current = next
            } else {
                current = current.map { ($0 as NSString).appendingPathComponent(part) }
            }
        }
        return current.map { URL(fileURLWithPath: $0) }
    }

    /// True when `name` matches the glob `pattern` (`*`, `?`). Exposed for tests.
    static func matches(_ name: String, pattern: String) -> Bool {
        matches(name, regex: regex(for: pattern))
    }

    private static func matches(_ name: String, regex: NSRegularExpression) -> Bool {
        let range = NSRange(name.startIndex..., in: name)
        return regex.firstMatch(in: name, range: range) != nil
    }

    /// Translate a glob into an anchored regular expression, escaping regex
    /// metacharacters so `file.cache` only matches a literal dot.
    static func regex(for glob: String) -> NSRegularExpression {
        var pattern = "^"
        for ch in glob {
            switch ch {
            case "*": pattern += ".*"
            case "?": pattern += "."
            case ".", "(", ")", "[", "]", "{", "}", "+", "^", "$", "|", "\\":
                pattern += "\\\(ch)"
            default:
                pattern += String(ch)
            }
        }
        pattern += "$"
        return (try? NSRegularExpression(pattern: pattern)) ?? (try! NSRegularExpression(pattern: "^$"))
    }
}
