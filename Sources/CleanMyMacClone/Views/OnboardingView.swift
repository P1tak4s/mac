import SwiftUI

/// First-run onboarding: explains the safety model and how to grant Full Disk
/// Access. Shown once (tracked via @AppStorage) and re-openable from the banner.
struct OnboardingView: View {
    let hasFullDiskAccess: Bool
    let onClose: () -> Void

    private let accent = Color(red: 0.40, green: 0.90, blue: 0.55)

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 26) {
                    hero
                    safetyPoints
                    permissionsCard
                }
                .padding(30)
            }
            Divider().overlay(Color.white.opacity(0.1))
            footer
        }
        .frame(width: 580, height: 640)
        .background(
            ZStack {
                Color(red: 0.06, green: 0.10, blue: 0.07)
                LinearGradient(colors: [accent.opacity(0.16), .clear], startPoint: .top, endPoint: .bottom)
            }.ignoresSafeArea()
        )
    }

    private var hero: some View {
        VStack(alignment: .leading, spacing: 10) {
            ZStack {
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(LinearGradient(colors: [accent, accent.opacity(0.6)], startPoint: .top, endPoint: .bottom))
                Image(systemName: "checkmark.shield.fill")
                    .font(.system(size: 26, weight: .bold)).foregroundStyle(.black.opacity(0.85))
            }
            .frame(width: 56, height: 56)
            .shadow(color: accent.opacity(0.5), radius: 12, y: 4)

            Text("Welcome to Mac CleanUP")
                .font(.system(size: 26, weight: .bold)).foregroundStyle(.white)
            Text("A safe, transparent disk cleaner. It frees space by removing regenerable junk — and never touches your personal files without you choosing them first.")
                .font(.system(size: 14)).foregroundStyle(.white.opacity(0.75))
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var safetyPoints: some View {
        VStack(alignment: .leading, spacing: 14) {
            point("checkmark.shield.fill", "Safety first",
                  "Caches, logs and temp files are pre-selected. Anything that could matter is marked “Review first” and is never selected automatically.")
            point("trash.fill", "Reversible by default",
                  "Files move to the Trash, so you can restore them. Only the Trash itself is emptied permanently.")
            point("lock.fill", "Your data is off-limits",
                  "Keychains, Mail, Messages, Photos, browser logins/cookies/bookmarks and your Documents, Desktop and cloud drives are protected.")
            point("eye.fill", "See everything first",
                  "Every item shows its exact path and size. You confirm the total before anything is removed.")
        }
    }

    private func point(_ symbol: String, _ title: String, _ body: String) -> some View {
        HStack(alignment: .top, spacing: 14) {
            ZStack {
                Circle().fill(accent.opacity(0.18))
                Image(systemName: symbol).font(.system(size: 14, weight: .bold)).foregroundStyle(accent)
            }
            .frame(width: 34, height: 34)
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(.system(size: 14, weight: .semibold)).foregroundStyle(.white)
                Text(body).font(.system(size: 12)).foregroundStyle(.white.opacity(0.65))
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var permissionsCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                Image(systemName: hasFullDiskAccess ? "checkmark.circle.fill" : "externaldrive.badge.exclamationmark")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(hasFullDiskAccess ? accent : Color(red: 1, green: 0.72, blue: 0.28))
                Text(hasFullDiskAccess ? "Full Disk Access granted" : "Optional: Full Disk Access")
                    .font(.system(size: 15, weight: .semibold)).foregroundStyle(.white)
            }
            Text(hasFullDiskAccess
                 ? "Great — the scanner can see every cache and log on this Mac."
                 : "Without it the app still scans everything it can reach and tells you what it had to skip. Grant access for the deepest scan:")
                .font(.system(size: 12)).foregroundStyle(.white.opacity(0.7))
                .fixedSize(horizontal: false, vertical: true)
            if !hasFullDiskAccess {
                Text("System Settings → Privacy & Security → Full Disk Access → enable Mac CleanUP.")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.white.opacity(0.55))
                PillButton(title: "Open Privacy Settings", systemImage: "gear", filled: true, tint: accent) {
                    PermissionsHelper.openFullDiskAccessSettings()
                }
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(GlassCardBackground(cornerRadius: 16, tint: accent))
    }

    private var footer: some View {
        HStack {
            Spacer()
            PillButton(title: "Get Started", systemImage: "arrow.right", filled: true, tint: accent, action: onClose)
        }
        .padding(20)
    }
}

/// Slim, dismissible banner shown above section content when FDA is missing.
struct FullDiskAccessBanner: View {
    let skippedCount: Int
    let onOpenSettings: () -> Void
    let onLearnMore: () -> Void

    private let amber = Color(red: 1, green: 0.72, blue: 0.28)

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "externaldrive.badge.exclamationmark")
                .font(.system(size: 16, weight: .bold)).foregroundStyle(amber)
            VStack(alignment: .leading, spacing: 2) {
                Text("Some locations need Full Disk Access")
                    .font(.system(size: 13, weight: .semibold)).foregroundStyle(.white)
                Text(skippedCount > 0
                     ? "\(skippedCount) item\(skippedCount == 1 ? "" : "s") were skipped on the last scan. Grant access for a deeper clean."
                     : "Grant access so the scanner can reach protected caches and logs.")
                    .font(.system(size: 11)).foregroundStyle(.white.opacity(0.7))
                    .lineLimit(2)
            }
            Spacer()
            PillButton(title: "Learn more", action: onLearnMore)
            PillButton(title: "Open Settings", systemImage: "gear", filled: true, tint: amber, action: onOpenSettings)
        }
        .padding(.horizontal, 16).padding(.vertical, 12)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(amber.opacity(0.14))
                .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(amber.opacity(0.4), lineWidth: 1))
        )
    }
}
