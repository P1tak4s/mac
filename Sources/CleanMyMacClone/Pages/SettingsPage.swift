import SwiftUI
import AppKit

struct SettingsPage: View {
    @ObservedObject var settings: SettingsStore
    @ObservedObject var scanner: ScannerViewModel

    var body: some View {
        PageScroll {
            appearanceSection
            cleanupSection
            permissionsSection
            protectedSection
            exclusionsSection
            aboutSection
        }
    }

    private func card<Content: View>(_ title: String, icon: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: Space.sm) {
            HStack(spacing: 7) { Image(systemName: icon).font(.system(size: 12)).foregroundStyle(Palette.textTertiary); Eyebrow(title) }
            content()
        }
        .padding(Space.md).frame(maxWidth: .infinity, alignment: .leading).glassCard()
    }

    private var appearanceSection: some View {
        card("Appearance", icon: "paintbrush.fill") {
            HStack(spacing: Space.sm) {
                ForEach(AppearanceMode.allCases) { mode in
                    SegPill(title: mode.label, active: settings.appearance == mode) { settings.appearance = mode }
                }
                Spacer()
            }
            Text("Mac CleanUP is designed dark-first. Light follows the same aura with inverted surfaces.")
                .font(.auraCaption).foregroundStyle(Palette.textTertiary)
        }
    }

    private var cleanupSection: some View {
        card("Cleanup Mode", icon: "slider.horizontal.3") {
            HStack(spacing: Space.sm) {
                ForEach(CleanupMode.allCases) { mode in
                    SegPill(title: mode.label, active: settings.cleanupMode == mode) { settings.cleanupMode = mode }
                }
                Spacer()
            }
            Text(settings.cleanupMode.detail).font(.auraCaption).foregroundStyle(Palette.textSecondary)
        }
    }

    private var permissionsSection: some View {
        card("Full Disk Access", icon: "lock.shield.fill") {
            HStack {
                StatusBadge(text: scanner.permissionStatus.label, tint: permissionTint, glyph: permissionGlyph)
                Spacer()
                AuraButton(title: "Open Privacy Settings", icon: "gear", style: .secondary) {
                    PermissionsHelper.openFullDiskAccessSettings()
                }
            }
            Text("Without Full Disk Access, Mac CleanUP still scans everything it can reach and reports exactly what it had to skip. Grant access for the deepest scan.")
                .font(.auraCaption).foregroundStyle(Palette.textSecondary).fixedSize(horizontal: false, vertical: true)

            if !scanner.lastScanSkippedDetails.isEmpty {
                Divider().overlay(Palette.hairline.opacity(0.5)).padding(.vertical, 2)
                HStack(spacing: 6) {
                    Image(systemName: "exclamationmark.triangle.fill").font(.system(size: 10)).foregroundStyle(Palette.warning)
                    Text("\(scanner.lastScanSkipped) location\(scanner.lastScanSkipped == 1 ? "" : "s") skipped on the last scan")
                        .font(.auraCallout).foregroundStyle(Palette.textSecondary)
                }
                ForEach(scanner.lastScanSkippedDetails.prefix(8)) { s in
                    VStack(alignment: .leading, spacing: 0) {
                        Text(pretty(s.url.path)).font(.auraMonoSm).foregroundStyle(Palette.textPrimary)
                            .lineLimit(1).truncationMode(.middle)
                        Text(s.reason).font(.auraCaption).foregroundStyle(Palette.textTertiary).lineLimit(1)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading).padding(.vertical, 2)
                }
            }
        }
    }

    private var permissionTint: Color {
        switch scanner.permissionStatus {
        case .granted: return Palette.success
        case .limited: return Palette.warning
        case .missing: return Palette.danger
        }
    }
    private var permissionGlyph: String {
        switch scanner.permissionStatus {
        case .granted: return "checkmark"
        case .limited: return "exclamationmark"
        case .missing: return "xmark"
        }
    }

    private var protectedSection: some View {
        card("Protected Folders", icon: "hand.raised.fill") {
            Text("These are never deleted automatically and are skipped by every cleanup.")
                .font(.auraCaption).foregroundStyle(Palette.textSecondary)
            FlowChips(items: settings.protectedFolders)
        }
    }

    private var exclusionsSection: some View {
        card("Scan Exclusions", icon: "minus.circle.fill") {
            HStack {
                Text("Folders Mac CleanUP will skip while scanning.").font(.auraCaption).foregroundStyle(Palette.textSecondary)
                Spacer()
                AuraButton(title: "Add Folder", icon: "plus", style: .secondary) { addExclusion() }
            }
            if settings.exclusions.isEmpty {
                Text("No custom exclusions.").font(.auraBody).foregroundStyle(Palette.textTertiary).padding(.top, 4)
            } else {
                ForEach(settings.exclusions, id: \.self) { path in
                    HStack {
                        Image(systemName: "folder").font(.system(size: 11)).foregroundStyle(Palette.textTertiary)
                        Text(pretty(path)).font(.auraMonoSm).foregroundStyle(Palette.textPrimary).lineLimit(1).truncationMode(.middle)
                        Spacer()
                        GhostIconButton(systemName: "xmark", help: "Remove") { settings.removeExclusion(path) }
                    }
                    .frame(height: 28)
                }
            }
        }
    }

    private var aboutSection: some View {
        card("About", icon: "info.circle.fill") {
            FactRow(label: "Mac CleanUP", value: "2.0")
            Divider().overlay(Palette.hairline.opacity(0.5))
            FactRow(label: "Cleaning", value: "Move to Trash (reversible)")
            Divider().overlay(Palette.hairline.opacity(0.5))
            FactRow(label: "Data", value: "100% local · nothing leaves your Mac")
        }
    }

    private func addExclusion() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.allowsMultipleSelection = false
        panel.prompt = "Exclude"
        if panel.runModal() == .OK, let url = panel.url { settings.addExclusion(url.path) }
    }
    private func pretty(_ path: String) -> String {
        path.replacingOccurrences(of: FileManager.default.homeDirectoryForCurrentUser.path, with: "~")
    }
}

/// Simple wrapping chip row.
struct FlowChips: View {
    let items: [String]
    var body: some View {
        let columns = [GridItem(.adaptive(minimum: 110), spacing: Space.xs)]
        LazyVGrid(columns: columns, alignment: .leading, spacing: Space.xs) {
            ForEach(items, id: \.self) { item in
                HStack(spacing: 5) {
                    Image(systemName: "lock.fill").font(.system(size: 8)).foregroundStyle(Palette.textTertiary)
                    Text(item).font(.auraCallout).foregroundStyle(Palette.textSecondary).lineLimit(1)
                }
                .padding(.horizontal, Space.sm).padding(.vertical, 5)
                .background(Palette.glassFill, in: Capsule())
                .overlay(Capsule().strokeBorder(Palette.hairline, lineWidth: 1))
            }
        }
    }
}
