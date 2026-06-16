import SwiftUI

/// Before/after storage summary shown after a clean — quiet, confident settle.
struct CleanSummaryView: View {
    let outcome: CleanOutcome
    let onDone: () -> Void
    @State private var appear = false

    var body: some View {
        VStack(spacing: Space.lg) {
            VStack(spacing: 6) {
                Image(systemName: outcome.result.removedCount > 0 ? "sparkles" : "checkmark.shield.fill")
                    .font(.system(size: 28, weight: .bold)).foregroundStyle(Palette.teal)
                Text(outcome.result.removedCount > 0 ? "Cleanup Complete" : "Nothing Removed")
                    .font(.auraTitle).foregroundStyle(Palette.textPrimary)
                Text(outcome.title).font(.auraCaption).foregroundStyle(Palette.textTertiary)
            }

            VStack(spacing: 2) {
                Text(outcome.result.displayReclaimed).font(.auraDisplay).foregroundStyle(Palette.teal)
                    .scaleEffect(appear ? 1 : 0.9)
                Text("freed · \(outcome.result.removedCount) item\(outcome.result.removedCount == 1 ? "" : "s") removed")
                    .font(.auraCallout).foregroundStyle(Palette.textSecondary)
            }

            HStack(spacing: Space.md) {
                gauge("Before", outcome.diskBefore, highlight: false)
                Image(systemName: "arrow.right").font(.system(size: 16, weight: .bold)).foregroundStyle(Palette.textTertiary)
                gauge("After", outcome.diskAfter, highlight: true)
            }

            if !outcome.result.skipped.isEmpty { skipped }

            AuraButton(title: "Done", icon: "checkmark", style: .primary, action: onDone)
        }
        .padding(Space.lg)
        .frame(width: 480)
        .background(AuraBackground())
        .onAppear { withAnimation(.spring(response: 0.5, dampingFraction: 0.7)) { appear = true } }
    }

    private func gauge(_ label: String, _ disk: DiskInfo, highlight: Bool) -> some View {
        VStack(spacing: 8) {
            Eyebrow(label)
            MetricRing(fraction: disk.usedFraction, centerValue: disk.percentString, centerCaption: "used",
                       tint: highlight ? Palette.teal : Palette.textTertiary, size: 92)
            Text("\(disk.freeDisplay) free").font(.auraMonoSm)
                .foregroundStyle(highlight ? Palette.success : Palette.textSecondary)
        }
        .frame(maxWidth: .infinity).padding(.vertical, Space.md).glassCard(cornerRadius: Radius.card)
    }

    private var skipped: some View {
        VStack(alignment: .leading, spacing: Space.xs) {
            HStack(spacing: 6) {
                Image(systemName: "exclamationmark.shield.fill").font(.system(size: 11)).foregroundStyle(Palette.warning)
                Text("\(outcome.result.skipped.count) item\(outcome.result.skipped.count == 1 ? "" : "s") safely skipped")
                    .font(.auraCallout).foregroundStyle(Palette.textSecondary)
            }
            ScrollView {
                VStack(alignment: .leading, spacing: 5) {
                    ForEach(outcome.result.skipped) { s in
                        VStack(alignment: .leading, spacing: 1) {
                            Text(s.url.lastPathComponent).font(.auraMonoSm).foregroundStyle(Palette.textSecondary).lineLimit(1).truncationMode(.middle)
                            Text(s.reason).font(.auraCaption).foregroundStyle(Palette.textTertiary)
                        }.frame(maxWidth: .infinity, alignment: .leading)
                    }
                }.padding(Space.sm)
            }
            .frame(maxHeight: 110).glassCard(cornerRadius: Radius.chip)
        }
    }
}
