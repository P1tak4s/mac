import SwiftUI
import AppKit

/// The Protection section: an on-demand malware & adware scan. Honest about being
/// signature + heuristic based (not real-time AV) and remediating via the Trash.
struct ProtectionView: View {
    @ObservedObject var vm: ScannerViewModel
    let section: AppSection
    @State private var showRemoveConfirm = false

    private var accent: Color { section.accent }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                header
                if vm.isScanningThreats {
                    scanningCard
                } else if vm.threatScanComplete {
                    resultsHeader
                    if vm.threats.isEmpty {
                        allClearCard
                    } else {
                        ForEach(vm.threats) { threat in
                            ThreatRow(threat: threat, vm: vm)
                        }
                    }
                } else {
                    introCard
                }
                disclaimer
            }
            .padding(.horizontal, 30)
            .padding(.vertical, 24)
            .padding(.top, 30)
        }
        .confirmationDialog(
            "Move \(vm.selectedThreats.count) item\(vm.selectedThreats.count == 1 ? "" : "s") (\(vm.displaySelectedThreatSize)) to Trash?",
            isPresented: $showRemoveConfirm, titleVisibility: .visible
        ) {
            Button("Quarantine to Trash", role: .destructive) {
                Task { await vm.removeSelectedThreats() }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Flagged items move to the Trash so you can restore them. A logout or restart finishes removing any active background items.")
        }
    }

    // MARK: Header

    private var header: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Malware & Adware Scan")
                .font(.system(size: 34, weight: .bold))
                .foregroundStyle(.white)
            Text("Checks launch agents, applications and leftovers against known macOS threat families and suspicious-behaviour heuristics.")
                .font(.system(size: 14))
                .foregroundStyle(.white.opacity(0.72))
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    // MARK: Intro (pre-scan)

    private var introCard: some View {
        VStack(spacing: 20) {
            ZStack {
                Circle()
                    .fill(RadialGradient(colors: [accent.opacity(0.5), .clear], center: .center, startRadius: 4, endRadius: 90))
                Image(systemName: "checkerboard.shield")
                    .font(.system(size: 52, weight: .semibold))
                    .foregroundStyle(.white)
                    .shadow(color: accent.opacity(0.7), radius: 14)
            }
            .frame(width: 150, height: 150)

            VStack(spacing: 8) {
                ForEach(checks, id: \.self) { line in
                    HStack(spacing: 10) {
                        Image(systemName: "checkmark.circle.fill").foregroundStyle(accent)
                        Text(line).font(.system(size: 13)).foregroundStyle(.white.opacity(0.85))
                        Spacer()
                    }
                }
            }
            .frame(maxWidth: 420)

            Button { Task { await vm.scanThreats() } } label: {
                HStack(spacing: 8) {
                    Image(systemName: "magnifyingglass")
                    Text("Scan Now")
                }
                .font(.system(size: 16, weight: .bold))
                .padding(.horizontal, 34).padding(.vertical, 14)
                .background(accent, in: Capsule())
                .foregroundStyle(.white)
                .shadow(color: accent.opacity(0.5), radius: 16, y: 4)
            }
            .buttonStyle(.plain)
            .padding(.top, 6)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 36)
        .background(GlassCardBackground(cornerRadius: 22, tint: accent))
    }

    private var checks: [String] {
        [
            "Known adware & malware families (Genieo, Pirrit, AdLoad, MacKeeper…)",
            "Suspicious launch agents and daemons",
            "Adware leftovers in Application Support & Caches",
            "Unwanted applications in /Applications"
        ]
    }

    // MARK: Scanning

    private var scanningCard: some View {
        VStack(spacing: 16) {
            ProgressView().controlSize(.large).tint(.white)
            Text("Scanning for threats…")
                .font(.system(size: 15, weight: .medium)).foregroundStyle(.white)
        }
        .frame(maxWidth: .infinity).padding(.vertical, 60)
        .background(GlassCardBackground(cornerRadius: 22, tint: accent))
    }

    // MARK: Results header

    private var resultsHeader: some View {
        HStack(alignment: .center, spacing: 22) {
            VStack(alignment: .leading, spacing: 6) {
                Text(vm.threats.isEmpty ? "NO THREATS FOUND" : "THREATS FOUND")
                    .font(.system(size: 11, weight: .bold)).tracking(1.5)
                    .foregroundStyle(.white.opacity(0.6))
                Text("\(vm.threatCount)")
                    .font(.system(size: 42, weight: .bold, design: .rounded))
                    .foregroundStyle(vm.threats.isEmpty ? Color(red: 0.36, green: 0.86, blue: 0.52) : accent)
                if !vm.threats.isEmpty {
                    HStack(spacing: 8) {
                        severityChip(.malware)
                        severityChip(.adware)
                        severityChip(.suspicious)
                    }
                }
            }
            Spacer()
            VStack(spacing: 8) {
                PillButton(title: "Rescan", systemImage: "arrow.clockwise") {
                    Task { await vm.scanThreats() }
                }
                if !vm.selectedThreats.isEmpty {
                    Button { showRemoveConfirm = true } label: {
                        HStack(spacing: 7) {
                            Image(systemName: "trash.fill")
                            Text("Quarantine \(vm.selectedThreats.count)")
                        }
                        .font(.system(size: 14, weight: .bold))
                        .padding(.horizontal, 20).padding(.vertical, 11)
                        .background(accent, in: Capsule())
                        .foregroundStyle(.white)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(22)
        .background(GlassCardBackground(cornerRadius: 20, tint: accent))
    }

    private func severityChip(_ s: ThreatSeverity) -> some View {
        let count = vm.severityCount(s)
        return Group {
            if count > 0 {
                HStack(spacing: 5) {
                    Image(systemName: s.symbol).font(.system(size: 10, weight: .bold))
                    Text("\(count) \(s.label)").font(.system(size: 11, weight: .semibold))
                }
                .foregroundStyle(s.tint)
                .padding(.horizontal, 9).padding(.vertical, 4)
                .background(s.tint.opacity(0.16), in: Capsule())
            }
        }
    }

    // MARK: All clear

    private var allClearCard: some View {
        VStack(spacing: 14) {
            Image(systemName: "checkmark.shield.fill")
                .font(.system(size: 46))
                .foregroundStyle(Color(red: 0.36, green: 0.86, blue: 0.52))
            Text("Your Mac looks clean")
                .font(.system(size: 19, weight: .bold)).foregroundStyle(.white)
            Text("No known adware, malware or suspicious launch items were found.")
                .font(.system(size: 13)).foregroundStyle(.white.opacity(0.7))
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity).padding(.vertical, 44)
        .background(GlassCardBackground(cornerRadius: 22, tint: Color(red: 0.36, green: 0.86, blue: 0.52)))
    }

    // MARK: Disclaimer

    private var disclaimer: some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: "info.circle").font(.system(size: 11)).foregroundStyle(.white.opacity(0.5))
            Text("On-demand scan using a built-in threat list and heuristics — not real-time antivirus. Everything is checked locally; nothing leaves your Mac.")
                .font(.system(size: 11)).foregroundStyle(.white.opacity(0.5))
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.top, 4)
    }
}

