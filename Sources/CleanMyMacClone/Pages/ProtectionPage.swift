import SwiftUI
import AppKit

struct ProtectionPage: View {
    @ObservedObject var scanner: ScannerViewModel
    @Binding var route: AppRoute
    @State private var showConfirm = false

    var body: some View {
        PageScroll {
            header
            if scanner.isScanningThreats {
                scanningCard
            } else if scanner.threatScanComplete {
                if scanner.threats.isEmpty {
                    InfoState(icon: "checkmark.shield.fill", title: "Your Mac looks clean",
                              message: "No known adware, malware or suspicious launch items were found.")
                } else {
                    resultsHeader
                    ForEach(scanner.threats) { threat in ThreatRow(threat: threat, scanner: scanner) }
                }
            } else {
                introCard
            }
            disclaimer
        }
        .sheet(isPresented: $showConfirm) {
            ConfirmCleanSheet(count: scanner.selectedThreats.count, sizeText: scanner.displaySelectedThreatSize,
                              hasReview: true, permanentEmpty: false,
                              onConfirm: { showConfirm = false; Task { await scanner.removeSelectedThreats() } },
                              onCancel: { showConfirm = false })
        }
    }

    private var header: some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text("Malware & Adware Scan").font(.auraLargeTitle).tracking(-0.4).foregroundStyle(Palette.textPrimary)
                Text("Known threat families and suspicious-behaviour heuristics — fully offline.")
                    .font(.auraBody).foregroundStyle(Palette.textSecondary)
            }
            Spacer()
            AuraButton(title: "Back to Tools", icon: "chevron.left", style: .secondary) { route = .tools }
        }
    }

    private var introCard: some View {
        VStack(spacing: Space.md) {
            ZStack {
                RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Palette.purple.opacity(0.12))
                Image(systemName: "checkerboard.shield").font(.system(size: 32, weight: .semibold)).foregroundStyle(Palette.purple)
            }
            .frame(width: 72, height: 72)
            VStack(alignment: .leading, spacing: 8) {
                ForEach(checks, id: \.self) { line in
                    HStack(spacing: 8) {
                        Image(systemName: "checkmark.circle.fill").foregroundStyle(Palette.teal).font(.system(size: 12))
                        Text(line).font(.auraBody).foregroundStyle(Palette.textSecondary)
                        Spacer()
                    }
                }
            }
            .frame(maxWidth: 420)
            AuraButton(title: "Scan Now", icon: "magnifyingglass", style: .ai) { Task { await scanner.scanThreats() } }
        }
        .frame(maxWidth: .infinity).padding(.vertical, Space.xl).glassCard(cornerRadius: Radius.hero)
    }

    private var checks: [String] {
        ["Known adware/malware families (Genieo, Pirrit, AdLoad, MacKeeper…)",
         "Suspicious launch agents and daemons",
         "Adware leftovers in Application Support & Caches",
         "Unwanted applications in /Applications"]
    }

    private var scanningCard: some View {
        VStack(spacing: Space.md) {
            ProgressView().controlSize(.large).tint(Palette.purple)
            Text("Scanning for threats…").font(.auraHeadline).foregroundStyle(Palette.textPrimary)
        }
        .frame(maxWidth: .infinity).padding(.vertical, Space.xxl).glassCard(cornerRadius: Radius.hero)
    }

    private var resultsHeader: some View {
        HStack {
            VStack(alignment: .leading, spacing: 6) {
                Eyebrow("Threats Found")
                Text("\(scanner.threats.count)").font(.auraDisplay).foregroundStyle(Palette.danger)
                HStack(spacing: Space.xs) {
                    chip(.malware); chip(.adware); chip(.suspicious)
                }
            }
            Spacer()
            VStack(spacing: Space.xs) {
                AuraButton(title: "Rescan", icon: "arrow.clockwise", style: .secondary) { Task { await scanner.scanThreats() } }
                if !scanner.selectedThreats.isEmpty {
                    AuraButton(title: "Quarantine \(scanner.selectedThreats.count)", icon: "trash", style: .primary) { showConfirm = true }
                }
            }
        }
        .padding(Space.md).glassCard()
    }

    @ViewBuilder private func chip(_ s: ThreatSeverity) -> some View {
        let n = scanner.severityCount(s)
        if n > 0 { StatusBadge(text: "\(n) \(s.label)", tint: s.tint, glyph: s.symbol) }
    }

    private var disclaimer: some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: "info.circle").font(.system(size: 11)).foregroundStyle(Palette.textTertiary)
            Text("On-demand scan using a built-in threat list and heuristics — not real-time antivirus. Everything is checked locally; nothing leaves your Mac.")
                .font(.auraCaption).foregroundStyle(Palette.textTertiary).fixedSize(horizontal: false, vertical: true)
        }
    }
}

private struct ThreatRow: View {
    let threat: Threat
    @ObservedObject var scanner: ScannerViewModel
    @State private var icon: NSImage?

    var body: some View {
        HStack(spacing: Space.md) {
            if threat.removable {
                Button { scanner.setThreatSelection(threat.id, to: !threat.selected) } label: {
                    Image(systemName: threat.selected ? "checkmark.square.fill" : "square")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(threat.selected ? threat.severity.tint : Palette.textTertiary)
                }.buttonStyle(.plain)
            } else {
                Image(systemName: "lock.fill").font(.system(size: 12)).foregroundStyle(Palette.textTertiary).frame(width: 16)
            }
            iconView.frame(width: 30, height: 30)
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 8) {
                    Text(threat.title).font(.auraHeadline).foregroundStyle(Palette.textPrimary).lineLimit(1).truncationMode(.middle)
                    StatusBadge(text: threat.severity.label, tint: threat.severity.tint, glyph: threat.severity.symbol)
                }
                Text(threat.reason).font(.auraCaption).foregroundStyle(Palette.textSecondary).lineLimit(2).fixedSize(horizontal: false, vertical: true)
            }
            Spacer()
            if !threat.displaySize.isEmpty {
                Text(threat.displaySize).font(.auraMono).foregroundStyle(Palette.textSecondary)
            }
            if let url = threat.url {
                GhostIconButton(systemName: "arrow.up.right.square", help: "Reveal") {
                    NSWorkspace.shared.activateFileViewerSelecting([url])
                }
            }
        }
        .padding(Space.md).glassCard()
        .task(id: threat.id) { if let url = threat.url { icon = NSWorkspace.shared.icon(forFile: url.path) } }
    }

    @ViewBuilder private var iconView: some View {
        if let icon { Image(nsImage: icon).resizable().interpolation(.high).aspectRatio(contentMode: .fit) }
        else {
            ZStack {
                RoundedRectangle(cornerRadius: 7).fill(threat.severity.tint.opacity(0.18))
                Image(systemName: threat.kind.symbol).font(.system(size: 13, weight: .semibold)).foregroundStyle(threat.severity.tint)
            }
        }
    }
}
