import SwiftUI

/// Before/after storage screen shown after a clean: how much was freed, the disk
/// gauge before vs after, and anything that was safely skipped.
struct CleanSummaryView: View {
    let outcome: CleanOutcome
    let onDone: () -> Void

    private let accent = Color(red: 0.36, green: 0.86, blue: 0.52)

    var body: some View {
        VStack(spacing: 22) {
            header
            reclaimedBadge
            beforeAfter
            if !outcome.result.skipped.isEmpty { skippedSection }
            Spacer(minLength: 0)
            PillButton(title: "Done", systemImage: "checkmark", filled: true, tint: accent, action: onDone)
                .padding(.bottom, 4)
        }
        .padding(28)
        .frame(width: 520, height: outcome.result.skipped.isEmpty ? 470 : 600)
        .background(
            ZStack {
                Color(red: 0.07, green: 0.11, blue: 0.08)
                LinearGradient(colors: [accent.opacity(0.18), .clear], startPoint: .top, endPoint: .bottom)
            }.ignoresSafeArea()
        )
    }

    private var header: some View {
        VStack(spacing: 6) {
            Image(systemName: outcome.result.removedCount > 0 ? "sparkles" : "checkmark.shield.fill")
                .font(.system(size: 30, weight: .bold))
                .foregroundStyle(accent)
            Text(outcome.result.removedCount > 0 ? "Cleanup Complete" : "Nothing Removed")
                .font(.system(size: 22, weight: .bold))
                .foregroundStyle(.white)
            Text(outcome.title)
                .font(.system(size: 13))
                .foregroundStyle(.white.opacity(0.6))
        }
    }

    private var reclaimedBadge: some View {
        VStack(spacing: 2) {
            Text(outcome.result.displayReclaimed)
                .font(.system(size: 52, weight: .bold, design: .rounded))
                .foregroundStyle(accent)
            Text("freed · \(outcome.result.removedCount) item\(outcome.result.removedCount == 1 ? "" : "s") removed")
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(.white.opacity(0.7))
        }
    }

    private var beforeAfter: some View {
        HStack(spacing: 16) {
            diskGauge("Before", outcome.diskBefore)
            Image(systemName: "arrow.right")
                .font(.system(size: 18, weight: .bold))
                .foregroundStyle(.white.opacity(0.4))
            diskGauge("After", outcome.diskAfter, highlight: true)
        }
    }

    private func diskGauge(_ label: String, _ disk: DiskInfo, highlight: Bool = false) -> some View {
        VStack(spacing: 10) {
            Text(label.uppercased())
                .font(.system(size: 10, weight: .bold)).tracking(1.2)
                .foregroundStyle(.white.opacity(0.5))
            ZStack {
                Circle().stroke(Color.white.opacity(0.1), lineWidth: 9)
                Circle()
                    .trim(from: 0, to: disk.usedFraction)
                    .stroke(highlight ? AnyShapeStyle(accent) : AnyShapeStyle(Color.white.opacity(0.5)),
                            style: StrokeStyle(lineWidth: 9, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                VStack(spacing: 0) {
                    Text(disk.percentString)
                        .font(.system(size: 18, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                    Text("used").font(.system(size: 9)).foregroundStyle(.white.opacity(0.55))
                }
            }
            .frame(width: 92, height: 92)
            Text("\(disk.freeDisplay) free")
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(highlight ? accent : .white.opacity(0.7))
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 14)
        .background(GlassCardBackground(cornerRadius: 16))
    }

    private var skippedSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Image(systemName: "exclamationmark.shield.fill")
                    .foregroundStyle(Color(red: 1, green: 0.72, blue: 0.28))
                Text("\(outcome.result.skipped.count) item\(outcome.result.skipped.count == 1 ? "" : "s") safely skipped")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.85))
            }
            ScrollView {
                VStack(alignment: .leading, spacing: 6) {
                    ForEach(outcome.result.skipped) { item in
                        VStack(alignment: .leading, spacing: 1) {
                            Text(item.url.lastPathComponent)
                                .font(.system(size: 11, weight: .medium))
                                .foregroundStyle(.white.opacity(0.8))
                                .lineLimit(1).truncationMode(.middle)
                            Text(item.reason)
                                .font(.system(size: 10))
                                .foregroundStyle(.white.opacity(0.5))
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
                .padding(12)
            }
            .frame(maxHeight: 120)
            .background(GlassCardBackground(cornerRadius: 12))
        }
    }
}