// MARK: - Threat row

private struct ThreatRow: View {
    let threat: Threat
    @ObservedObject var vm: ScannerViewModel
    @State private var icon: NSImage?

    var body: some View {
        HStack(spacing: 14) {
            if threat.removable {
                Button { vm.setThreatSelection(threat.id, to: !threat.selected) } label: {
                    Image(systemName: threat.selected ? "checkmark.square.fill" : "square")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(threat.selected ? threat.severity.tint : .white.opacity(0.45))
                }
                .buttonStyle(.plain)
            } else {
                Image(systemName: "lock.fill").font(.system(size: 13)).foregroundStyle(.white.opacity(0.35))
                    .frame(width: 16)
            }

            iconView.frame(width: 34, height: 34)

            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 8) {
                    Text(threat.title)
                        .font(.system(size: 14, weight: .semibold)).foregroundStyle(.white)
                        .lineLimit(1).truncationMode(.middle)
                    severityPill
                }
                Text(threat.reason)
                    .font(.system(size: 11)).foregroundStyle(.white.opacity(0.7))
                    .lineLimit(2).fixedSize(horizontal: false, vertical: true)
                if let url = threat.url {
                    Text(prettyPath(url))
                        .font(.system(size: 10, design: .monospaced)).foregroundStyle(.white.opacity(0.4))
                        .lineLimit(1).truncationMode(.middle)
                }
            }

            Spacer(minLength: 8)

            if !threat.displaySize.isEmpty {
                Text(threat.displaySize)
                    .font(.system(size: 12, weight: .medium, design: .monospaced))
                    .foregroundStyle(.white.opacity(0.8))
            }
            if let url = threat.url {
                Button { NSWorkspace.shared.activateFileViewerSelecting([url]) } label: {
                    Image(systemName: "arrow.up.right.square").font(.system(size: 14))
                        .foregroundStyle(.white.opacity(0.6))
                }
                .buttonStyle(.plain).help("Reveal in Finder")
            }
        }
        .padding(16)
        .background(GlassCardBackground(cornerRadius: 16, tint: threat.severity.tint))
        .task(id: threat.id) {
            if let url = threat.url { icon = NSWorkspace.shared.icon(forFile: url.path) }
        }
    }

    private var severityPill: some View {
        HStack(spacing: 4) {
            Image(systemName: threat.severity.symbol).font(.system(size: 9, weight: .bold))
            Text(threat.severity.label).font(.system(size: 10, weight: .bold))
        }
        .foregroundStyle(threat.severity.tint)
        .padding(.horizontal, 8).padding(.vertical, 3)
        .background(threat.severity.tint.opacity(0.16), in: Capsule())
        .overlay(Capsule().stroke(threat.severity.tint.opacity(0.4), lineWidth: 0.8))
    }

    @ViewBuilder
    private var iconView: some View {
        if let icon {
            Image(nsImage: icon).resizable().interpolation(.high).aspectRatio(contentMode: .fit)
        } else {
            ZStack {
                RoundedRectangle(cornerRadius: 7).fill(threat.severity.tint.opacity(0.18))
                Image(systemName: threat.kind.symbol).font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(threat.severity.tint)
            }
        }
    }

    private func prettyPath(_ url: URL) -> String {
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        return url.path.replacingOccurrences(of: home, with: "~")
    }
}
