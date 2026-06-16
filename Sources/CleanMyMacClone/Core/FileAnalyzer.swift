import Foundation
import CoreServices
import CryptoKit

// MARK: - File classification

/// Coarse content type used by the Large & Old Files finder to label rows and to
/// recognise installers / archives that are safe-ish to remove after a download.
enum FileKind: String {
    case installer = "Installer"
    case archive   = "Archive"
    case diskImage = "Disk Image"
    case video     = "Video"
    case audio     = "Audio"
    case image     = "Image"
    case document  = "Document"
    case other     = "File"

    var symbol: String {
        switch self {
        case .installer: return "shippingbox.fill"
        case .archive:   return "doc.zipper"
        case .diskImage: return "opticaldiscdrive.fill"
        case .video:     return "film.fill"
        case .audio:     return "music.note"
        case .image:     return "photo.fill"
        case .document:  return "doc.fill"
        case .other:     return "doc"
        }
    }
}

/// Pure, side-effect-free analysis helpers shared by the scanners. Kept free of
/// any deletion logic so it is trivially unit-testable.
enum FileAnalyzer {

    // MARK: Extensions

    static let installerExtensions: Set<String> = ["pkg", "mpkg", "app.zip"]
    static let diskImageExtensions: Set<String> = ["dmg", "iso", "sparseimage", "sparsebundle", "cdr"]
    static let archiveExtensions: Set<String>   = ["zip", "rar", "7z", "tar", "gz", "tgz", "bz2", "xz", "zst"]
    static let videoExtensions: Set<String>     = ["mov", "mp4", "m4v", "avi", "mkv", "webm", "flv"]
    static let audioExtensions: Set<String>     = ["mp3", "wav", "aiff", "flac", "m4a", "aac"]
    static let imageExtensions: Set<String>     = ["jpg", "jpeg", "png", "gif", "tiff", "heic", "raw", "psd"]
    static let documentExtensions: Set<String>  = ["pdf", "doc", "docx", "xls", "xlsx", "ppt", "pptx", "pages", "key", "numbers"]

    /// Classify a file by extension.
    static func kind(of url: URL) -> FileKind {
        let ext = url.pathExtension.lowercased()
        if ext == "pkg" || ext == "mpkg" { return .installer }
        if diskImageExtensions.contains(ext) { return .diskImage }
        if archiveExtensions.contains(ext)   { return .archive }
        if videoExtensions.contains(ext)     { return .video }
        if audioExtensions.contains(ext)     { return .audio }
        if imageExtensions.contains(ext)     { return .image }
        if documentExtensions.contains(ext)  { return .document }
        return .other
    }

    /// Disk images, installers and archives — the classic "downloaded once, never
    /// needed again" clutter. Used by the Installers & Archives category.
    static func isInstallerOrArchive(_ url: URL) -> Bool {
        switch kind(of: url) {
        case .installer, .archive, .diskImage: return true
        default: return false
        }
    }

    // MARK: Dates

    /// The most reliable "last opened" date macOS exposes.
    ///
    /// Spotlight's `kMDItemLastUsedDate` reflects an actual *open*, which `atime`
    /// does not (Time Machine, backups and indexers touch atime). Falls back to the
    /// filesystem access date, then the modification date.
    static func lastUsedDate(for url: URL) -> Date? {
        if let item = MDItemCreate(nil, url.path as CFString),
           let used = MDItemCopyAttribute(item, kMDItemLastUsedDate) as? Date {
            return used
        }
        let values = try? url.resourceValues(forKeys: [.contentAccessDateKey, .contentModificationDateKey])
        return values?.contentAccessDate ?? values?.contentModificationDate
    }

    /// Whole days since `date`, or `nil` if unknown.
    static func daysSince(_ date: Date?, now: Date = Date()) -> Int? {
        guard let date else { return nil }
        return Calendar.current.dateComponents([.day], from: date, to: now).day
    }

    /// Human "3 months ago" style string for a row's detail line.
    static func relativeString(_ date: Date?, now: Date = Date()) -> String {
        guard let date else { return "never opened" }
        let f = RelativeDateTimeFormatter()
        f.unitsStyle = .full
        return f.localizedString(for: date, relativeTo: now)
    }

    // MARK: Duplicate detection (detect-only)

    /// Group candidate files that look like duplicates: identical byte size *and*
    /// identical hash of the first 256 KB. This is intentionally a heuristic for
    /// surfacing copies; it never deletes anything.
    ///
    /// Returns the URLs that are the *second or later* copy within a group, so the
    /// caller can tag them "possible duplicate" while leaving one original untagged.
    static func probableDuplicates(among urls: [URL]) -> Set<URL> {
        // Bucket by size first — only same-size files can be duplicates.
        var bySize: [Int64: [URL]] = [:]
        for url in urls {
            guard let size = (try? url.resourceValues(forKeys: [.fileSizeKey]))?.fileSize,
                  size > 0 else { continue }
            bySize[Int64(size), default: []].append(url)
        }

        var dupes: Set<URL> = []
        for (_, group) in bySize where group.count > 1 {
            var seenHashes: [String: URL] = [:]
            for url in group {
                guard let hash = partialHash(of: url) else { continue }
                if seenHashes[hash] != nil {
                    dupes.insert(url)        // a later copy
                } else {
                    seenHashes[hash] = url   // keep the first as the original
                }
            }
        }
        return dupes
    }

    /// SHA-256 of up to the first 256 KB of a file — cheap and good enough to
    /// distinguish look-alike large files without reading them whole.
    private static func partialHash(of url: URL) -> String? {
        guard let handle = try? FileHandle(forReadingFrom: url) else { return nil }
        defer { try? handle.close() }
        let data = (try? handle.read(upToCount: 256 * 1024)) ?? Data()
        guard !data.isEmpty else { return nil }
        return SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
    }
}
